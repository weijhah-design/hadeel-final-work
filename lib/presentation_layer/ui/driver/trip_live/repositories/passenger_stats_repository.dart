/*
======================================================================
اسم الملف: passenger_stats_repository.dart

الطبقة: Presentation Layer / Driver / Trip Live / Repositories

الهدف:
مركزة جميع عمليات تحديث الإحصائيات التاريخية للراكب في Firestore.

هذه الإحصائيات تُستخدم لاحقًا في:
- حساب ETA الذكي (dwellSeconds / biasSeconds)
- تقييم مخاطر الراكب (riskScore)
- تحسين DVRP scoring

مهم:
هذا الملف لا يقرأ أي حالة UI.
كل دالة هنا مسؤولة عن حدث تشغيلي واحد فقط.
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class PassengerStatsRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /*
  ======================================================================
  الدالة: _computeRiskScore (private)

  الهدف:
  حساب درجة مخاطر الراكب بناءً على سجله التاريخي.

  المعادلة:
  riskScore = (noShowCount × 0.15) + (cancelCount × 0.10)
  القيمة محصورة بين 0.0 و 1.0

  كلما ارتفعت القيمة كلما زادت مخاطر عدم حضور الراكب.
  ======================================================================
  */
  double _computeRiskScore({
    required int noShowCount,
    required int cancelCount,
  }) {
    final double value = (noShowCount * 0.15) + (cancelCount * 0.10);
    if (value > 1.0) return 1.0;
    if (value < 0.0) return 0.0;
    return value;
  }

  /*
  ======================================================================
  الدالة: updateStatsOnBoarded

  الهدف:
  تحديث إحصائيات الراكب عند صعوده الباص:
  - زيادة boardedCount
  - تحديث متوسط وقت الانتظار (avgBoardingDelaySec)
  - تحديث متوسط وقت التوقف (avgDwellSec)
  - إعادة حساب riskScore
  ======================================================================
  */
  Future<void> updateStatsOnBoarded({
    required String passengerId,
    required int waitingTimeSec,
  }) async {
    try {
      final passengerRef = _db.collection('passengers').doc(passengerId);
      final passengerDoc = await passengerRef.get();
      final data = passengerDoc.data() ?? {};

      final int oldBoardedCount = _safeToInt(data['boardedCount']);
      final int newBoardedCount = oldBoardedCount + 1;

      final int oldAvgBoardingDelaySec =
          _safeToInt(data['avgBoardingDelaySec']);
      final int newAvgBoardingDelaySec = oldBoardedCount == 0
          ? waitingTimeSec
          : ((oldAvgBoardingDelaySec * oldBoardedCount) + waitingTimeSec) ~/
              newBoardedCount;

      final int oldAvgDwellSec = _safeToInt(data['avgDwellSec']);
      final int newAvgDwellSec = oldBoardedCount == 0
          ? waitingTimeSec
          : ((oldAvgDwellSec * oldBoardedCount) + waitingTimeSec) ~/
              newBoardedCount;

      final int noShowCount = _safeToInt(data['noShowCount']);
      final int cancelCount = _safeToInt(data['cancelCount']);

      final double newRiskScore = _computeRiskScore(
        noShowCount: noShowCount,
        cancelCount: cancelCount,
      );

      await passengerRef.set({
        'boardedCount': newBoardedCount,
        'lastBoardingDelaySec': waitingTimeSec,
        'avgBoardingDelaySec': newAvgBoardingDelaySec,
        'avgDwellSec': newAvgDwellSec,
        'riskScore': newRiskScore,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('⚠️ فشل تحديث إحصائيات الراكب $passengerId عند الصعود: $e');
    }
  }

  /*
  ======================================================================
  الدالة: updateStatsOnNoShow

  الهدف:
  تحديث إحصائيات الراكب عند تسجيل عدم حضوره:
  - زيادة noShowCount
  - إعادة حساب riskScore
  ======================================================================
  */
  Future<void> updateStatsOnNoShow({
    required String passengerId,
  }) async {
    try {
      final passengerRef = _db.collection('passengers').doc(passengerId);
      final passengerDoc = await passengerRef.get();
      final data = passengerDoc.data() ?? {};

      final int newNoShowCount = _safeToInt(data['noShowCount']) + 1;
      final int cancelCount = _safeToInt(data['cancelCount']);

      final double newRiskScore = _computeRiskScore(
        noShowCount: newNoShowCount,
        cancelCount: cancelCount,
      );

      await passengerRef.set({
        'noShowCount': newNoShowCount,
        'riskScore': newRiskScore,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('⚠️ فشل تحديث إحصائيات الراكب $passengerId عند NoShow: $e');
    }
  }

  /*
  ======================================================================
  الدالة: updateStatsOnCancelled

  الهدف:
  تحديث إحصائيات الراكب عند معالجة أثر إلغائه:
  - زيادة cancelCount
  - إعادة حساب riskScore
  ======================================================================
  */
  Future<void> updateStatsOnCancelled({
    required String passengerId,
  }) async {
    try {
      final passengerRef = _db.collection('passengers').doc(passengerId);
      final passengerDoc = await passengerRef.get();
      final data = passengerDoc.data() ?? {};

      final int noShowCount = _safeToInt(data['noShowCount']);
      final int newCancelCount = _safeToInt(data['cancelCount']) + 1;

      final double newRiskScore = _computeRiskScore(
        noShowCount: noShowCount,
        cancelCount: newCancelCount,
      );

      await passengerRef.set({
        'cancelCount': newCancelCount,
        'riskScore': newRiskScore,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint(
        '⚠️ فشل تحديث إحصائيات الراكب $passengerId عند الإلغاء: $e',
      );
    }
  }

  /*
  ======================================================================
  الدالة: _safeToInt (private helper)

  الهدف:
  تحويل آمن لأي قيمة رقمية إلى int لتجنب أخطاء النوع
  عند قراءة البيانات من Firestore.
  ======================================================================
  */
  int _safeToInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }
}