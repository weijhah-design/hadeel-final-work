/*
======================================================================
اسم الملف:
live_location_service.dart

الطبقة:
Presentation Layer / Shared / Services

الهدف من الملف:
توفير خدمة تتبع الموقع الحي للسائق باستخدام GPS الجهاز.

ما الذي يفعله هذا الملف؟
1- التحقق من صلاحيات الموقع
2- طلب صلاحيات الموقع إذا لم تكن ممنوحة
3- تشغيل stream حي لموقع الجهاز
4- إعادة Position بشكل مستمر لاستخدامه في:
   - تحريك الباص على الخريطة
   - تحديث ETA
   - تحديث المسار
   - تخزين الموقع الحالي لاحقًا في Firestore

مهم جدًا:
هذا الملف لا يرسم الخريطة
ولا يحسب ETA
ولا يعيد التخطيط

هو فقط:
- يوفر الموقع الحي بشكل مستمر
======================================================================
*/

import 'package:geolocator/geolocator.dart';

class LiveLocationService {
  /*
  ======================================================================
  الدالة: ensureLocationPermission

  الهدف:
  التأكد من أن صلاحيات الموقع مفعلة ومسموح بها.

  ماذا تفعل؟
  1- تتحقق هل خدمة الموقع مفعلة في الجهاز
  2- تتحقق من صلاحيات التطبيق
  3- تطلب الصلاحية إذا كانت مرفوضة
  4- ترجع false بدل Exception عند الفشل
     (يمنع crash على الـ emulator أو الأجهزة بدون GPS)

  Input:
  - لا يوجد

  Output:
  - Future<bool>
  - true  = الصلاحية مفعلة والتطبيق جاهز
  - false = الصلاحية غير متاحة (بدون crash)
  ======================================================================
  */
  Future<bool> ensureLocationPermission() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        // خدمة الموقع غير مفعلة — نرجع false بدل Exception
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        // تم رفض الصلاحية — نرجع false بدل Exception
        return false;
      }

      if (permission == LocationPermission.deniedForever) {
        // الصلاحية مرفوضة نهائيًا — نرجع false بدل Exception
        return false;
      }

      // كل شيء جاهز
      return true;
    } catch (_) {
      // أي خطأ غير متوقع — نرجع false بدل crash
      return false;
    }
  }

  /*
  ======================================================================
  الدالة: getCurrentPositionOnce

  الهدف:
  جلب الموقع الحالي مرة واحدة فقط.

  Input:
  - لا يوجد

  Output:
  - Position:
    يحتوي latitude و longitude والمعلومات الأخرى
  ======================================================================
  */
  Future<Position> getCurrentPositionOnce() async {
    await ensureLocationPermission();

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  /*
  ======================================================================
  الدالة: getLivePositionStream

  الهدف:
  تشغيل stream حي لموقع الجهاز.

  ماذا تفعل؟
  - تعيد stream مستمر
  - كلما تحرك الجهاز يتم إرسال موقع جديد

  الإعدادات الحالية:
  - accuracy = high
  - distanceFilter = 5 متر
    يعني لا يرسل تحديثًا جديدًا إلا إذا تحرك الجهاز 5 أمتار تقريبًا

  Input:
  - لا يوجد

  Output:
  - Stream<Position>
  ======================================================================
  */
  Stream<Position> getLivePositionStream() {
    const LocationSettings settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );

    return Geolocator.getPositionStream(
      locationSettings: settings,
    );
  }
}