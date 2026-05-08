// استيراد مكتبة الفايرستور والتعامل مع الجلسات
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../auth_service/data/user_session.dart';

/// خدمة الحجز: مسؤولة عن إدارة عمليات قاعدة البيانات لمجموعة الحجوزات (bookings)
///
/// عند إنشاء حجز مؤكد:
/// - يتم إنشاء مستندات tripstops (pickup + dropoff) داخل trips/{tripId}/tripstops
/// - يتم تحديث عدادات الرحلة (activePassengerCount, authorizedPassengerIds, totalStopsCount)
///
/// عند إلغاء حجز:
/// - يتم حذف مستندات tripstops الخاصة بالراكب
/// - يتم تنقيص عدادات الرحلة
class BookingService {
  // نمط السينجلتون (Singleton) لضمان وجود نسخة واحدة فقط من الخدمة في التطبيق
  BookingService._();
  static final BookingService instance = BookingService._();

  // الحصول على نسخة من الفايرستور للتعامل مع المجموعات
  final _db = FirebaseFirestore.instance;
  // الوصول السريع لمجموعة الحجوزات
  CollectionReference<Map<String, dynamic>> get _bookings => _db.collection('bookings');

  /// إنشاء حجز جديد في قاعدة البيانات
  ///
  /// بعد حفظ مستند الحجز بحالة CONFIRMED:
  /// 1. تنظيف أي tripstops متبقية من حجز سابق ملغي لنفس الراكب والرحلة
  /// 2. إنشاء tripstop pickup + tripstop dropoff
  /// 3. تحديث عدادات الرحلة
  Future<(bool, String?)> createBooking({
    required String tripId, // معرف الرحلة
    required String companyId, // معرف الشركة
    required String tripName, // اسم الرحلة
    required String university, // اسم الجامعة
    required String startTimeLabel, // وقت الانطلاق (نصي)
    required String pickupLocation, // عنوان نقطة الانطلاق
    required String destinationLocation, // عنوان نقطة الوصول
    required Map<String, double> pickupLatLng, // إحداثيات نقطة الانطلاق
    required Map<String, double> destinationLatLng, // إحداثيات نقطة الوصول
  }) async {
    // جلب معرف المستخدم الحالي من الجلسة
    final uid = UserSession.instance.uid;
    if (uid == null) {
      debugPrint('[BookingService] createBooking: No UID in session.');
      return (false, 'No active user session'); // فشل لو مافيه جلسة نشطة
    }

    try {
      // إنشاء مستند جديد والحصول على معرفه
      final docRef = _bookings.doc();

      // قراءة driverId من مستند الرحلة
      String driverId = '';
      try {
        final tripDoc = await _db.collection('trips').doc(tripId).get();
        driverId = tripDoc.data()?['driverId'] as String? ?? '';
      } catch (e) {
        debugPrint('[BookingService] Warning: could not read trip driverId: $e');
      }

      // حفظ البيانات في الفايرستور
      await docRef.set({
        'bookingId': docRef.id,
        'tripId': tripId,
        'passengerId': uid,
        'userId': uid, // حقل بديل للسهولة
        'companyId': companyId,
        'driverId': driverId,
        'tripName': tripName,
        'university': university,
        'startTimeLabel': startTimeLabel,
        'pickupLocation': pickupLocation,
        'destinationLocation': destinationLocation,
        'pickupLatLng': pickupLatLng,
        'destinationLatLng': destinationLatLng,
        'status': 'CONFIRMED',
        'rideStatus': 'WAITING',
        'canTrackLive': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      debugPrint('[BookingService] Booking created with ID: ${docRef.id}');

      // ── إنشاء tripstops وتحديث عدادات الرحلة ──
      await _createTripStopsForBooking(
        tripId: tripId,
        bookingId: docRef.id,
        passengerId: uid,
        pickupLabel: pickupLocation,
        pickupLatLng: pickupLatLng,
        dropoffLabel: destinationLocation,
        dropoffLatLng: destinationLatLng,
      );

      return (true, null); // نجاح
    } catch (e) {
      debugPrint('[BookingService] Error creating booking: $e');
      return (false, e.toString()); // فشل مع رسالة الخطأ
    }
  }

  /// تحديث حالة الحجز إلى "ملغي" (cancelled)
  ///
  /// بعد تحديث مستند الحجز:
  /// 1. حذف مستندات tripstops الخاصة بالراكب
  /// 2. تنقيص عدادات الرحلة
  Future<(bool, String?)> cancelBooking(String bookingId) async {
    final uid = UserSession.instance.uid;
    if (uid == null) return (false, 'No active user session');

    try {
      // قراءة بيانات الحجز للحصول على tripId و passengerId
      final bookingDoc = await _bookings.doc(bookingId).get();
      final bookingData = bookingDoc.data();
      final String tripId = bookingData?['tripId'] as String? ?? '';
      final String passengerId = bookingData?['passengerId'] as String? ??
          bookingData?['userId'] as String? ?? uid;

      // تحديث المستند بحالة الإلغاء وتاريخه
      await _bookings.doc(bookingId).update({
        'status': 'CANCELLED',
        'rideStatus': 'CANCELLED',
        'canTrackLive': false,
        'updatedAt': FieldValue.serverTimestamp(),
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancelledBy': uid, // من قام بالإلغاء
      });
      debugPrint('[BookingService] Booking $bookingId cancelled.');

      // ── حذف tripstops وتنقيص عدادات الرحلة ──
      if (tripId.isNotEmpty) {
        await _removeTripStopsForPassenger(
          tripId: tripId,
          passengerId: passengerId,
        );
      }

      return (true, null);
    } catch (e) {
      debugPrint('[BookingService] Error cancelling booking: $e');
      return (false, e.toString());
    }
  }

  // ================================================================
  // دوال مساعدة داخلية لإدارة tripstops
  // ================================================================

  /// إنشاء مستندات tripstops (pickup + dropoff) وتحديث عدادات الرحلة
  ///
  /// تقوم أولاً بتنظيف أي tripstops متبقية من حجز سابق لنفس الراكب
  /// (حماية ضد إعادة الحجز بعد إلغاء لم يُنظف بشكل كامل)
  Future<void> _createTripStopsForBooking({
    required String tripId,
    required String bookingId,
    required String passengerId,
    required String pickupLabel,
    required Map<String, double> pickupLatLng,
    required String dropoffLabel,
    required Map<String, double> dropoffLatLng,
  }) async {
    // bookingRef — نحتاجه لتحديث الحجز بالـ stopIds بعد إنشاء المحطات
    final bookingRef = _bookings.doc(bookingId);
    try {
      final stopsRef = _db
          .collection('trips')
          .doc(tripId)
          .collection('tripstops');

      final now = FieldValue.serverTimestamp();

      // ── تنظيف أي tripstops سابقة لنفس الراكب (حماية إعادة الحجز) ──
      final existingStops = await stopsRef
          .where('passengerId', isEqualTo: passengerId)
          .get();

      for (final doc in existingStops.docs) {
        await doc.reference.delete();
      }

      final int cleanedCount = existingStops.docs.length;
      if (cleanedCount > 0) {
        debugPrint('[BookingService] Cleaned $cleanedCount leftover tripstops for passenger $passengerId');
      }

      // ── [إصلاح] حساب sequence صحيح للراكب الجديد ──
      //
      // المشكلة السابقة:
      // كانت جميع المحطات تُنشأ بـ sequence = 0 ثابت.
      //
      // التأثير:
      // - watchTripStops() يرتب بـ orderBy('sequence') → ترتيب عشوائي
      // - UserTripViewHelper.isDriverPickingOthersBeforeUser() يقارن:
      //     currentTargetStop.sequence < pickupStop.sequence
      //   مع جميع القيم = 0 → المقارنة دائماً false → رسالة الانتظار خاطئة
      //
      // الحل:
      // نعد المحطات الموجودة حالياً (بعد التنظيف) ونعطي الراكب الجديد
      // sequence = count (pickup) و count + 1 (dropoff).
      // هذا يضمن أن كل راكب له رقم تسلسلي فريد يعكس ترتيب تسجيله.
      //
      // ملاحظة مهمة:
      // الـ sequence هنا للعرض فقط (تحديد من قبلي ومن بعدي في الانتظار).
      // ترتيب المسار الفعلي يُحسب بواسطة DVRP ولا يعتمد على هذا الحقل.
      final currentStopsSnap = await stopsRef.count().get();
      final int nextPickupSeq = currentStopsSnap.count ?? 0;
      final int nextDropoffSeq = nextPickupSeq + 1;

      debugPrint('[BookingService] Assigning sequences: pickup=$nextPickupSeq, dropoff=$nextDropoffSeq for passenger $passengerId');

      // ── إنشاء tripstop pickup ──
      final pickupRef = stopsRef.doc();
      await pickupRef.set({
        'stopId': pickupRef.id,
        'passengerId': passengerId,
        'bookingId': bookingId,
        'stopType': 'pickup',
        'label': pickupLabel,
        'location': GeoPoint(
          pickupLatLng['lat'] ?? 0.0,
          pickupLatLng['lng'] ?? 0.0,
        ),
        'sequence': nextPickupSeq,
        'status': 'PENDING',
        'isCompleted': false,
        'dwellSeconds': 60,
        'visibleToPassenger': true,
        'arrivedAt': null,
        'boardedAt': null,
        'droppedOffAt': null,
        'completedAt': null,
        'createdAt': now,
        'updatedAt': now,
      });

      // ── إنشاء tripstop dropoff ──
      final dropoffRef = stopsRef.doc();
      await dropoffRef.set({
        'stopId': dropoffRef.id,
        'passengerId': passengerId,
        'bookingId': bookingId,
        'stopType': 'dropoff',
        'label': dropoffLabel,
        'location': GeoPoint(
          dropoffLatLng['lat'] ?? 0.0,
          dropoffLatLng['lng'] ?? 0.0,
        ),
        'sequence': nextDropoffSeq,
        'status': 'PENDING',
        'isCompleted': false,
        'dwellSeconds': 60,
        'visibleToPassenger': false,
        'arrivedAt': null,
        'boardedAt': null,
        'droppedOffAt': null,
        'completedAt': null,
        'createdAt': now,
        'updatedAt': now,
      });

      // ── ربط الـ stopIds بمستند الحجز ──
      // هذا ضروري حتى يستطيع TrackingMapController
      // إيجاد محطة الراكب عبر booking.pickupStopId / dropoffStopId
      await bookingRef.update({
        'pickupStopId': pickupRef.id,
        'dropoffStopId': dropoffRef.id,
        'updatedAt': now,
      });

      // ── تحديث عدادات الرحلة ──

      final Map<String, dynamic> tripUpdate = {
        'authorizedPassengerIds': FieldValue.arrayUnion([passengerId]),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // نحدث العدادات فقط إذا كانت القيمة الصافية غير صفرية
      // (إذا تم تنظيف 2 وإنشاء 2 فالصافي = 0)
      if (cleanedCount == 0) {
        // حجز جديد تماماً — نزيد العدادات
        tripUpdate['activePassengerCount'] = FieldValue.increment(1);
        tripUpdate['totalStopsCount'] = FieldValue.increment(2);
      }
      // إذا cleanedCount > 0 فهذا يعني إعادة حجز — العدادات لم تتغير

      await _db.collection('trips').doc(tripId).set(
        tripUpdate,
        SetOptions(merge: true),
      );

      debugPrint('[BookingService] TripStops created for passenger $passengerId on trip $tripId');
    } catch (e) {
      // لا نوقف الحجز بسبب فشل إنشاء tripstops
      // الحجز نفسه تم بنجاح — tripstops تكميلية
      debugPrint('[BookingService] Warning: Failed to create tripstops: $e');
    }
  }

  /// حذف مستندات tripstops الخاصة بالراكب وتنقيص عدادات الرحلة
  Future<void> _removeTripStopsForPassenger({
    required String tripId,
    required String passengerId,
  }) async {
    try {
      final stopsRef = _db
          .collection('trips')
          .doc(tripId)
          .collection('tripstops');

      // البحث عن جميع tripstops لهذا الراكب
      final stopsSnap = await stopsRef
          .where('passengerId', isEqualTo: passengerId)
          .get();

      if (stopsSnap.docs.isEmpty) {
        debugPrint('[BookingService] No tripstops found for passenger $passengerId on trip $tripId');
        return;
      }

      // حذف جميع مستندات tripstops لهذا الراكب
      for (final doc in stopsSnap.docs) {
        await doc.reference.delete();
      }

      final int deletedCount = stopsSnap.docs.length;

      // تنقيص عدادات الرحلة
      await _db.collection('trips').doc(tripId).set({
        'activePassengerCount': FieldValue.increment(-1),
        'totalStopsCount': FieldValue.increment(-deletedCount),
        'authorizedPassengerIds': FieldValue.arrayRemove([passengerId]),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('[BookingService] Removed $deletedCount tripstops for passenger $passengerId on trip $tripId');
    } catch (e) {
      // لا نوقف الإلغاء بسبب فشل حذف tripstops
      debugPrint('[BookingService] Warning: Failed to remove tripstops: $e');
    }
  }

  /// جلب بث مباشر (Stream) لجميع الحجوزات النشطة الخاصة بالمستخدم الحالي
  Stream<List<Map<String, dynamic>>> streamPassengerBookings() {
    final uid = UserSession.instance.uid;
    if (uid == null) return Stream.value([]); // لستة فاضية لو مافيه جلسة

    return _bookings
        .where('passengerId', isEqualTo: uid)
        .where('status', isEqualTo: 'CONFIRMED')
           // الحجوزات النشطة فقط
        .snapshots() // متابعة التغييرات فور حدوثها
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              data['id'] = doc.id; // إضافة المعرف للبيانات
              return data;
            }).toList());
  }

/// جلب بث مباشر لعدد الحجوزات النشطة لرحلة معينة (لمعرفة المقاعد المشغولة)
//تم تهديلها بواسطة هديل لانها كانت لاتعطي بث مباشر للمقاعد الحالية 
Stream<int> streamActiveBookingsCount(String tripId) {
  if (tripId.isEmpty) return Stream.value(0);

  return _bookings
      .where('tripId', isEqualTo: tripId)
      .where('status', isEqualTo: 'CONFIRMED')
      .snapshots()
      .map((snapshot) {
    return snapshot.docs.where((doc) {
      final data = doc.data();

      final rideStatus =
          (data['rideStatus'] as String? ?? '').toUpperCase().trim();

      // نحسب المقعد مشغول فقط إذا الحجز مؤكد
      // ولم يتم إلغاؤه أو اكتماله أو اعتباره No Show.
      return rideStatus != 'CANCELLED' &&
          rideStatus != 'COMPLETED' &&
          rideStatus != 'NO_SHOW';
    }).length;
  });
}
}
