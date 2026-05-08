// استيراد مكتبة الخرائط للإحداثيات
import 'package:google_maps_flutter/google_maps_flutter.dart';

// مديل (نموذج) لتمثيل بيانات الرحلة المحجوزة
class BookedTrip {
  final String? bookingId; // معرف الحجز الحقيقي في قاعدة البيانات
  final String? tripId; // معرف الرحلة
  final String? companyId; // معرف الشركة
  final String title; // اسم الرحلة
  final String university; // اسم الجامعة (أو المسار)
  final String time; // وقت الرحلة
  final LatLng departureLatLng; // إحداثيات نقطة الانطلاق
  final String departureAddress; // عنوان نقطة الانطلاق
  final LatLng arrivalLatLng; // إحداثيات نقطة الوصول
  final String arrivalAddress; // عنوان نقطة الوصول

  // منشئ الكلاس (Constructor) لتجهيز البيانات
  BookedTrip({
    this.bookingId,
    this.tripId,
    this.companyId,
    required this.title,
    required this.university,
    required this.time,
    required this.departureLatLng,
    required this.departureAddress,
    required this.arrivalLatLng,
    required this.arrivalAddress,
  });
}
