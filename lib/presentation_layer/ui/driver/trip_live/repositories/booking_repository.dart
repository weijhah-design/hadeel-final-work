/*
======================================================================
اسم الملف: booking_repository.dart

الطبقة: Presentation Layer / Driver / Trip Live / Repositories

الهدف:
مركزة جميع عمليات القراءة والكتابة على مجموعة bookings في Firestore.

الفلسفة:
- كنترولر السائق يتعامل مع passengerId وليس bookingId.
- صفحات الراكب تعتمد على booking.
- هذا الملف هو الجسر بين الطرفين.

مهم:
هذا الملف لا يُستخدم لإنشاء أو إلغاء الحجوزات.
الإلغاء يتم من الراكب فقط.
هذا الملف فقط لتحديث حالة booking عند حدوث أحداث تشغيلية من السائق.

[مهم في هذه النسخة]
لم يتم وضع Validation Layer التشغيلية هنا،
لأن هذا الملف ليس مكان قواعد الـ State Machine.

التحقق التشغيلي الحقيقي يجب أن يبقى في:
- TripPassengerActionsController
- DriverTripLiveController

أما هنا فنضيف فقط:
- Data Guards خفيفة
- حماية من القيم الفارغة
- تقليل الكتابات الناقصة أو الطلبات غير المنطقية
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class BookingRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /*
  ======================================================================
  الدالة: findBookingDocIdByPassengerId

  الهدف:
  إيجاد معرف مستند الحجز المرتبط بهذا الراكب في هذه الرحلة.

  لماذا نحتاجها؟
  كنترولر السائق يتعامل مع passengerId وليس bookingId.
  لكن صفحات الراكب تعتمد على booking.
  لذلك نبحث عبر: tripId + passengerId

  [إضافة]
  أضفنا حماية خفيفة:
  - إذا كان tripId أو passengerId فارغًا لا نرسل query غير مفيد
  ======================================================================
  */
  Future<String?> findBookingDocIdByPassengerId({
    required String tripId,
    required String passengerId,
  }) async {
    // ────────────────────────────────────────────────────────────────
    // حماية خفيفة: لا نبحث إذا كانت المدخلات الأساسية فارغة
    // ────────────────────────────────────────────────────────────────
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ findBookingDocIdByPassengerId: tripId فارغ');
      return null;
    }

    if (passengerId.trim().isEmpty) {
      debugPrint('⚠️ findBookingDocIdByPassengerId: passengerId فارغ');
      return null;
    }

    final query = await _db
        .collection('bookings')
        .where('tripId', isEqualTo: tripId)
        .where('userId', isEqualTo: passengerId)
        .limit(1)
        .get();

    if (query.docs.isEmpty) {
      debugPrint('⚠️ لم يتم العثور على booking للراكب $passengerId');
      return null;
    }

    return query.docs.first.id;
  }

  /*
  ======================================================================
  الدالة: updateBookingForPassenger

  الهدف:
  تحديث حالة booking للراكب عند حدوث حدث تشغيلي من السائق.

  أمثلة على الحالات:
  - ARRIVED     → السائق وصل لنقطة الالتقاط
  - BOARDED     → الراكب صعد الباص
  - NO_SHOW     → الراكب لم يحضر
  - COMPLETED   → الراكب وصل وجهته
  - CANCELLED   → تم معالجة أثر إلغاء الراكب

  مهم:
  هذه الدالة لا تُستخدم لإنشاء أو إلغاء الحجز.

  [إضافة]
  أضفنا حمايات خفيفة:
  - إذا كانت data فارغة لا نرسل كتابة بلا معنى
  - إذا تعذر العثور على booking لا نحاول التحديث
  ======================================================================
  */
  Future<void> updateBookingForPassenger({
    required String tripId,
    required String passengerId,
    required Map<String, dynamic> data,
  }) async {
    // ────────────────────────────────────────────────────────────────
    // حماية خفيفة: لا نكمل إذا لم توجد بيانات للتحديث
    // ────────────────────────────────────────────────────────────────
    if (data.isEmpty) {
      debugPrint('⚠️ updateBookingForPassenger: data فارغة');
      return;
    }

    final bookingDocId = await findBookingDocIdByPassengerId(
      tripId: tripId,
      passengerId: passengerId,
    );

    if (bookingDocId == null) return;

    await _db.collection('bookings').doc(bookingDocId).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}