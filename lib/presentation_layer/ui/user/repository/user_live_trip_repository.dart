/*
======================================================================
اسم الملف:
user_live_trip_repository.dart

الطبقة:
Presentation Layer / User / Repository

الهدف من الملف:
هذا الـ Repository مسؤول عن ربط صفحة الرحلة الحية للمستخدم مع Firestore.

المسؤوليات الرئيسية:
1- قراءة مستند الرحلة الحالي
2- قراءة مستند الحجز الخاص بالمستخدم
3- قراءة بيانات السائق
4- قراءة محطات الرحلة
5- تنفيذ إلغاء الحجز من جهة المستخدم
6- تسجيل Event داخل الرحلة عند الإلغاء
7- تعليم الرحلة أنها تحتاج إعادة تخطيط بعد الإلغاء

مهم جدًا:
هذا الملف لا يحسب ETA
ولا يرسم الخريطة
ولا يبني polyline

بل فقط:
- يقرأ البيانات من Firestore
- وينفذ التحديثات اللازمة عند الإلغاء

أما الحسابات والعرض فتكون في:
- UserLiveTripController
- TrackingPage
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_weijhah_app/data/models/user_live_trip_models.dart';

class UserLiveTripRepository {
  /*
  ======================================================================
  مرجع Firestore
  ======================================================================
  */

  /// نسخة Firestore المستخدمة في جميع العمليات
  final FirebaseFirestore _firestore;

  UserLiveTripRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /*
  ======================================================================
  الدالة: watchTrip

  الهدف:
  الاستماع الحي إلى مستند الرحلة الحالي.

  المسار:
  trips/{tripId}

  لماذا نستخدم Stream؟
  لأن الرحلة تتغير بشكل حي أثناء التشغيل:
  - currentTargetPassengerId
  - currentTargetStopId
  - currentDriverLocation
  - livePassengerEtas
  - userLiveView
  - status
  - routePhase

  Output:
  - Stream<UserTripModel?>
  ======================================================================
  */
  Stream<UserTripModel?> watchTrip(String tripId) {
    return _firestore.collection('trips').doc(tripId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserTripModel.fromDoc(doc);
    });
  }

  /*
  ======================================================================
  الدالة: watchBooking

  الهدف:
  الاستماع الحي إلى مستند الحجز الخاص بالمستخدم.

  المسار:
  bookings/{bookingId}

  لماذا؟
  لأن حالة الحجز قد تتغير أثناء الرحلة:
  - CONFIRMED
  - CANCELLED
  - COMPLETED

  وكذلك حالة الرحلة الخاصة بالمستخدم:
  - DRIVER_ON_THE_WAY
  - ARRIVED
  - BOARDED
  - COMPLETED

  Output:
  - Stream<UserBookingModel?>
  ======================================================================
  */
  Stream<UserBookingModel?> watchBooking(String bookingId) {
    return _firestore.collection('bookings').doc(bookingId).snapshots().map(
      (doc) {
        if (!doc.exists) return null;
        return UserBookingModel.fromDoc(doc);
      },
    );
  }

  /*
  ======================================================================
  الدالة: watchTripStops

  الهدف:
  الاستماع الحي إلى جميع محطات الرحلة الحالية.

  المسار:
  trips/{tripId}/tripstops

  لماذا؟
  لأن الكنترولر قد يحتاج:
  - محطة الالتقاط الخاصة بالمستخدم
  - محطة الإنزال الخاصة بالمستخدم
  - حالة هذه المحطات

  Output:
  - Stream<List<TripStopModel>>
  ======================================================================
  */
  Stream<List<TripStopModel>> watchTripStops(String tripId) {
    return _firestore
        .collection('trips')
        .doc(tripId)
        .collection('tripstops')
        .orderBy('sequence')
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => TripStopModel.fromDoc(doc)).toList(),
        );
  }

  /*
  ======================================================================
  الدالة: watchDriver

  الهدف:
  الاستماع الحي إلى بيانات السائق.

  المسار:
  drivers/{driverId}

  لماذا؟
  لعرض:
  - اسم السائق
  - تقييم السائق
  - آخر موقع محفوظ له داخل drivers إذا لزم

  ملاحظة:
  صفحة المستخدم تعتمد أساسًا على currentDriverLocation داخل الرحلة
  لكننا ما زلنا نقرأ بيانات السائق هنا لبطاقة السائق.
  ======================================================================
  */
  Stream<DriverInfoModel?> watchDriver(String driverId) {
    return _firestore.collection('drivers').doc(driverId).snapshots().map(
      (doc) {
        if (!doc.exists) return null;
        return DriverInfoModel.fromDoc(doc);
      },
    );
  }

  /*
  ======================================================================
  الدالة: fetchDriverPhone

  الهدف:
  جلب رقم هاتف السائق من مستند المستخدم الخاص به.

  لماذا من users وليس من drivers؟
  لأن بنية Firestore في وجهة تخزن phoneNumber في:
  users/{driverId}.phoneNumber

  بينما drivers/{driverId} لا يحتوي على رقم الهاتف.

  Input:
  - driverId: معرف السائق (نفسه userId في users collection)

  Output:
  - String: رقم الهاتف، أو '' إذا لم يوجد
  ======================================================================
  */
  Future<String> fetchDriverPhone(String driverId) async {
    try {
      final doc = await _firestore.collection('users').doc(driverId).get();
      if (!doc.exists) return '';
      return doc.data()?['phoneNumber'] as String? ?? '';
    } catch (_) {
      return '';
    }
  }

  /*
  ======================================================================
  الدالة: cancelBooking

  الهدف:
  تنفيذ إلغاء الحجز من جهة المستخدم.

  ماذا تفعل؟
  1- تحديث مستند booking إلى CANCELLED
  2- تسجيل حدث USER_CANCELLED داخل الرحلة
  3- تعليم الرحلة أنها تحتاج إعادة تخطيط
  4- تحديث محطات هذا المستخدم إلى CANCELLED

  مهم:
  هذه الدالة لا تنفذ replanning بنفسها،
  بل ترفع إشارات وبيانات تساعد منطق السائق/الرحلة
  على إعادة التخطيط لاحقًا.

  Inputs:
  - bookingId
  - tripId
  - userId

  Output:
  - تحديثات Firestore اللازمة للإلغاء
  ======================================================================
  */
  Future<void> cancelBooking({
    required String bookingId,
    required String tripId,
    required String userId,
  }) async {
    /// نستخدم وقت السيرفر حتى تبقى التواريخ موحدة
    final now = FieldValue.serverTimestamp();

    /*
    ==============================================================
    1) تحديث مستند الحجز الرئيسي
    ==============================================================
    */
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': 'CANCELLED',
      'rideStatus': 'CANCELLED',
      'cancelledAt': now,
      'cancelledBy': userId,
      'canTrackLive': false,
      'isCurrentTarget': false,
      'updatedAt': now,
    });

    /*
    ==============================================================
    2) مرجع الرحلة
    ==============================================================
    */
    final tripRef = _firestore.collection('trips').doc(tripId);

    /*
    ==============================================================
    3) تسجيل Event داخل الرحلة

    لماذا؟
    حتى يعرف النظام لاحقًا أن هناك إلغاء حصل أثناء التشغيل
    ويمكن استخدامه في:
    - التتبع
    - التحليل
    - debugging
    - التقارير
    ==============================================================
    */
    // [إصلاح] توحيد اسم الـ subcollection مع TripFirestoreRepository.logTripEvent()
    // السابق: 'trip_events' — الصحيح: 'events'
    await tripRef.collection('events').add({
      'eventType': 'USER_CANCELLED',
      'actorType': 'USER',
      'actorId': userId,
      'message': 'قام المستخدم بإلغاء الحجز',
      'metadata': {
        'bookingId': bookingId,
        'tripId': tripId,
        'userId': userId,
      },
      'createdAt': now,
    });

    /*
    ==============================================================
    4) تعليم الرحلة أنها تحتاج إعادة تخطيط

    لماذا؟
    لأن هذا المستخدم قد تكون له:
    - محطة pickup
    - ومحطة dropoff لاحقًا

    وبالتالي يجب إعادة ترتيب المسار وإزالة تأثير هذا الحجز
    ==============================================================
    */
    await tripRef.update({
      'needsReplanning': true,
      'replanningReason': 'USER_CANCELLED',
      'updatedAt': now,
    });

    /*
    ==============================================================
    5) جلب جميع محطات هذا المستخدم داخل الرحلة الحالية
    ثم تحديثها إلى CANCELLED

    لماذا؟
    حتى:
    - لا تبقى نقطة الالتقاط فعالة
    - لا تبقى نقطة الإنزال فعالة
    - لا تظهر للمستخدم لاحقًا
    ==============================================================
    */
    final tripStopsSnap = await tripRef
        .collection('tripstops')
        .where('passengerId', isEqualTo: userId)
        .get();

    final batch = _firestore.batch();

    for (final doc in tripStopsSnap.docs) {
      batch.update(doc.reference, {
        'status': 'CANCELLED',
        'visibleToPassenger': false,
        'updatedAt': now,
      });
    }

    await batch.commit();
  }
}