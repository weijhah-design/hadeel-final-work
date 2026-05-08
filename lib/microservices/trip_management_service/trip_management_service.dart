import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../auth_service/data/user_session.dart';

/// خدمة إدارة الرحلات: مسؤولة عن جلب الرحلات المتاحة للركاب بناءً على تغطية أحياء السكن.
class TripManagementService {
  TripManagementService._();
  static final TripManagementService instance = TripManagementService._();

  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _trips => _db.collection('trips');

  /// جلب بث مباشر (Stream) للرحلات المتاحة للراكب الحالي بناءً على اشتراكه وحيّه السكني.
  /// المنطق البرمجي:
  /// 1. البحث عن طلب انضمام مقبول للراكب لمعرفة الشركة التابع لها.
  /// 2. جلب "حي السكن" الخاص بالراكب من بيانات ملفه الشخصي.
  /// 3. استخراج الرحلات المجدولة (SCHEDULED) والتابعة لنفس الشركة.
  /// 4. تصفية الرحلات برمجياً (Client-side) لإظهار الرحلات التي تغطي حي الراكب فقط.
  Stream<List<Map<String, dynamic>>> streamPassengerTrips() {
    final uid = UserSession.instance.uid;
    if (uid == null) {
      debugPrint('[TripManagementService] No UID in session.');
      return Stream.value([]);
    }

    // الخطوة 1: مراقبة طلبات الانضمام المقبولة للراكب.
    // نستخدم asyncExpand لفتح بث جديد للرحلات كلما تغيرت حالة الاشتراك.
    final joinRequestStream = _db
        .collection('joinRequests')
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'approved')
        .snapshots();

    return joinRequestStream.asyncExpand((reqSnapshot) async* {
      if (reqSnapshot.docs.isEmpty) {
        debugPrint('[TripManagementService] No approved join request for uid=$uid');
        yield [];
        return;
      }

      // ترتيب الطلبات لاختيار أحدث طلب مقبول.
      final sortedDocs = reqSnapshot.docs.toList()
        ..sort((a, b) {
          final aTime = (a.data()['requestedAt'] as Timestamp?)?.toDate();
          final bTime = (b.data()['requestedAt'] as Timestamp?)?.toDate();
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

      final reqData = sortedDocs.first.data();
      final companyId = (reqData['companyId'] as String?)?.trim() ?? '';

      if (companyId.isEmpty) {
        yield [];
        return;
      }

      // الخطوة 2: جلب حي السكن الخاص بالراكب من قاعدة بيانات المستخدمين.
      String district = '';
      try {
        final userDoc = await _db.collection('users').doc(uid).get();
        final userData = userDoc.data() ?? {};
        district = (userData['district'] as String? ?? '').trim();
        debugPrint('[TripManagementService] Passenger district="$district" companyId="$companyId"');
      } catch (e) {
        debugPrint('[TripManagementService] Failed to fetch user district: $e');
      }

      // الخطوة 3: جلب بث مباشر للرحلات التابعة لهذه الشركة والتي حالتها "مجدولة".
      final tripsStream = _trips
          .where('companyId', isEqualTo: companyId)
          .where('status', isEqualTo: 'SCHEDULED')
          .snapshots();

      yield* tripsStream.map((tripSnapshot) {
        final allTrips = tripSnapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();

        // الخطوة 4: تصفية الرحلات بناءً على مطابقة حي الراكب مع مناطق التغطية (coverageAreas).
        // مناطق التغطية قد تكون قائمة من الكائنات (Map) أو النصوص البسيطة (String).
        if (district.isEmpty) {
          // لو لم يحدد الراكب حيه السكني، نعرض كل رحلات الشركة.
          return allTrips;
        }

        final filtered = allTrips.where((trip) {
          final rawAreas = trip['coverageAreas'];
          // لو الرحلة ما لها مناطق تغطية محددة، تظهر للكل.
          if (rawAreas == null) return true; 
          if (rawAreas is! List || rawAreas.isEmpty) return true;

          final areas = rawAreas;
          // التحقق لو حي الراكب موجود في قائمة التغطية.
          final match = areas.any((area) {
            if (area is Map) {
              final name = (area['name'] as String? ?? '').trim();
              return name == district;
            }
            return area.toString().trim() == district;
          });

          return match;
        }).toList();

        return filtered;
      });
    });
  }
}
