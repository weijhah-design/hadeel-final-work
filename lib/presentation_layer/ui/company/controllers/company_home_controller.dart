// استيراد المكتبات اللازمة للواجهات وقاعدة البيانات وجلسة المستخدم
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_weijhah_app/microservices/auth_service/data/user_session.dart';

// متحكم الصفحة الرئيسية للشركة (Dashboard) لإدارة الإحصائيات والطلبات
class CompanyHomeController extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance; // نسخة من قاعدة البيانات

  // جلب معرف الشركة الحالي من جلسة المستخدم
  String? get currentCompanyId => UserSession.instance.uid;

  // متغيرات حفظ أرقام الإحصائيات العامة
  int totalDrivers = 0; // إجمالي السائقين
  int activeTrips = 0; // الرحلات النشطة
  int totalComplaints = 0; // إجمالي الشكاوى
  int totalSubscriptions = 0; // إجمالي الاشتراكات (الركاب)

  bool isLoadingStats = true; // حالة تحميل الإحصائيات

  // دالة لجلب كافة الإحصائيات من قاعدة البيانات في وقت واحد
  Future<void> fetchOverviewStats() async {
    final companyId = currentCompanyId;
    if (companyId == null) return;

    isLoadingStats = true; // بدء التحميل
    notifyListeners(); // تنبيه الواجهة للتحميل

    try {
      // إرسال عدة طلبات لقاعدة البيانات في وقت واحد (Concurrency)
      // جلب عدد السائقين
      final driversQuery = _db.collection('drivers').where('companyId', isEqualTo: companyId).count().get();
      // جلب عدد الرحلات المجدولة أو النشطة
      final tripsQuery = _db.collection('trips').where('companyId', isEqualTo: companyId).where('status', whereIn: ['SCHEDULED', 'ACTIVE']).count().get();
      // جلب عدد الشكاوى
      final complaintsQuery = _db.collection('complaints').where('companyId', isEqualTo: companyId).count().get();
      
      // جلب قائمة الركاب النشطين
      final asyncPassengers = _db.collection('passengers')
          .where('companyId', isEqualTo: companyId)
          .where('status', isEqualTo: 'active')
          .get();

      // جلب قائمة طلبات الانضمام المقبولة
      final asyncJoinRequests = _db.collection('joinRequests')
          .where('companyId', isEqualTo: companyId)
          .where('status', isEqualTo: 'approved')
          .get();

      // انتظار انتهاء جميع الطلبات
      final results = await Future.wait([
        driversQuery, 
        tripsQuery, 
        complaintsQuery, 
        asyncPassengers, 
        asyncJoinRequests
      ]);

      // تحديث المتغيرات بالأرقام الناتجة
      totalDrivers = (results[0] as AggregateQuerySnapshot).count ?? 0;
      activeTrips = (results[1] as AggregateQuerySnapshot).count ?? 0;
      totalComplaints = (results[2] as AggregateQuerySnapshot).count ?? 0;

      final passengersSnap = results[3] as QuerySnapshot;
      final joinReqsSnap = results[4] as QuerySnapshot;

      // استخدام Set لضمان عدم تكرار المستخدمين (لو الراكب موجود في جدولين)
      final Set<String> uniqueUsers = {};

      // إضافة المستخدمين من جدول الركاب
      for (var doc in passengersSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        uniqueUsers.add((data['userId'] ?? data['passengerId'] ?? doc.id).toString());
      }

      // إضافة المستخدمين من جدول طلبات الانضمام
      for (var doc in joinReqsSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        uniqueUsers.add((data['passengerId'] ?? data['userId'] ?? doc.id).toString()); 
      }

      totalSubscriptions = uniqueUsers.length; // عدد الاشتراكات الفريدة
    } catch (e) {
      debugPrint("Error fetching company stats: $e"); // طباعة الخطأ لو صار
    } finally {
      isLoadingStats = false; // انتهاء التحميل
      notifyListeners(); // تحديث الواجهة بالأرقام الجديدة
    }
  }

  // الحصول على بث مباشر لطلبات الانضمام المعلقة
  Stream<QuerySnapshot> get joinRequestsStream {
    final companyId = currentCompanyId;
    if (companyId == null) return const Stream.empty();
    return _db
        .collection('joinRequests')
        .where('companyId', isEqualTo: companyId)
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  // الحصول على بث مباشر لتقييمات الشركة
  Stream<QuerySnapshot> get ratingsStream {
    final companyId = currentCompanyId;
    if (companyId == null) return const Stream.empty();
    return _db
        .collection('ratings')
        .where('companyId', isEqualTo: companyId)
        .snapshots();
  }

  // دالة لقبول طلب انضمام راكب
  Future<void> approveJoinRequest(String requestId) async {
    try {
      await _db.collection('joinRequests').doc(requestId).update({
        'status': 'approved',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Error approving request: $e");
    }
  }

  // دالة لرفض طلب انضمام راكب
  Future<void> rejectJoinRequest(String requestId) async {
    try {
      await _db.collection('joinRequests').doc(requestId).update({
        'status': 'rejected',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Error rejecting request: $e");
    }
  }
}

// ── نموذج ومعالجة بيانات التقييم ──

// كلاس يمثل إحصائيات التقييم (كم واحد قيم 5 نجوم، 4 نجوم.. الخ)
class RatingStats {
  final int r5, r4, r3, r2, r1; // عدد التقييمات لكل درجة
  final int total; // إجمالي عدد المقييمين

  RatingStats({
    required this.r5,
    required this.r4,
    required this.r3,
    required this.r2,
    required this.r1,
    required this.total,
  });

  // حساب النسبة المئوية لكل درجة تقييم لعرضها في الرسوم البيانية
  double get p5 => total > 0 ? (r5 / total) * 100 : 0;
  double get p4 => total > 0 ? (r4 / total) * 100 : 0;
  double get p3 => total > 0 ? (r3 / total) * 100 : 0;
  double get p2 => total > 0 ? (r2 / total) * 100 : 0;
  double get p1 => total > 0 ? (r1 / total) * 100 : 0;
}

// توسعة للمتحكم لإضافة منطق حساب التقييمات بعيداً عن الواجهة
extension RatingStatsExtension on CompanyHomeController {
  // دالة تحول لستة مستندات التقييم إلى نموذج RatingStats الموحد
  RatingStats computeRatingStats(List<Map<String, dynamic>> docs) {
    int r5 = 0, r4 = 0, r3 = 0, r2 = 0, r1 = 0;

    for (var data in docs) {
      final r = (data['rating'] ?? data['score'] ?? 0) as num; // جلب الدرجة
      if (r >= 5) {
        r5++;
      } else if (r >= 4) {
        r4++;
      } else if (r >= 3) {
        r3++;
      } else if (r >= 2) {
        r2++;
      } else if (r >= 1) {
        r1++;
      }
    }

    final total = r5 + r4 + r3 + r2 + r1; // المجموع الكلي
    return RatingStats(
      r5: r5,
      r4: r4,
      r3: r3,
      r2: r2,
      r1: r1,
      total: total,
    );
  }
}
