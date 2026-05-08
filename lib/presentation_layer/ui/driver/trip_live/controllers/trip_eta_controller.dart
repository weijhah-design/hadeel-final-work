/*
======================================================================
اسم الملف: trip_eta_controller.dart

الطبقة: Presentation Layer / Driver / Trip Live / Controllers

الهدف:
إدارة حسابات ETA الذكي للرحلة الحية:
1- حساب ETA للمحطة الحالية فقط
2- حساب ETA التراكمي لجميع الركاب المتبقين
3- تثبيت ETA المعروض لمنع التذبذب
4- حفظ النتائج في Firestore عبر TripFirestoreRepository

الفلسفة:
- ETA الحقيقي = driveSeconds + dwellSeconds + biasSeconds
- ETA التراكمي يُبنى حسب ترتيب Weijhah وليس Google
- bias يُضاف فقط لصاحب ETA الحالي وليس للجميع

مهم:
هذا الكنترولر لا يرسم الخريطة ولا يدير الموقع.
يعتمد على EtaService للحسابات الفعلية.

[التعديلات في هذه النسخة]
- إضافة حمايات خفيفة للمدخلات الأساسية
- حماية من توقف الدالة عند فشل حفظ Firestore
- تحسين التعليقات العربية
- بدون أي تغيير في منطق الحساب
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:flutter_weijhah_app/data/models/eta_result_model.dart';
import 'package:flutter_weijhah_app/microservices/route_optimization_service/route_optimizer_service.dart';
import 'package:flutter_weijhah_app/microservices/eta_service/eta_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/trip_firestore_repository.dart';

class TripEtaController extends ChangeNotifier {
  /*
  ======================================================================
  الخدمات والـ repositories
  ======================================================================
  */
  final EtaService _etaService;
  final TripFirestoreRepository _tripRepository;

  /*
  ======================================================================
  متغيرات ETA
  ======================================================================
  */

  /// نص ETA الجاهز للعرض في الواجهة
  ///
  /// السائق يرى الوقت المتبقي للهدف الحالي فقط — وليس وقت وصول مطلق.
  ///
  /// لماذا نعرض للسائق وقتاً متبقياً وليس وقت وصول مطلق؟
  /// لأن السائق يحتاج يعرف "كم بقي" لا "متى يصل بالساعة".
  /// الوقت المتبقي مباشر وتشغيلي — 8 دقائق أوضح من 07:45.
  ///
  /// الحالات:
  ///   0 ثانية    → 'جاري تجهيز المسار' (لا هدف بعد)
  ///   وصول       → 'تم الوصول'
  ///   < 60 ث     → 'أقل من دقيقة'
  ///   1 دقيقة    → 'دقيقة واحدة'
  ///   2-10 دق    → 'حوالي X دقائق'
  ///   > 10 دق    → 'حوالي X دقيقة' (مقرّب لأقرب 5)
  String get currentEtaText {
    // لا يوجد هدف أو لم يُحسب ETA بعد
    if (currentStopEtaSeconds <= 0) return 'جاري تجهيز المسار';

    // الوصول — أقل من 30 ثانية متبقية
    if (currentStopEtaSeconds <= 30) return 'تم الوصول';

    final minutes = (currentStopEtaSeconds / 60).ceil();

    if (minutes < 1) return 'أقل من دقيقة';
    if (minutes == 1) return 'دقيقة واحدة';
    if (minutes <= 10) return 'حوالي $minutes دقائق';

    // تقريب لأقرب 5 دقائق لإخفاء وهم الدقة
    final rounded = ((minutes / 5).round() * 5).clamp(10, 999);
    return 'حوالي $rounded دقيقة';
  }

  /// نص حالة ETA الموسّع — للعرض في header أو status bar
  ///
  /// يجمع نوع الهدف + الوقت المتبقي في جملة واحدة واضحة.
  /// مثال: "الوصول إلى الراكب خلال حوالي 8 دقائق"
  String get currentEtaStatusText {
    if (currentStopEtaSeconds <= 0) return 'جاري تجهيز المسار...';

    if (currentStopEtaSeconds <= 30) {
      return _isDropoffPhase
          ? 'وصلت إلى نقطة الإنزال'
          : 'وصلت إلى الراكب';
    }

    final timeText = currentEtaText;
    return _isDropoffPhase
        ? 'الوصول إلى نقطة الإنزال خلال $timeText'
        : 'الوصول إلى الراكب خلال $timeText';
  }

  /// المرحلة الحالية — تُحدَّث من الكنترولر الرئيسي
  bool _isDropoffPhase = false;

  /// تحديث المرحلة — تُستدعى من الكنترولر الرئيسي عند تغيير المرحلة
  void setPhase(String phase) {
    _isDropoffPhase = phase == 'dropoff';
  }

  /// الوقت الفعلي المتبقي للمحطة الحالية بالثواني
  int currentStopEtaSeconds = 0;

  /// آخر نتيجة ETA محسوبة للمحطة الحالية
  EtaResultModel? lastEtaResult;

  /// هل يوجد تحديث ETA خفيف جارٍ الآن؟
  bool isEtaRefreshing = false;

  /// ETA الخام قبل التثبيت
  /// key = passengerId / value = ثواني
  Map<String, int> rawPassengerEtaSeconds = {};

  /// ETA المستقر بعد التثبيت — المعروض والمحفوظ
  /// key = passengerId / value = ثواني
  Map<String, int> displayedPassengerEtaSeconds = {};

  /// ETA التراكمي النهائي المستقر
  /// key = passengerId / value = ثواني
  Map<String, int> livePassengerEtaSeconds = {};

  /*
  ======================================================================
  ثوابت التثبيت
  ======================================================================
  */

  /// أقل فرق بالثواني يستحق تحديث ETA المعروض
  static const int _etaUpdateThresholdSec = 30;

  /// إذا زاد ETA الجديد زيادة بسيطة فقط نتجاهلها
  static const int _etaSmallIncreaseIgnoreSec = 20;

  /*
  ======================================================================
  المُنشئ Constructor
  ======================================================================
  */
  TripEtaController({
    required TripFirestoreRepository tripRepository,
    EtaService? etaService,
  })  : _tripRepository = tripRepository,
        _etaService = etaService ?? EtaService();

  /*
  ======================================================================
  الدالة: calculateCurrentStopSmartEta

  الهدف:
  حساب ETA الذكي للمحطة الحالية فقط.

  مهم:
  هذه الدالة لا تحسب ETA التراكمي لبقية الركاب.

  [إضافة]
  أضفنا حماية بسيطة:
  - لا نكمل إذا كان tripId فارغاً
  - لا نكمل إذا كان currentStopId فارغاً
  ======================================================================
  */
  Future<void> calculateCurrentStopSmartEta({
    required String tripId,
    required String currentStopId,
    required Map<String, dynamic>? currentStopData,
    required Function(LatLng) onOriginResolved,
    bool isInitialLoad = false,
  }) async {
    if (tripId.trim().isEmpty) return;
    if (currentStopId.isEmpty) return;

    isEtaRefreshing = !isInitialLoad;
    notifyListeners();

    try {
      final origin = await _resolveDriverOrigin(tripId: tripId);

      // نمرر origin للكنترولر الرئيسي/الخريطة حتى يزامن موقع البداية
      onOriginResolved(LatLng(origin.latitude, origin.longitude));

      final result = await _etaService.calculateSmartEtaForTripStop(
        tripId: tripId,
        stopId: currentStopId,
        origin: origin,
      );

      lastEtaResult = result;

      // ── ETA التشغيلي للهدف الحالي ─────────────────────────────────
      // drive + dwell + bias = الوقت الفعلي المتبقي للوصول للهدف
      // هذا هو ETA السائق — للهدف الحالي فقط وليس للرحلة كلها
      // السائق لا يرى ETA تراكمي للركاب الآخرين هنا
      currentStopEtaSeconds =
          result.driveSeconds + result.dwellSeconds + result.biasSeconds;

      debugPrint(
        '✅ [ETA] المحطة: $currentStopId | الراكب: ${currentStopData?["passengerId"] ?? "?"}',
      );
      debugPrint('   ├ ETA المتبقي: $currentStopEtaSeconds ث → $currentEtaText');
      debugPrint('   ├ وقت القيادة (Google): ${result.driveSeconds}ث');
      debugPrint('   ├ وقت التوقف (dwell): ${result.dwellSeconds}ث');
      debugPrint('   └ التصحيح التاريخي (bias): ${result.biasSeconds}ث');
    } catch (e) {
      debugPrint('⚠️ فشل حساب ETA: $e');
    } finally {
      isEtaRefreshing = false;
      notifyListeners();
    }
  }

  /*
  ======================================================================
  الدالة: calculateAllRemainingPassengersEtaAndPersist

  الهدف:
  بناء ETA التراكمي لجميع الركاب المتبقين حسب ترتيب Weijhah.

  المعادلة التراكمية:
  ETA(B) = [drive(A)+dwell(A)] + [drive(B)+dwell(B)] + bias(B)

  مهم:
  - لا نراكم bias لكل الركاب السابقين
  - bias يُضاف فقط لصاحب ETA الحالي

  [إضافة]
  أضفنا حماية بسيطة:
  - إذا كان tripId فارغاً لا نكمل
  - إذا فشل حفظ Firestore لا نكسر التدفق
  ======================================================================
  */
  Future<void> calculateAllRemainingPassengersEtaAndPersist({
    required String tripId,
    required List<OptimizedStopResult> visibleStops,
  }) async {
    if (tripId.trim().isEmpty) return;

    if (visibleStops.isEmpty) {
      rawPassengerEtaSeconds = {};
      displayedPassengerEtaSeconds = {};
      livePassengerEtaSeconds = {};

      try {
        await _tripRepository.savePassengerEtas(
          tripId: tripId,
          etaMap: {},
        );
      } catch (e) {
        debugPrint('⚠️ فشل حفظ ETA الفارغ: $e');
      }

      notifyListeners();
      return;
    }

    final GeoPoint currentOrigin = await _resolveDriverOrigin(tripId: tripId);
    GeoPoint rollingOrigin = currentOrigin;

    final Map<String, int> cumulativeEtaMap = {};
    int cumulativeSeconds = 0;

    for (final stop in visibleStops) {
      try {
        final result = await _etaService.calculateSmartEtaForTripStop(
          tripId: tripId,
          stopId: stop.stopId,
          origin: rollingOrigin,
        );

        // الوقت المتراكم الذي ينتقل للمحطة التالية:
        // drive + dwell فقط
        // bias لا ينتقل، لأنه خاص بصاحب المحطة الحالية فقط
        final int propagatedSeconds =
            result.driveSeconds + result.dwellSeconds;

        cumulativeSeconds += propagatedSeconds;

        // ETA هذا الراكب = كل ما قبله + bias الخاص به فقط
        final int etaForThisPassenger =
            cumulativeSeconds + result.biasSeconds;

        cumulativeEtaMap[stop.passengerId] = etaForThisPassenger;

        // تتحول نقطة الانطلاق إلى موقع هذه المحطة
        rollingOrigin = GeoPoint(
          stop.location.latitude,
          stop.location.longitude,
        );
      } catch (e) {
        debugPrint(
          '⚠️ فشل حساب ETA التراكمي للراكب ${stop.passengerId}: $e',
        );
      }
    }

    // ETA الخام قبل التثبيت
    rawPassengerEtaSeconds = cumulativeEtaMap;

    // تثبيت ETA لتقليل التذبذب
    final stabilizedEtaMap = _stabilizePassengerEtaMap(cumulativeEtaMap);
    displayedPassengerEtaSeconds = stabilizedEtaMap;
    livePassengerEtaSeconds = stabilizedEtaMap;

    // بناء map مناسب للحفظ في Firestore
    final Map<String, dynamic> firestoreEtaMap = {};
    for (int i = 0; i < visibleStops.length; i++) {
      final stop = visibleStops[i];
      final etaSeconds = stabilizedEtaMap[stop.passengerId];
      if (etaSeconds == null) continue;

      firestoreEtaMap[stop.passengerId] = {
        'etaSeconds': etaSeconds,
        'stopId': stop.stopId,
        'stopType': stop.stopType,
        'label': stop.label,
        'sequence': i + 1,
      };
    }

    try {
      await _tripRepository.savePassengerEtas(
        tripId: tripId,
        etaMap: firestoreEtaMap,
      );
    } catch (e) {
      debugPrint('⚠️ فشل حفظ ETA في Firestore: $e');
    }

    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: resetDisplayedEtaCache

  الهدف:
  إفراغ ETA المعروض السابق عند تغيّر المسار أو إعادة التخطيط.

  لماذا؟
  لأننا إذا غيرنا ترتيب الرحلة أو الهدف الحالي،
  لا يصح أن نستمر بعرض ETA قديم مبني على مسار سابق.
  ======================================================================
  */
  void resetDisplayedEtaCache() {
    displayedPassengerEtaSeconds = {};
  }

  /*
  ======================================================================
  الدالة: _resolveDriverOrigin (private)

  الهدف:
  جلب موقع السائق الحقيقي الذي تعتمد عليه حسابات ETA.

  الأولوية:
  1- currentDriverLocation من مستند الرحلة
  2- موقع الجهاز الحالي كبديل
  ======================================================================
  */
  Future<GeoPoint> _resolveDriverOrigin({required String tripId}) async {
    final dbLocation = await _etaService.getTripCurrentDriverLocation(
      tripId: tripId,
    );

    if (dbLocation != null) return dbLocation;

    final position = await _etaService.getDriverCurrentPosition();
    return GeoPoint(position.latitude, position.longitude);
  }

  /*
  ======================================================================
  الدالة: _stabilizePassengerEtaMap (private)

  الهدف:
  تحويل ETA الخام إلى ETA أكثر استقرارًا قبل العرض أو الحفظ.

  القواعد بالترتيب:
  1- لا يوجد ETA سابق → نأخذ الجديد مباشرة
  2- الفرق أقل من 30ث → نبقي القديم
  3- ETA الجديد أقل → نسمح بالنزول الطبيعي
  4- زيادة بسيطة أقل من 20ث → نتجاهلها
  5- زيادة حقيقية كبيرة → نقبلها

  لماذا نحتاج هذا؟
  لأن ETA الخام قد يتذبذب بسبب:
  - تغيّر GPS البسيط
  - اختلافات Google Directions
  - jitter الشبكة أو الحركة

  فهذه الدالة تمنع القفزات المزعجة في الواجهة.
  ======================================================================
  */
  Map<String, int> _stabilizePassengerEtaMap(
    Map<String, int> newRawEtaMap,
  ) {
    final Map<String, int> stabilized = {};

    for (final entry in newRawEtaMap.entries) {
      final passengerId = entry.key;
      final int newEta = entry.value;
      final int? oldDisplayed = displayedPassengerEtaSeconds[passengerId];

      // لا يوجد ETA سابق → نأخذ الجديد مباشرة
      if (oldDisplayed == null) {
        stabilized[passengerId] = newEta;
        continue;
      }

      final int diff = newEta - oldDisplayed;

      // الفرق صغير جداً → نبقي القديم
      if (diff.abs() < _etaUpdateThresholdSec) {
        stabilized[passengerId] = oldDisplayed;
        continue;
      }

      // ETA نزل → نسمح بالتحديث
      if (newEta < oldDisplayed) {
        stabilized[passengerId] = newEta;
        continue;
      }

      // زيادة بسيطة → نتجاهلها
      if (diff > 0 && diff < _etaSmallIncreaseIgnoreSec) {
        stabilized[passengerId] = oldDisplayed;
        continue;
      }

      // زيادة حقيقية → نقبلها
      stabilized[passengerId] = newEta;
    }

    return stabilized;
  }

  /*
  ======================================================================
  الدالة: debugAllPassengersEta

  الهدف:
  طباعة debug تفصيلي لكل ETA للركاب في debug mode فقط.

  مهم:
  هذه الدالة لا تُستخدم في التشغيل الطبيعي،
  بل فقط لفهم الحسابات ومراجعتها أثناء التطوير.
  ======================================================================
  */
  Future<void> debugAllPassengersEta({
    required String tripId,
    required List<OptimizedStopResult> optimizedStops,
    required Map<String, String> passengerNames,
  }) async {
    debugPrint('');
    debugPrint('══════════════════════════════════════════');
    debugPrint('📊 [DEBUG] ETA لجميع ركاب مرحلة الالتقاط');
    debugPrint('══════════════════════════════════════════');

    final origin = await _resolveDriverOrigin(tripId: tripId);

    for (int i = 0; i < optimizedStops.length; i++) {
      final stop = optimizedStops[i];

      // هذه الدالة مركزة على pickup فقط
      if (stop.stopType != 'pickup') continue;

      try {
        final result = await _etaService.calculateSmartEtaForTripStop(
          tripId: tripId,
          stopId: stop.stopId,
          origin: origin,
        );

        final name = passengerNames[stop.passengerId] ?? stop.passengerId;

        debugPrint('');
        debugPrint('  ${i + 1}. $name (${stop.passengerId})');
        debugPrint('     ├ وقت القيادة: ${result.driveSeconds}ث');
        debugPrint('     ├ dwell: ${result.dwellSeconds}ث');
        debugPrint('     ├ bias:  ${result.biasSeconds}ث');
        debugPrint(
          '     └ ETA: ${result.driveSeconds + result.dwellSeconds + result.biasSeconds}ث إجمالي',
        );
      } catch (e) {
        debugPrint('  ${i + 1}. ${stop.passengerId} → خطأ: $e');
      }
    }

    debugPrint('');
    debugPrint('══════════════════════════════════════════');
  }
}