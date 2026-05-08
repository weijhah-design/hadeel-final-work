import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/constants/firestore_paths.dart';

/// TripEventsDatasource
/// -------------------
/// طبقة Data Source مسؤولة فقط عن:
/// - الكتابة/القراءة من Firestore لمسار أحداث الرحلة (Trip Events)
/// - بدون أي منطق Business (مثل حساب متوسط التأخر)؛ هذا يروح لخدمات أعلى
class TripEventsDatasource {
  /// مرجع قاعدة بيانات Firestore
  /// نحقنه (Dependency Injection) للاختبارات أو نستخدم instance الافتراضي
  final FirebaseFirestore _db;

  /// Constructor
  /// - إذا ما انحقن db، نستخدم FirebaseFirestore.instance
  TripEventsDatasource({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// _eventsRef
  /// ----------
  /// يبني مرجع الـ Collection الخاص بالأحداث:
  /// trips/{tripId}/events
  ///
  /// [tripId] معرف الرحلة
  /// يرجع CollectionReference عشان نستخدمه للإضافة والقراءة
  CollectionReference<Map<String, dynamic>> _eventsRef(String tripId) {
    return _db
        .collection(FirestorePaths.trips) // اسم Collection trips
        .doc(tripId) // Document داخل trips يمثل رحلة معينة
        .collection(FirestorePaths.tripEvents); // Subcollection events
  }

  /// addEvent
  /// --------
  /// يضيف حدث جديد إلى trips/{tripId}/events
  ///
  /// لماذا نضيف Events؟
  /// - لتتبع ما حصل فعليًا بالرحلة (ARRIVED, BOARDED, NO_SHOW, ...)
  /// - لاحقًا Cloud Function أو Analytics Service يحول هذه الأحداث إلى إحصائيات
  ///
  /// المدخلات:
  /// - [tripId] معرف الرحلة
  /// - [type] نوع الحدث (ARRIVED / BOARDED / NO_SHOW / ...)
  /// - [stopId] معرف نقطة التوقف (اختياري حسب نوع الحدث)
  /// - [passengerId] معرف الراكب (مهم لحساب سلوك الطالب/الراكب)
  /// - [meta] بيانات إضافية مرنة لأي سياق
  Future<void> addEvent({
    required String tripId,
    required String type,
    String? stopId,
    String? passengerId,
    Map<String, dynamic>? meta,
  }) async {
    // نضيف document جديد داخل events بـ autoId
    await _eventsRef(tripId).add({
      "type": type, // نوع الحدث
      "stopId": stopId, // نقطة التوقف المرتبطة (إن وجدت)
      "passengerId": passengerId, // الراكب المرتبط (إن وجد)
      "ts":
          FieldValue.serverTimestamp(), // وقت الحدث من السيرفر (أفضل من وقت الجهاز)
      "meta": meta ?? {}, // بيانات إضافية، لو null نخليها {}
    });
  }
}