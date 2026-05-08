/*
===========================================================
اسم الملف: driver_trips_list_controller.dart
الطبقة: Presentation Layer / Driver / Controller

الهدف من الملف:
هذا الكنترولر مسؤول عن تحميل الرحلات المرتبطة بسائق معين
من قاعدة البيانات، حتى تظهر في صفحة قائمة الرحلات.

المسؤوليات:
1- تحميل بيانات الرحلات المرتبطة بالسائق
2- تخزينها في قائمة داخل الكنترولر
3- إدارة حالة التحميل
4- إدارة رسائل الحالة

ملاحظة:
حاليًا نستخدم driver_demo_1 كسائق تجريبي.
لاحقًا سنستبدله بـ UID السائق الحقيقي بعد تسجيل الدخول.
===========================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class DriverTripsListController extends ChangeNotifier {
  /// مرجع قاعدة البيانات
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// معرف السائق الحالي
  final String driverId;

  /// قائمة الرحلات المحملة من قاعدة البيانات
  List<Map<String, dynamic>> trips = [];

  /// هل هناك تحميل جارٍ؟
  bool isLoading = false;

  /// رسالة حالة عامة
  String statusMessage = 'جاهز';

  DriverTripsListController({
    required this.driverId,
  });

  /*
  ===========================================================
  الدالة: loadDriverTrips

  الهدف:
  تحميل جميع الرحلات المرتبطة بالسائق الحالي.

  كيف تعمل؟
  - تبحث داخل collection trips
  - تجلب كل الرحلات التي driverId فيها يساوي driverId الحالي

  المخرجات:
  - تحديث قائمة trips
  - تحديث statusMessage
  ===========================================================
*/
Future<void> loadDriverTrips() async {
  isLoading = true;
  statusMessage = 'جاري تحميل الرحلات...';
  notifyListeners();

  try {
    final snapshot = await _db
        .collection('trips')
        .where('driverId', isEqualTo: driverId)
        .where('status', whereNotIn: ['COMPLETED'])
        .get();

    final List<Map<String, dynamic>> loaded = [];

    for (final doc in snapshot.docs) {
      final data = doc.data();
      data['tripId'] = doc.id;

      // ── تحويل startAt (Timestamp) → startTimeLabel ──────────────
      // نعطي الأولوية لـ startAt لأنه المصدر الصحيح للوقت
      final startAt = data['startAt'] as Timestamp?;
      if (startAt != null) {
        final dt = startAt.toDate();
        final hour12 = dt.hour == 0
            ? 12
            : dt.hour > 12
                ? dt.hour - 12
                : dt.hour;
        final minute = dt.minute.toString().padLeft(2, '0');
        final period = dt.hour >= 12 ? 'PM' : 'AM';
        data['startTimeLabel'] = '$hour12:$minute $period';
      }
      // إذا لم يوجد startAt يُبقي startTimeLabel كما هو من Firestore

      final stopsSnap = await _db
          .collection('trips')
          .doc(doc.id)
          .collection('tripstops')
          .get();

      final pickups = stopsSnap.docs
          .where((s) => s.data()['stopType'] == 'pickup')
          .toList();

      data['passengersCount'] = pickups.length;

      final dropoffs = stopsSnap.docs
          .where((s) => s.data()['stopType'] == 'dropoff')
          .toList();

      data['destination'] = dropoffs.isNotEmpty
          ? dropoffs.first.data()['label'] as String? ?? ''
          : '';

      loaded.add(data);
    }

    trips = loaded;
    statusMessage = trips.isEmpty
        ? 'لا توجد رحلات مرتبطة بهذا السائق'
        : 'تم تحميل ${trips.length} رحلة بنجاح';
  } catch (e) {
    statusMessage = 'فشل تحميل الرحلات: $e';
  } finally {
    isLoading = false;
    notifyListeners();
  }
}
}