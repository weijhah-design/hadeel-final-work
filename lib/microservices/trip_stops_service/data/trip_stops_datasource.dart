/*import 'package:cloud_firestore/cloud_firestore.dart';

// مسارات الكولكشن/السب-كولكشن (Constants)
import '../../../presentation_layer/shared/constants/firestore_paths.dart';

// خدمة فايربيز العامة
import '../../../presentation_layer/shared/services/firebase_service.dart';

/// DataSource مسؤول عن التعامل مع subcollection:
/// trips/{tripId}/tripstops
class TripStopsDataSource {
  /// ناخذ نسخة جاهزة من FirebaseService (يوفر لنا firestore instance)
  final FirebaseService _firebase = FirebaseService();

  /// ================================
  /// جلب محطات الرحلة (مرتبة بالـ sequence)
  /// ================================
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> getTripStops(
    String tripId,
  ) async {
    // نقرأ من:
    // trips -> {tripId} -> tripstops
    final snap = await _firebase.firestore
        .collection(FirestorePaths.trips) // اسم collection: trips
        .doc(tripId) // وثيقة الرحلة
        .collection(FirestorePaths.tripStops) // subcollection: tripstops
        .orderBy('sequence') // ترتيب المحطات
        .get(); // تنفيذ القراءة

    // نرجع الوثائق
    return snap.docs;
  }

  /// ================================
  /// تحديث محطة (مثلاً الحالة أو الترتيب)
  /// ================================
  Future<void> updateStop({
    required String tripId,
    required String stopId,
    int? sequence, // نخليه اختياري عشان نقدر نحدث status فقط
    String? status, // نخليه اختياري
  }) async {
    // نجمع الحقول اللي بنحدثها فقط (بدون ما نرسل null)
    final Map<String, dynamic> updates = {};

    if (sequence != null) updates['sequence'] = sequence;
    if (status != null) updates['status'] = status;

    // إذا ما فيه أي شيء للتحديث، نطلع مباشرة
    if (updates.isEmpty) return;

    // نحدث:
    // trips/{tripId}/tripstops/{stopId}
    await _firebase.firestore
        .collection(FirestorePaths.trips)
        .doc(tripId)
        .collection(FirestorePaths.tripStops)
        .doc(stopId)
        .update(updates);
  }

  /// ================================
  /// تحديث وقت الوصول الفعلي (لما السائق يضغط "وصلت")
  /// ================================
  Future<void> markArrived({
    required String tripId,
    required String stopId,
  }) async {
    await updateStop(
      tripId: tripId,
      stopId: stopId,
    );

    // نحدث الحقل مباشرة هنا (أوضح)
    await _firebase.firestore
        .collection(FirestorePaths.trips)
        .doc(tripId)
        .collection(FirestorePaths.tripStops)
        .doc(stopId)
        .update({
      'actualArrivedAt': FieldValue.serverTimestamp(), // وقت السيرفر
      'status': 'arrived', // حالة جديدة
    });
  }

  /// ================================
  /// تحديث وقت ركوب الطالب (لما السائق يضغط "ركب/تم الحضور")
  /// ================================
  Future<void> markBoarded({
    required String tripId,
    required String stopId,
    required bool attended, // true حضر / false لم يحضر
  }) async {
    await _firebase.firestore
        .collection(FirestorePaths.trips)
        .doc(tripId)
        .collection(FirestorePaths.tripStops)
        .doc(stopId)
        .update({
      'actualBoardedAt': FieldValue.serverTimestamp(),
      'status': attended ? 'done' : 'skipped', // done إذا حضر، skipped إذا غاب
    });
  }
}*/