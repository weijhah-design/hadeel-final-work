/*
======================================================================
اسم الملف:
route_optimizer_service.dart

الطبقة:
Microservices / Route Optimization Service

الهدف من الملف:
هذا الملف مسؤول عن ترتيب نقاط التوقف Stops الخاصة برحلة معينة
بشكل ذكي باستخدام:
1- ETA Engine
2- DVRP Scoring Engine

مهم جدًا:
هذا الملف لا يحسب ETA من الصفر،
بل يعتمد على ETA Engine لجلب:
- driveSeconds
- dwellSeconds
- biasSeconds

ثم يستخدم DVRP Scoring Engine لاتخاذ القرار النهائي.

ماذا يفعل هذا الملف؟
- يقرأ stops من Firestore
- يقرأ بيانات الركاب المرتبطة بها
- يجلب ETA metrics لكل stop
- يحسب nearestDriveSeconds
- يطلب score breakdown من DVRP engine
- يعيد قائمة stops مرتبة

ماذا لا يفعل؟
- لا يرسم خرائط
- لا يبني Widgets
- لا يكتب الترتيب الجديد داخل Firestore
- لا ينفذ replanning الكامل بعد
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'package:flutter_weijhah_app/microservices/route_optimization_service/dvrp_scoring_engine.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/constants/firestore_paths.dart';
import 'package:flutter_weijhah_app/microservices/eta_service/eta_service.dart';

/// ====================================================================
/// نموذج النتيجة النهائية بعد ترتيب stop واحدة
///
/// الهدف:
/// إعادة stop واحدة بعد تقييمها مع جميع التفاصيل التي نحتاجها
/// لعرضها في الواجهة أو استخدامها لاحقًا في إعادة التخطيط.
///
/// ملاحظة:
/// هذا النموذج يحتوي:
/// 1- القيم القادمة من ETA Engine
/// 2- النتيجة النهائية القادمة من DVRP
/// 3- شرح breakdown الكامل للقرار
///
/// الحقول:
/// - stopId: معرف stop
/// - label: اسم stop
/// - passengerId: معرف الراكب
/// - stopType: نوع stop (pickup / dropoff)
/// - location: موقع stop
///
/// - score: الدرجة النهائية
///
/// - driveSeconds: زمن القيادة إلى stop
/// - dwellSeconds: زمن الخدمة/التوقف
/// - biasSeconds: التصحيح التاريخي
///
/// - serviceCost: الكلفة الأساسية القادمة من ETA
/// - noShowPenalty: عقوبة الغياب
/// - cancelPenalty: عقوبة الإلغاء
/// - riskPenalty: عقوبة المخاطر
/// - phasePenalty: عقوبة اختلاف المرحلة
/// - distancePenalty: عقوبة البعد الكبير
/// - clusterPenalty: عقوبة الخروج عن النطاق المحلي
/// - readinessBonus: خصم الجاهزية
/// ====================================================================
class OptimizedStopResult {
  final String stopId;
  final String label;
  final String passengerId;
  final String stopType;
  final GeoPoint location;

  final double score;

  final int driveSeconds;
  final int dwellSeconds;
  final int biasSeconds;

  final double serviceCost;
  final double noShowPenalty;
  final double cancelPenalty;
  final double riskPenalty;
  final double phasePenalty;
  final double distancePenalty;
  final double clusterPenalty;
  final double readinessBonus;

  const OptimizedStopResult({
    required this.stopId,
    required this.label,
    required this.passengerId,
    required this.stopType,
    required this.location,
    required this.score,
    required this.driveSeconds,
    required this.dwellSeconds,
    required this.biasSeconds,
    required this.serviceCost,
    required this.noShowPenalty,
    required this.cancelPenalty,
    required this.riskPenalty,
    required this.phasePenalty,
    required this.distancePenalty,
    required this.clusterPenalty,
    required this.readinessBonus,
  });
}

/// ====================================================================
/// خدمة تحسين ترتيب التوقفات
///
/// الهدف:
/// ترتيب stops الرحلة الحالية بالاعتماد على:
/// - ETA Engine
/// - DVRP Scoring Engine
/// ====================================================================
class RouteOptimizerService {
  /// مرجع Firestore
  final FirebaseFirestore _db;

  /// خدمة ETA
  final EtaService _etaService;

  /// محرك DVRP
  final DvrpScoringEngine _scoringEngine;

  /*
  ======================================================================
  كاش داخلي لأوقات القيادة بين نقطتين

  الهدف:
  تجنب إعادة إرسال طلبات Google Directions API
  لنفس الزوج من النقاط خلال نفس عملية التحسين.

  المفتاح: "lat1,lng1|lat2,lng2"
  القيمة: وقت القيادة بالثواني

  ملاحظة:
  هذا الكاش محلي داخل الجلسة فقط (in-memory).
  يُمسح تلقائياً عند إنشاء كائن جديد من الخدمة.
  ======================================================================
  */
  final Map<String, int> _driveSecondsCache = {};

  /*
  ======================================================================
  المُنشئ

  الهدف:
  إنشاء الخدمة مع إمكانية حقن dependencies أثناء الاختبار.

  Input:
  - db: قاعدة البيانات (اختياري)
  - etaService: خدمة ETA (اختياري)
  - scoringEngine: محرك DVRP (اختياري)

  Output:
  - كائن جاهز لتنفيذ تحسين الترتيب
  ======================================================================
  */
  RouteOptimizerService({
    FirebaseFirestore? db,
    EtaService? etaService,
    DvrpScoringEngine? scoringEngine,
  })  : _db = db ?? FirebaseFirestore.instance,
        _etaService = etaService ?? EtaService(),
        _scoringEngine = scoringEngine ?? DvrpScoringEngine();

  /*
  ======================================================================
  الدالة: getTripStopsForPhase

  الهدف:
  جلب جميع stops الخاصة برحلة معينة ثم تصفيتها بحسب phase الحالية.

  Input:
  - tripId: رقم الرحلة
  - phase: المرحلة الحالية للرحلة (pickup أو dropoff)

  Output:
  - قائمة docs تمثل stops المطابقة للمرحلة الحالية
  ======================================================================
  */
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> getTripStopsForPhase({
    required String tripId,
    required String phase,
  }) async {
    final snap = await _db
        .collection(FirestorePaths.trips)
        .doc(tripId)
        .collection(FirestorePaths.tripStops)
        .orderBy('sequence')
        .get();

    return snap.docs.where((doc) {
  final data = doc.data();
  final status = data['status'] as String? ?? '';
  final done = ['BOARDED', 'NO_SHOW', 'CANCELLED', 'DROPPED_OFF'];
  return data['stopType'] == phase && !done.contains(status);
}).toList();
  }

  /*
  ======================================================================
  الدالة: getPassengerStats

  الهدف:
  قراءة البيانات السلوكية الخاصة بالراكب من Firestore.

  Input:
  - passengerId: معرف الراكب

  Output:
  - Map تحتوي بيانات الراكب
  - أو {} إذا لم يوجد مستند
  ======================================================================
  */
  Future<Map<String, dynamic>> getPassengerStats({
    required String passengerId,
  }) async {
    final doc = await _db
        .collection(FirestorePaths.passengers)
        .doc(passengerId)
        .get();

    if (!doc.exists) {
      return {};
    }

    return doc.data() ?? {};
  }

  /*
  ======================================================================
  الدالة: resolveDriverOrigin

  الهدف:
  تحديد موقع السائق الحالي الذي سنحسب منه ETA.

  الأولوية:
  1- currentDriverLocation من مستند الرحلة
  2- موقع الجهاز الحالي كحل بديل

  Input:
  - tripId: رقم الرحلة

  Output:
  - GeoPoint يمثل موقع السائق الحالي
  ======================================================================
  */
  Future<GeoPoint> resolveDriverOrigin({
    required String tripId,
  }) async {
    final dbLocation = await _etaService.getTripCurrentDriverLocation(
      tripId: tripId,
    );

    if (dbLocation != null) {
      return dbLocation;
    }

    final position = await _etaService.getDriverCurrentPosition();

    return GeoPoint(position.latitude, position.longitude);
  }

  /*
  ======================================================================
  الدالة: buildEtaMetricsForStop

  الهدف:
  جلب القيم الأساسية الخاصة بالـ ETA لstop واحدة.

  هذه الدالة هي "نقطة الربط" بين:
  ETA Engine و Route Optimizer.

  Input:
  - tripId: رقم الرحلة
  - stopId: رقم stop
  - origin: موقع السائق الحالي

  Output:
  - Map يحتوي:
    - driveSeconds
    - dwellSeconds
    - biasSeconds
  ======================================================================
  */
  Future<Map<String, dynamic>> buildEtaMetricsForStop({
    required String tripId,
    required String stopId,
    required GeoPoint origin,
  }) async {
    final stopData = await _etaService.getTripStopData(
      tripId: tripId,
      stopId: stopId,
    );

    final passengerId = stopData['passengerId'] as String?;
    final stopType = stopData['stopType'] as String?;
    final location = stopData['location'] as GeoPoint?;

    if (passengerId == null || passengerId.isEmpty) {
      throw Exception('الحقل passengerId غير موجود في stop');
    }

    if (stopType == null || stopType.isEmpty) {
      throw Exception('الحقل stopType غير موجود في stop');
    }

    if (location == null) {
      throw Exception('الحقل location غير موجود في stop');
    }

    final etaResult = await _etaService.calculateSmartEta(
      origin: origin,
      destination: location,
      passengerId: passengerId,
      stopType: stopType,
    );

    return {
      'driveSeconds': etaResult.driveSeconds,
      'dwellSeconds': etaResult.dwellSeconds,
      'biasSeconds': etaResult.biasSeconds,
    };
  }

  /*
  ======================================================================
  الدالة: findNearestDriveSeconds

  الهدف:
  إيجاد أقل driveSeconds بين جميع stops المرشحة.

  Input:
  - etaMetricsByStopId:
    خريطة تربط stopId بمقاييس ETA الخاصة بها

  Output:
  - أقرب زمن قيادة موجود
  - أو 0 إذا كانت القائمة فارغة
  ======================================================================
  */
  int findNearestDriveSeconds({
    required Map<String, Map<String, dynamic>> etaMetricsByStopId,
  }) {
    if (etaMetricsByStopId.isEmpty) {
      return 0;
    }

    int nearest = 999999;

    for (final metrics in etaMetricsByStopId.values) {
      final driveSeconds = metrics['driveSeconds'] as int? ?? 0;

      if (driveSeconds < nearest) {
        nearest = driveSeconds;
      }
    }

    return nearest == 999999 ? 0 : nearest;
  }

  /*
  ======================================================================
  الدالة: optimizeTripStops

  الهدف:
  ترتيب جميع stops الخاصة برحلة معينة ومرحلة معينة
  باستخدام:
  - ETA metrics
  - passenger behavior
  - DVRP scoring breakdown

  Input:
  - tripId: رقم الرحلة
  - phase: المرحلة الحالية (pickup أو dropoff)

  Output:
  - List<OptimizedStopResult>
    قائمة stops مرتبة من الأفضل إلى الأقل أولوية
  ======================================================================
  */
  Future<List<OptimizedStopResult>> optimizeTripStops({
    required String tripId,
    required String phase,
  }) async {
    final GeoPoint origin = await resolveDriverOrigin(
      tripId: tripId,
    );

    // ─── [DVRP DEBUG] موقع السائق والمرحلة ─────────────────────────
    if (kDebugMode) {
      debugPrint('═══════════════════════════════════════════════');
      debugPrint('🚌 [DVRP-DEBUG] بدء تحسين المسار');
      debugPrint('   ▸ tripId    : $tripId');
      debugPrint('   ▸ phase     : $phase');
      debugPrint('   ▸ driverLat : ${origin.latitude}');
      debugPrint('   ▸ driverLng : ${origin.longitude}');
      debugPrint('═══════════════════════════════════════════════');
    }
    // ────────────────────────────────────────────────────────────────

    final stops = await getTripStopsForPhase(
      tripId: tripId,
      phase: phase,
    );

    if (stops.isEmpty) {
      if (kDebugMode) {
        debugPrint('⚠️ [DVRP-DEBUG] لا توجد محطات مطابقة للمرحلة "$phase" — تحقق من stopType وstatus في Firestore');
      }
      return [];
    }

    /*
    ==============================================================
    1) جلب ETA metrics لكل stop
    ==============================================================
    */
    final Map<String, Map<String, dynamic>> etaMetricsByStopId = {};

    for (final stopDoc in stops) {
      final metrics = await buildEtaMetricsForStop(
        tripId: tripId,
        stopId: stopDoc.id,
        origin: origin,
      );

      etaMetricsByStopId[stopDoc.id] = metrics;
    }

    /*
    ==============================================================
    [كاش مسبق] تهيئة أوقات القيادة من موقع السائق إلى كل محطة

    هذه القيم محسوبة بالفعل أثناء جلب ETA metrics.
    نخزنها في الكاش الآن حتى لا يُعيد الـ Lookahead
    إرسال نفس الطلبات إلى Google Directions API.
    ==============================================================
    */
    for (final stopDoc in stops) {
      final stopData = stopDoc.data();
      final location = stopData['location'] as GeoPoint?;
      final metrics  = etaMetricsByStopId[stopDoc.id];

      if (location != null && metrics != null) {
        final key = _cacheKey(origin, location);
        _driveSecondsCache[key] = metrics['driveSeconds'] as int? ?? 0;
      }
    }

    /*
    ==============================================================
    2) إيجاد أقرب stop زمنيًا
    ==============================================================
    */
    final int nearestDriveSeconds = findNearestDriveSeconds(
      etaMetricsByStopId: etaMetricsByStopId,
    );

    /*
    ==============================================================
    3) بناء النتائج النهائية
    ==============================================================
    */
    final List<OptimizedStopResult> optimized = [];

    for (final stopDoc in stops) {
      final stopData = stopDoc.data();

      final String stopId = stopDoc.id;
      final String passengerId = stopData['passengerId'] ?? '';
      final String label = stopData['label'] ?? 'Unnamed stop';
      final String stopType = stopData['stopType'] ?? phase;
      final GeoPoint location = stopData['location'] as GeoPoint;

      final passengerStats = await getPassengerStats(
        passengerId: passengerId,
      );

      final metrics = etaMetricsByStopId[stopId] ?? {};

      final int driveSeconds = metrics['driveSeconds'] as int? ?? 0;
      final int dwellSeconds = metrics['dwellSeconds'] as int? ?? 0;
      final int biasSeconds = metrics['biasSeconds'] as int? ?? 0;

      final int noShowCount =
          passengerStats['noShowCount'] is int
              ? passengerStats['noShowCount']
              : 0;

      final int cancelCount =
          passengerStats['cancelCount'] is int
              ? passengerStats['cancelCount']
              : 0;

      final double riskScore =
          passengerStats['riskScore'] is num
              ? (passengerStats['riskScore'] as num).toDouble()
              : 0.0;

      /*
      ============================================================
      نطلب breakdown الكامل من DVRP engine
      ============================================================
      */
      final breakdown = _scoringEngine.calculateStopScoreBreakdown(
        driveSeconds: driveSeconds,
        dwellSeconds: dwellSeconds,
        biasSeconds: biasSeconds,
        noShowCount: noShowCount,
        cancelCount: cancelCount,
        riskScore: riskScore,
        phase: phase,
        stopType: stopType,
        nearestDriveSeconds: nearestDriveSeconds,
        // [تعديل] خُفِّض حد النطاق المحلي من 240 إلى 180 ثانية
      // لأن 3 دقائق هي الحد المنطقي للتنقل المحلي في المدن السعودية.
      // أي محطة تتجاوز هذا الحد تُعاقَب بـ clusterPenalty أعلى.
      localClusterDriveThresholdSeconds: 180,
      );

      // ─── [DVRP DEBUG] breakdown كامل لكل محطة ───────────────────
      if (kDebugMode) {
        debugPrint('───────────────────────────────────────────────');
        debugPrint('📍 [DVRP-DEBUG] محطة: $label');
        debugPrint('   ▸ stopId       : $stopId');
        debugPrint('   ▸ passengerId  : $passengerId');
        debugPrint('   ▸ stopType     : $stopType  |  phase: $phase');
        debugPrint('   ▸ lat          : ${location.latitude}');
        debugPrint('   ▸ lng          : ${location.longitude}');
        debugPrint('   ── ETA metrics ────────────────────────────');
        debugPrint('   ▸ driveSeconds : $driveSeconds ث');
        debugPrint('   ▸ dwellSeconds : $dwellSeconds ث');
        debugPrint('   ▸ biasSeconds  : $biasSeconds ث');
        debugPrint('   ── Passenger stats ────────────────────────');
        debugPrint('   ▸ noShowCount  : $noShowCount');
        debugPrint('   ▸ cancelCount  : $cancelCount');
        debugPrint('   ▸ riskScore    : $riskScore');
        debugPrint('   ── DVRP score breakdown ───────────────────');
        debugPrint('   ▸ serviceCost     : ${breakdown.serviceCost}');
        debugPrint('   ▸ noShowPenalty   : ${breakdown.noShowPenalty}');
        debugPrint('   ▸ cancelPenalty   : ${breakdown.cancelPenalty}');
        debugPrint('   ▸ riskPenalty     : ${breakdown.riskPenalty}');
        debugPrint('   ▸ phasePenalty    : ${breakdown.phasePenalty}  ${breakdown.phasePenalty > 0 ? "⚠️ stopType != phase" : "✅"}');
        debugPrint('   ▸ distancePenalty : ${breakdown.distancePenalty}');
        debugPrint('   ▸ clusterPenalty  : ${breakdown.clusterPenalty}');
        debugPrint('   ▸ readinessBonus  : -${breakdown.readinessBonus}  ${breakdown.readinessBonus > 0 ? "✅ راكب موثوق" : ""}');
        debugPrint('   ▸ nearestDriveSeconds: $nearestDriveSeconds ث');
        debugPrint('   ══ FINAL SCORE : ${breakdown.finalScore} ══');
      }
      // ────────────────────────────────────────────────────────────────

      optimized.add(
        OptimizedStopResult(
          stopId: stopId,
          label: label,
          passengerId: passengerId,
          stopType: stopType,
          location: location,
          score: breakdown.finalScore,
          driveSeconds: driveSeconds,
          dwellSeconds: dwellSeconds,
          biasSeconds: biasSeconds,
          serviceCost: breakdown.serviceCost,
          noShowPenalty: breakdown.noShowPenalty,
          cancelPenalty: breakdown.cancelPenalty,
          riskPenalty: breakdown.riskPenalty,
          phasePenalty: breakdown.phasePenalty,
          distancePenalty: breakdown.distancePenalty,
          clusterPenalty: breakdown.clusterPenalty,
          readinessBonus: breakdown.readinessBonus,
        ),
      );
    }

    /*
    ==============================================================
    4) Cluster-First: تقسيم المحطات إلى طبقتين

    الفلسفة الأساسية لـ Weijhah:
    ─────────────────────────────────────────────────────
    التقارب الجغرافي يجب أن يسبق دائماً التقييم السلوكي.
    مهما كان الراكب البعيد موثوقاً أو سريعاً،
    لا يجوز أن يكون Stop 1 إذا وُجدت محطات أقرب منه بفارق كبير.

    السبب:
    العقوبات الحالية (distancePenalty, clusterPenalty) هي ناعمة (Soft).
    وهذا يعني أن راكباً بعيداً بسلوك جيد يمكنه دائماً أن يتجاوز
    راكباً قريباً بسلوك سيئ في نقطة التقاطع الرياضي.
    الحل الوحيد الآمن هو التقسيم الصارم (Hard Partition).

    المنطق:
    1- localClusterMax = nearestDriveSeconds + δ (الدلتا)
    2- clusterStops:  كل محطة driveSeconds ≤ localClusterMax
       → تتنافس بـ DVRP score + Lookahead داخل الكلستر
    3- farStops:      كل محطة driveSeconds > localClusterMax
       → تأتي بعد الكلستر، مرتبة بالمسافة فقط
       → لا يُطبَّق عليها DVRP السلوكي لأنه غير ذي صلة
         ما دامت خارج النطاق المحلي للسائق

    Fallback:
    - إذا كانت clusterStops فارغة (لا ينبغي) → نعود للترتيب الجشع الكامل
    - إذا لم توجد farStops → نفس النظام القديم بالكامل
    ==============================================================
    */

    // ─ الدلتا: فارق المسافة المقبول فوق أقرب محطة للبقاء في الكلستر ─
    // القيمة: 180 ثانية = 3 دقائق تقريباً
    // السبب: في المدن السعودية، 3 دقائق هي الحد المنطقي للنطاق المحلي
    const int _clusterDeltaSeconds = 180;
    final int localClusterMax = nearestDriveSeconds + _clusterDeltaSeconds;

    // ─ تقسيم المحطات ──────────────────────────────────────────────────
    final List<OptimizedStopResult> clusterStops = [];
    final List<OptimizedStopResult> farStops     = [];

    for (final stop in optimized) {
      if (stop.driveSeconds <= localClusterMax) {
        // المحطة ضمن النطاق المحلي — مؤهلة لـ Stop 1
        clusterStops.add(stop);
      } else {
        // المحطة بعيدة — تأتي لاحقاً بعد إنهاء الكلستر
        farStops.add(stop);
      }
    }

    // ─── [CLUSTER DEBUG] نتيجة التقسيم ──────────────────────────────
    if (kDebugMode) {
      debugPrint('═══════════════════════════════════════════════');
      debugPrint('🗺️ [CLUSTER] تقسيم المحطات:');
      debugPrint('   ▸ nearestDriveSeconds : $nearestDriveSeconds ث');
      debugPrint('   ▸ localClusterMax     : $localClusterMax ث  (= nearest + $_clusterDeltaSeconds)');
      debugPrint('   ── محطات داخل الكلستر (مؤهلة لـ Stop 1) ───');
      if (clusterStops.isEmpty) {
        debugPrint('     ⚠️ لا توجد محطات داخل الكلستر — Fallback للترتيب الكامل');
      } else {
        for (final s in clusterStops) {
          debugPrint('     ✅ ${s.label} | drive=${s.driveSeconds}ث | score=${s.score.toStringAsFixed(1)}');
        }
      }
      debugPrint('   ── محطات خارج الكلستر (لا تنافس على Stop 1) ─');
      if (farStops.isEmpty) {
        debugPrint('     ℹ️  لا توجد محطات بعيدة');
      } else {
        for (final s in farStops) {
          debugPrint('     ⛔ ${s.label} | drive=${s.driveSeconds}ث | score=${s.score.toStringAsFixed(1)}');
        }
      }
      debugPrint('═══════════════════════════════════════════════');
    }
    // ────────────────────────────────────────────────────────────────

    /*
    ==============================================================
    [احتياطي] إذا كانت clusterStops فارغة نعود للترتيب الجشع الكامل

    هذا لا ينبغي أن يحدث (المحطة الأقرب دائماً في الكلستر)،
    لكن نحمي الرحلة من أي حالة غير متوقعة.
    ==============================================================
    */
    if (clusterStops.isEmpty) {
      if (kDebugMode) {
        debugPrint('⚠️ [CLUSTER] clusterStops فارغة — Fallback للترتيب الجشع الكامل');
      }
      optimized.sort((a, b) => a.score.compareTo(b.score));
      return optimized;
    }

    /*
    ==============================================================
    5) ترتيب الكلستر المحلي — Greedy أولاً

    داخل الكلستر، نُطبّق DVRP score السلوكي الكامل:
    noShow, cancel, risk, dwell, bias, readinessBonus.
    هذه العوامل منطقية هنا لأن الفارق الجغرافي ضمن الكلستر صغير.
    ==============================================================
    */
    clusterStops.sort((a, b) => a.score.compareTo(b.score));

    // ─── [CLUSTER DEBUG] الترتيب الجشع داخل الكلستر ─────────────────
    if (kDebugMode) {
      debugPrint('═══════════════════════════════════════════════');
      debugPrint('📊 [CLUSTER] ترتيب الكلستر الجشع:');
      for (int i = 0; i < clusterStops.length; i++) {
        final s = clusterStops[i];
        debugPrint(
          '   ${i + 1}) ${s.label} | drive=${s.driveSeconds}ث | score=${s.score.toStringAsFixed(1)}',
        );
      }
      debugPrint('═══════════════════════════════════════════════');
    }
    // ────────────────────────────────────────────────────────────────

    /*
    ==============================================================
    6) One-Step Lookahead داخل الكلستر فقط

    السبب: الـ Lookahead يمنع الارتداد بين محطات متقاربة.
    هذا منطقي فقط داخل الكلستر لأن السائق سيزور هذه المحطات
    بالتتالي قبل المغادرة نحو المنطقة البعيدة.

    المحطات البعيدة (farStops) لا تحتاج Lookahead الآن
    لأنها ستُعاد تقييمها عند وصول السائق لمنطقتها.

    الشرط: يُفعَّل فقط إذا 2 ≤ clusterStops.length ≤ 5
    الحماية: try/catch — الفشل يُبقي الترتيب الجشع للكلستر
    ==============================================================
    */
    if (clusterStops.length >= 2 && clusterStops.length <= 5) {
      try {
        // حساب lookaheadScore لكل محطة داخل الكلستر
        final Map<String, double> lookaheadScores = {};

        for (final stop in clusterStops) {
          // مواقع بقية محطات الكلستر (ليس farStops — لا صلة لها هنا)
          final List<GeoPoint> otherClusterLocations = clusterStops
              .where((s) => s.stopId != stop.stopId)
              .map((s) => s.location)
              .toList();

          // أقل وقت انتقال من هذه المحطة إلى أي محطة كلستر تالية
          final int lookaheadCost = await _computeLookaheadCost(
            currentStopLocation: stop.location,
            otherStopLocations: otherClusterLocations,
          );

          // الدرجة النهائية للـ Lookahead داخل الكلستر
          lookaheadScores[stop.stopId] =
              stop.score + lookaheadCost.toDouble();
        }

        // نحفظ الترتيب الجشع للمقارنة في debug
        final List<OptimizedStopResult> greedyCluster =
            List<OptimizedStopResult>.from(clusterStops);

        // إعادة ترتيب الكلستر بناءً على lookaheadScore
        clusterStops.sort(
          (a, b) => lookaheadScores[a.stopId]!
              .compareTo(lookaheadScores[b.stopId]!),
        );

        // ─── [CLUSTER DEBUG] مقارنة الجشع مع Lookahead داخل الكلستر ──
        if (kDebugMode) {
          debugPrint('═══════════════════════════════════════════════');
          debugPrint('🔍 [LOOKAHEAD/CLUSTER] مقارنة ترتيب الكلستر:');
          debugPrint('   ── الترتيب الجشع (قبل) ──────────────────────');
          for (int i = 0; i < greedyCluster.length; i++) {
            debugPrint(
              '     ${i + 1}) ${greedyCluster[i].label}'
              ' | score=${greedyCluster[i].score.toStringAsFixed(1)}',
            );
          }
          debugPrint('   ── الترتيب بعد Lookahead (بعد) ──────────────');
          for (int i = 0; i < clusterStops.length; i++) {
            debugPrint(
              '     ${i + 1}) ${clusterStops[i].label}'
              ' | lookahead=${lookaheadScores[clusterStops[i].stopId]!.toStringAsFixed(1)}',
            );
          }
          final bool changed = greedyCluster
              .asMap()
              .entries
              .any((e) => e.value.stopId != clusterStops[e.key].stopId);
          debugPrint(
            changed
                ? '   ✅ Lookahead غيّر ترتيب الكلستر — تم منع الارتداد'
                : '   ℹ️  Lookahead أكّد نفس الترتيب الجشع للكلستر',
          );
          debugPrint('═══════════════════════════════════════════════');
        }
        // ────────────────────────────────────────────────────────────
      } catch (e) {
        /*
        ============================================================
        [احتياطي] Fallback للكلستر

        إذا فشل Lookahead، يبقى الكلستر مرتباً بالترتيب الجشع.
        الرحلة لا تتوقف — السلامة أولاً.
        ============================================================
        */
        if (kDebugMode) {
          debugPrint(
            '⚠️ [LOOKAHEAD/CLUSTER] فشل الحساب — بقاء الترتيب الجشع. السبب: $e',
          );
        }
      }
    }

    /*
    ==============================================================
    7) ترتيب المحطات البعيدة بالمسافة فقط

    لماذا بالمسافة فقط؟
    - السائق لم يصل لمنطقة هذه المحطات بعد
    - DVRP السلوكي سيُعاد حسابه عند وصوله لهذه المنطقة
    - الآن نهتم فقط بترتيب الزيارة الجغرافي المنطقي
    ==============================================================
    */
    farStops.sort((a, b) => a.driveSeconds.compareTo(b.driveSeconds));

    // ─── [CLUSTER DEBUG] ترتيب المحطات البعيدة ───────────────────────
    if (kDebugMode && farStops.isNotEmpty) {
      debugPrint('═══════════════════════════════════════════════');
      debugPrint('🚩 [CLUSTER] المحطات البعيدة (بعد الكلستر):');
      for (int i = 0; i < farStops.length; i++) {
        debugPrint(
          '   ${i + 1}) ${farStops[i].label} | drive=${farStops[i].driveSeconds}ث',
        );
      }
      debugPrint('═══════════════════════════════════════════════');
    }
    // ────────────────────────────────────────────────────────────────

    /*
    ==============================================================
    8) دمج النتيجة النهائية

    الترتيب الكامل:
    [كلستر مرتب بـ Lookahead/DVRP] + [بعيدة مرتبة بالمسافة]

    هذا يضمن:
    - Stop 1 دائماً من المحطات القريبة المحلية
    - السلوك يُرتب فقط داخل النطاق الجغرافي المنطقي
    - المحطات البعيدة لا تتدخل في قرار Stop 1 أبداً
    ==============================================================
    */
    final List<OptimizedStopResult> finalOrder = [
      ...clusterStops,
      ...farStops,
    ];

    // ─── [DVRP DEBUG] الترتيب النهائي المعتمد ────────────────────────
    if (kDebugMode) {
      debugPrint('═══════════════════════════════════════════════');
      debugPrint('🏁 [DVRP-DEBUG] الترتيب النهائي المعتمد (Cluster-First):');
      for (int i = 0; i < finalOrder.length; i++) {
        final s = finalOrder[i];
        final tag = i < clusterStops.length ? '🟢 كلستر' : '🔴 بعيد ';
        debugPrint(
          '   ${i + 1}) $tag | ${s.label} | drive=${s.driveSeconds}ث | score=${s.score.toStringAsFixed(1)}',
        );
      }
      debugPrint('   ▸ Stop 1 المختار: ${finalOrder.first.label}');
      debugPrint('   ▸ السبب: ${clusterStops.isNotEmpty ? "أفضل محطة داخل الكلستر المحلي (drive ≤ $localClusterMax ث)" : "Fallback — لا كلستر"}');
      debugPrint('═══════════════════════════════════════════════');
    }
    // ────────────────────────────────────────────────────────────────

    return finalOrder;
  }

  /*
  ======================================================================
  الدالة: persistOptimizedSequence

  [FIX] الهدف:
  كتابة الترتيب الجديد الناتج عن DVRP إلى حقل 'sequence' لكل stop
  في Firestore باستخدام Batch Write الذري.

  لماذا هذا مهم؟
  أي مكان يقرأ orderBy('sequence') — بما فيه تطبيق الراكب —
  سيرى دائماً نفس الترتيب الذي يسير عليه السائق فعلياً،
  لا الترتيب الأصلي عند التسجيل.

  ضمانات السلامة:
  - Batch atomic: إما تُكتب جميع التحديثات أو لا شيء.
  - لا يُلمس أي حقل آخر غير 'sequence'.
  - لا يُطلق أي listener جديد من هذا الملف.

  Input:
  - tripId: رقم الرحلة
  - orderedStops: القائمة المرتبة من optimizeTripStops()

  Output:
  - Future<void>
  ======================================================================
  */
  Future<void> persistOptimizedSequence({
    required String tripId,
    required List<OptimizedStopResult> orderedStops,
  }) async {
    if (orderedStops.isEmpty) return;

    final batch = _db.batch();

    for (int i = 0; i < orderedStops.length; i++) {
      final ref = _db
          .collection(FirestorePaths.trips)
          .doc(tripId)
          .collection(FirestorePaths.tripStops)
          .doc(orderedStops[i].stopId);

      // [FIX] نكتب فقط حقل 'sequence' — لا شيء آخر.
      batch.update(ref, {'sequence': i + 1});
    }

    await batch.commit();

    if (kDebugMode) {
      debugPrint('✅ [DVRP-PERSIST] تم حفظ ترتيب ${orderedStops.length} محطة في Firestore:');
      for (int i = 0; i < orderedStops.length; i++) {
        debugPrint('   ${i + 1}) ${orderedStops[i].label} → sequence=${i + 1}');
      }
    }
  }

  // ====================================================================
  // الدوال المساعدة الخاصة بـ Lookahead
  // ====================================================================

  /*
  ======================================================================
  الدالة: _cacheKey

  الهدف:
  بناء مفتاح فريد لتخزين وقت القيادة بين نقطتين في الكاش.

  Input:
  - from: نقطة البداية
  - to: نقطة الوصول

  Output:
  - String: "lat1,lng1|lat2,lng2"
  ======================================================================
  */
  String _cacheKey(GeoPoint from, GeoPoint to) {
    return '${from.latitude},${from.longitude}'
        '|${to.latitude},${to.longitude}';
  }

  /*
  ======================================================================
  الدالة: _driveSecondsBetweenStops

  الهدف:
  جلب وقت القيادة بين نقطتين مع الكاش الداخلي.

  المنطق:
  1- إذا كان الزوج موجوداً في الكاش → نُرجعه مباشرة
  2- إذا لم يكن → نستدعي Google Directions API
     ثم نحفظ النتيجة في الكاش لتجنب التكرار

  Input:
  - from: نقطة البداية (GeoPoint)
  - to: نقطة الوصول (GeoPoint)

  Output:
  - int: وقت القيادة بالثواني
  ======================================================================
  */
  Future<int> _driveSecondsBetweenStops({
    required GeoPoint from,
    required GeoPoint to,
  }) async {
    // تحقق من الكاش أولاً قبل إرسال أي طلب
    final key = _cacheKey(from, to);

    if (_driveSecondsCache.containsKey(key)) {
      if (kDebugMode) {
        debugPrint('   💾 [CACHE HIT] $key → ${_driveSecondsCache[key]}ث');
      }
      return _driveSecondsCache[key]!;
    }

    // لم يُوجد في الكاش — نرسل طلب Google
    final int seconds = await _etaService.getGoogleDriveSeconds(
      origin: from,
      destination: to,
    );

    // نحفظ النتيجة في الكاش
    _driveSecondsCache[key] = seconds;

    return seconds;
  }

  /*
  ======================================================================
  الدالة: _computeLookaheadCost

  الهدف:
  حساب أقل وقت قيادة ممكن من محطة معينة إلى أي محطة أخرى متبقية.

  هذه القيمة تُضاف إلى score الأصلي لإنتاج lookaheadScore.

  مثال:
  المحطة الحالية = A
  المحطات المتبقية = [B, C]
  drive(A→B) = 480 ث
  drive(A→C) = 120 ث
  → lookaheadCost = 120 ث

  Input:
  - currentStopLocation: موقع المحطة الحالية
  - otherStopLocations: مواقع بقية المحطات

  Output:
  - int: أقل وقت انتقال (ثانية)
  - 0 إذا لم توجد محطات أخرى
  ======================================================================
  */
  Future<int> _computeLookaheadCost({
    required GeoPoint currentStopLocation,
    required List<GeoPoint> otherStopLocations,
  }) async {
    // إذا لم توجد محطات أخرى، التكلفة = صفر
    if (otherStopLocations.isEmpty) return 0;

    int minCost = 999999;

    for (final otherLoc in otherStopLocations) {
      // نستخدم الكاش — لن يُرسل طلب إذا كان موجوداً
      final int cost = await _driveSecondsBetweenStops(
        from: currentStopLocation,
        to: otherLoc,
      );

      if (cost < minCost) minCost = cost;
    }

    // في حالة بقاء minCost على قيمته الافتراضية نُرجع صفراً
    return minCost == 999999 ? 0 : minCost;
  }
}