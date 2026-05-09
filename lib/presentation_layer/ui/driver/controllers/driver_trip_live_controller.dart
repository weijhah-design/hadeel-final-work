/*
======================================================================
اسم الملف: driver_trip_live_controller.dart

الطبقة: Presentation Layer / Driver / Controllers

الهدف:
كنترولر تنسيقي (Orchestrator) يربط جميع الكنترولرات والخدمات
الفرعية معاً لإدارة صفحة الرحلة الحية للسائق.

هذا الكنترولر لا يحتوي على منطق تشغيلي مباشر،
بل يُنسّق بين:
- TripEtaController       → حسابات ETA الذكي
- TripLocationController  → التتبع الحي لموقع السائق
- TripMapBuilder          → بناء عناصر الخريطة
- TripPassengerActionsController → الإجراءات التشغيلية للركاب
- TripFirestoreRepository → عمليات Firestore للرحلة
- BookingRepository       → عمليات Firestore للحجوزات
- PassengerStatsRepository → إحصائيات الركاب التاريخية
- RouteOptimizerService   → تحسين ترتيب المحطات DVRP
- ReplanningService       → إعادة التخطيط الديناميكي
- EtaService              → خدمة حساب ETA الخام

الفلسفة الأساسية في Weijhah:
- Google Maps يُستخدم للرسم والـ polyline وزمن القيادة الخام فقط
- قرار الترتيب وETA الحقيقي وإعادة التخطيط يأتي من منطق Weijhah
- ETA الحقيقي = driveSeconds + dwellSeconds + biasSeconds
- ETA التراكمي يُبنى حسب ترتيب Weijhah وليس Google optimizeWaypoints

[إضافة في هذه النسخة]
تم ربط Validation Layer هنا بشكل محدود ومدروس فقط عند:
- إنهاء الرحلة

ولم يتم تغيير المنطق التشغيلي العام.

[إضافة موضعية في هذه النسخة]
تمت إضافة نقطتين فقط لمعالجة إعادة التخطيط بشكل حي ودقيق:
1- الاستماع الحي لإشارات إعادة التخطيط الخارجية القادمة من Firestore
   مثل إلغاء الراكب من تطبيق الراكب نفسه.
2- إعادة تشغيل optimizeRouteStops() بعد الإجراءات التشغيلية
   المؤثرة على المسار قبل إعادة رسم الخريطة وحساب ETA.

[التعديل المهم في هذه النسخة]
تم إصلاح منطق إنهاء الرحلة فقط:
- سابقًا: كان التحقق يجمع جميع حالات dropoff
- الآن: التحقق يجمع فقط حالات dropoff للركاب الذين كانت
        حالة pickup الخاصة بهم = BOARDED

لماذا؟
لأن ركاب NO_SHOW أو CANCELLED قد تبقى لهم dropoff stop
منظفة بحالة cancelled، وهؤلاء لا يجب أن يمنعوا إنهاء الرحلة.
شرط إنهاء الرحلة يجب أن يُطبَّق فقط على الركاب الذين صعدوا
ودخلوا مرحلة الإنزال فعليًا.

هذا التعديل لا يغيّر بقية لوجك الرحلة،
ولا يؤثر على صفحات السائق أو الراكب،
بل فقط يمنع رفضًا خاطئًا عند إنهاء الرحلة.

[تعديل متعلق بهيكلة الإشعارات]
في النسخة الحالية تم إزالة الاعتماد المباشر على:
- TripLiveNotifications
- TripReminderService

من هذا الكنترولر.

لماذا؟
لأننا اتفقنا أن:
- الإشعارات الرسمية أصبحت من Cloud Functions
- عرض إشعارات الرحلة الحية سيتم عزله في Widget/طبقة مستقلة
  بدل ربطه مباشرة داخل الكنترولر

مهم:
هذا التعديل لا يغيّر سير الرحلة نفسه،
بل فقط يفصل الكنترولر عن ملفات الإشعارات القديمة.

[إضافة آمنة في هذه النسخة]
تمت إضافة منطق عرض فقط لإخفاء شريط/بطاقة ETA على الخريطة
في حالتين انتقاليتين مهمتين بدون المساس بحسابات ETA نفسها:
1- عند انتهاء جميع محطات pickup وظهور زر "تم التقاط جميع الركاب"
   وقبل الانتقال الفعلي إلى dropoff phase.
2- عند انتهاء جميع محطات dropoff للركاب الذين صعدوا فعلياً
   وظهور مرحلة "إنهاء الرحلة".

مهم جداً:
- لم نوقف حساب ETA داخلياً
- لم نغيّر route optimization
- لم نعدّل lifecycle الرحلة
- فقط أخفينا قيمة ETA المرسلة للعرض على الخريطة في هاتين الحالتين
  حتى لا يظهر ETA مضلل في مرحلة انتقالية أو نهائية.
======================================================================
*/

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:flutter_weijhah_app/microservices/route_optimization_service/map_service.dart';
import 'package:flutter_weijhah_app/microservices/route_optimization_service/replanning_service.dart';
import 'package:flutter_weijhah_app/microservices/route_optimization_service/route_optimizer_service.dart';
import 'package:flutter_weijhah_app/microservices/eta_service/eta_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/controllers/trip_eta_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/controllers/trip_location_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/controllers/trip_passenger_actions_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/helpers/trip_map_builder.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/booking_repository.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/passenger_stats_repository.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/trip_firestore_repository.dart';

// ══════════════════════════════════════════════════════════════════════
// [إضافة] استيراد Validation Layer
//
// نستخدمه هنا فقط في مستوى الكنترولر الرئيسي للتحقق من
// شروط إنهاء الرحلة قبل كتابة COMPLETED في Firestore.
//
// لم نستخدمه لتكرار التحقق من pickup → dropoff لأن هذا التحقق
// أصبح موجوداً بالفعل في TripPassengerActionsController قبل استدعاء
// onPickupCompleted.
// ══════════════════════════════════════════════════════════════════════
import 'package:flutter_weijhah_app/domain/validation/trip_state_validator.dart';

class DriverTripLiveController extends ChangeNotifier {
  /*
  ======================================================================
  الكنترولرات والخدمات الفرعية
  ======================================================================
  */

  /// كنترولر حسابات ETA الذكي والتراكمي لجميع الركاب
  late final TripEtaController _etaController;

  /// كنترولر التتبع الحي لموقع السائق عبر GPS
  late final TripLocationController _locationController;

  /// كنترولر الإجراءات التشغيلية للركاب (صعود، إنزال، إلغاء، غياب)
  late final TripPassengerActionsController _passengerActionsController;

  /// مُنشئ عناصر الخريطة (markers + polylines)
  late final TripMapBuilder _mapBuilder;

  /// مستودع عمليات Firestore الخاصة بالرحلة والمحطات والأحداث
  late final TripFirestoreRepository _tripRepository;

  /// مستودع عمليات Firestore الخاصة بالحجوزات
  late final BookingRepository _bookingRepository;

  /// مستودع إحصائيات الركاب التاريخية (riskScore, dwellSec, ...)
  late final PassengerStatsRepository _passengerStatsRepository;

  /// خدمة حساب ETA الخام عبر Google Directions
  late final EtaService _etaService;

  /// خدمة تحسين ترتيب المحطات باستخدام DVRP
  late final RouteOptimizerService _routeOptimizerService;

  /// خدمة إعادة التخطيط الديناميكي عند حدوث أحداث تشغيلية
  late final ReplanningService _replanningService;

  // ────────────────────────────────────────────────────────────────────
  // [إضافة] validator مركزي
  //
  // هنا نستخدمه فقط للتحقق من صحة إنهاء الرحلة.
  // ────────────────────────────────────────────────────────────────────
  final TripStateValidator _validator = const TripStateValidator();

  /*
  ======================================================================
  بيانات الرحلة الأساسية
  ======================================================================
  */

  // [Production Cleanup]
  // Removed AppConstants.devTripId fallback. tripId is always set by the page
  // widget (driver_trip_live_page.dart) before initialize() is called.
  String tripId = '';

  // ════════════════════════════════════════════════════════════════════
  // معرف السائق الحالي
  //
  // يبقى محفوظًا هنا لأن الكنترولر التنسيقي قد يحتاجه لاحقًا
  // عند الربط مع الصفحة أو أي طبقة عرض حي مرتبطة بالسائق.
  // ════════════════════════════════════════════════════════════════════
  String driverId = '';

  /// مرحلة الرحلة الحالية: pickup = التقاط / dropoff = إنزال
  String phase = 'pickup';

  /// رقم نسخة الخطة — يزيد بعد كل إعادة تخطيط
  int planVersion = 1;

  /// هل بدأت الرحلة رسمياً؟
  bool isTripStarted = false;

  /// حالة التحميل العامة للصفحة
  bool isLoading = false;

  /// رسالة الحالة الحالية المعروضة للسائق
  String statusMessage = 'جاهز';

  /*
  ======================================================================
  بيانات المحطة الحالية
  ======================================================================
  */

  /// معرف المحطة الحالية المستهدفة
  String currentStopId = '';

  /// عنوان أو اسم المحطة الحالية
  String currentStopLabel = 'لم يتم تحميل المحطة بعد';

  /// موقع المحطة الحالية على الخريطة
  LatLng? currentStopLatLng;

  /// بيانات المحطة الحالية كاملة
  Map<String, dynamic>? currentStopData;

  /// آخر polyline حي تم توليده للمحطة الحالية
  List<LatLng> currentTargetLivePolyline = [];

  /*
  ======================================================================
  قوائم المحطات المرتبة
  ======================================================================
  */

  /// القائمة الأساسية المرتبة للمرحلة الحالية بعد DVRP
  List<OptimizedStopResult> optimizedStops = [];

  /// القائمة الحالية بعد إعادة التخطيط في مرحلة الالتقاط
  List<OptimizedStopResult> currentReplannedStops = [];

  /// قائمة مسار الإنزال الحالية
  List<OptimizedStopResult> currentDropoffStops = [];

  /// هل هناك عملية تحسين مسار جارية الآن؟
  bool isOptimizingRoute = false;

  /// رسالة حالة عملية تحسين المسار
  String routeOptimizationStatus = 'لم يتم ترتيب التوقفات بعد';

  /*
  ======================================================================
  الحالات التشغيلية للمحطات والركاب
  ======================================================================
  */

  /// الحالة التشغيلية الكاملة لكل محطة وراكب في الرحلة
  List<ReplanningStopState> tripStopStates = [];

  /// أسماء الركاب — تُحمّل مرة واحدة عند التهيئة
  Map<String, String> passengerNames = {};

  /// أرقام جوال الركاب — تُحمّل مرة واحدة عند التهيئة
  Map<String, String> passengerPhones = {};

  /*
  ======================================================================
  متغيرات التحكم في تكرار العمليات الثقيلة
  ======================================================================
  */

  /// آخر وقت تم فيه إعادة رسم المسار على الخريطة
  DateTime? _lastRouteUpdateTime;

  /// آخر وقت تم فيه حساب ETA الذكي
  DateTime? _lastEtaUpdateTime;

  /// آخر موقع تم عنده إعادة رسم المسار بالكامل
  LatLng? _lastRouteRebuildOrigin;

  /// يمنع تكدس المعالجة الثقيلة عند تقارب تحديثات GPS
  bool _isHandlingLiveTick = false;

  /// الحد الأدنى من الوقت بين كل تحديث للخريطة
  static const Duration _routeUpdateInterval = Duration(seconds: 30);

  /// الحد الأدنى من الوقت بين كل حساب ETA ذكي
  static const Duration _etaUpdateInterval = Duration(seconds: 90);

  /// أقل مسافة بالمتر تستوجب إعادة رسم المسار بالكامل
  static const double _routeRebuildDistanceMeters = 25;

  // ────────────────────────────────────────────────────────────────────
  // [إضافة] اشتراك حي بمستند الرحلة
  //
  // الهدف:
  // التقاط إشارات إعادة التخطيط القادمة من خارج شاشة السائق،
  // مثل إلغاء الراكب من جهة الراكب نفسه.
  // ────────────────────────────────────────────────────────────────────
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _tripDocSubscription;

  /// يمنع تكرار معالجة نفس إشارة إعادة التخطيط الخارجية
  bool _isHandlingExternalReplanning = false;

  /// آخر بصمة تمت معالجتها حتى لا نكرر نفس replanning مرتين
  String _lastHandledExternalReplanningToken = '';

  /*
  ======================================================================
  Getters — للوصول لبيانات الكنترولرات الفرعية من الصفحة
  ======================================================================
  */

  /// الموقع الخام الحقيقي القادم من GPS
  LatLng? get currentDriverLatLng => _locationController.currentDriverLatLng;

  /// الموقع الخام من GPS قبل أي معالجة
  LatLng? get currentDriverRawLatLng =>
      _locationController.currentDriverRawLatLng;

  /// الموقع المرئي المعروض على الخريطة بعد الـ interpolation
  LatLng? get currentDriverVisualLatLng =>
      _locationController.currentDriverVisualLatLng;

  /// هل التتبع الحي مفعّل الآن؟
  bool get isLiveTrackingActive => _locationController.isLiveTrackingActive;

  /// نص ETA الجاهز للعرض (مثال: "حوالي 8 دقائق")
  ///
  /// [تعديل آمن]
  /// بدل إرجاع ETA الخام دائماً، نمرره عبر طبقة عرض
  /// تخفيه في الحالات الانتقالية/النهائية حتى لا يظهر
  /// شريط ETA على الخريطة في توقيت غير صحيح.
  String get currentEtaText =>
      shouldShowEtaOnMap ? _etaController.currentEtaText : '';

  /// نص حالة ETA الموسّع للعرض في header أو status bar
  /// (مثال: "الوصول إلى الراكب خلال حوالي 8 دقائق")
  ///
  /// [تعديل آمن]
  /// نفس الفكرة هنا: نخفي النص الظاهر فقط،
  /// بدون تغيير الحساب الداخلي للـ ETA نفسه.
  String get currentEtaStatusText =>
      shouldShowEtaOnMap ? _etaController.currentEtaStatusText : '';

  /// هل يجري تحديث ETA خفيف في الخلفية الآن؟
  bool get isEtaRefreshing => _etaController.isEtaRefreshing;

  /// خدمة الخريطة للوصول لـ markers و polylines من الصفحة
  MapService get mapService => _mapBuilder.mapService;

  /// رسالة حالة آخر عملية إعادة تخطيط أو إجراء تشغيلي
  String get replanningStatus => _passengerActionsController.replanningStatus;

  /// الكنترولر الفرعي للإجراءات التشغيلية — تستخدمه الصفحة مباشرة
  TripPassengerActionsController get passengerActionsController =>
      _passengerActionsController;

  // ────────────────────────────────────────────────────────────────────
  // [إضافة آمنة] Getter مركزي لتحديد هل يجب إظهار ETA على الخريطة أم لا
  //
  // الفكرة:
  // لا نغيّر الحسابات ولا المنطق التشغيلي،
  // فقط نقرر هل الـ ETA المعروض على الخريطة يجب أن يظهر الآن أم يختفي.
  //
  // يتم الإخفاء في حالتين:
  // 1) بعد اكتمال جميع pickup وقبل الانتقال الفعلي إلى dropoff
  //    (مرحلة ظهور زر "تم التقاط جميع الركاب")
  // 2) بعد اكتمال جميع dropoff للركاب الذين صعدوا فعلياً
  //    (مرحلة ظهور "إنهاء الرحلة")
  // ────────────────────────────────────────────────────────────────────
  bool get shouldShowEtaOnMap {
    // لا يوجد هدف حالي من الأساس → لا داعي لعرض ETA
    if (currentStopId.isEmpty) return false;

    // حالة الانتقال من pickup إلى dropoff:
    // جميع ركاب الالتقاط تم التعامل معهم، لكننا ما زلنا
    // في phase = pickup قبل ضغط زر "تم التقاط جميع الركاب".
    if (_shouldHideEtaDuringPickupToDropoffTransition()) {
      return false;
    }

    // حالة نهاية dropoff:
    // كل الركاب الذين صعدوا فعلياً تم إنزالهم،
    // وبالتالي يفترض أن يظهر زر/مرحلة إنهاء الرحلة فقط بدون ETA.
    if (_shouldHideEtaAtTripFinishStage()) {
      return false;
    }

    return true;
  }

  /*
  ======================================================================
  المُنشئ Constructor
  ======================================================================
  */
  DriverTripLiveController() {
    // تهيئة المستودعات أولاً لأن الكنترولرات تعتمد عليها
    _tripRepository = TripFirestoreRepository();
    _bookingRepository = BookingRepository();
    _passengerStatsRepository = PassengerStatsRepository();

    // تهيئة الخدمات
    _etaService = EtaService();
    _routeOptimizerService = RouteOptimizerService();
    _replanningService = ReplanningService(
      routeOptimizerService: _routeOptimizerService,
    );

    // تهيئة كنترولر ETA
    _etaController = TripEtaController(
      tripRepository: _tripRepository,
    );

    // تهيئة مُنشئ الخريطة
    _mapBuilder = TripMapBuilder(
      tripRepository: _tripRepository,
    );

    // تهيئة كنترولر الإجراءات التشغيلية
    _passengerActionsController = TripPassengerActionsController(
      tripRepository: _tripRepository,
      bookingRepository: _bookingRepository,
      passengerStatsRepository: _passengerStatsRepository,
      replanningService: _replanningService,
      onActionCompleted: _onPassengerActionCompleted,
      onPickupCompleted: _onPickupCompleted,
    );

    // تهيئة كنترولر الموقع — يجب أن يكون آخراً لأنه يعتمد على callback
    _locationController = TripLocationController(
      tripRepository: _tripRepository,
      onLocationUpdated: _onDriverLocationUpdated,
    );
  }

  /*
  ======================================================================
  الدالة: initialize

  الهدف:
  تهيئة الرحلة الحية عند فتح الصفحة، وتشغيل جميع العمليات
  الأولية بالتسلسل الصحيح:
  1- تحميل أيقونات الخريطة
  2- تحميل phase الرحلة + حالات المحطات + موقع السائق
  3- تحميل أسماء الركاب + تحسين ترتيب المسار DVRP
  4- بناء المسار على الخريطة (هنا فقط يُعيَّن currentStopId عبر DVRP)
  5- حساب ETA + حفظ snapshot + تشغيل التتبع الحي
  6- تشغيل الاستماع الحي لإشارات إعادة التخطيط الخارجية

  [FIX] currentStopId لا يُعيَّن هنا مطلقاً.
  يأتي حصراً من syncCurrentTargetFromVisibleStops() داخل
  loadCurrentRouteOnMap() بعد اكتمال DVRP.
  ======================================================================
  */
  Future<void> initialize() async {
    setLoading(true);
    statusMessage = 'جاري تحميل بيانات الرحلة...';

    try {
      await _mapBuilder.ensureMarkerIconsLoaded();

      final stopDataFuture = _etaService.getFirstActiveTripStop(
        tripId: tripId,
      );

      await Future.wait([
        stopDataFuture.then((stopData) {
          // [FIX] نستخدم getFirstActiveTripStop() لجلب phase الرحلة فقط.
          // لا نُعيِّن currentStopId / currentStopLabel / currentStopLatLng /
          // currentStopData هنا لأن هذه البيانات مبنية على orderBy('sequence')
          // (ترتيب التسجيل) وليس ترتيب DVRP.
          // سيتم تعيينها لاحقاً حصراً عبر syncCurrentTargetFromVisibleStops()
          // داخل loadCurrentRouteOnMap() بعد اكتمال optimizeRouteStops().
          phase = stopData['stopType'] ?? 'pickup';
          _etaController.setPhase(phase);
        }),
        loadTripStopStates(),
        refreshDriverLocation(),
      ]);

      await Future.wait([
        _loadPassengerNames(),
        optimizeRouteStops(),
      ]);

      // ─────────────────────────────────────────────────────────────
      // 1) أول تحميل route فقط لمزامنة current target الحقيقي
      //    من visibleStops بعد التحسين/DVRP.
      // ─────────────────────────────────────────────────────────────
      await loadCurrentRouteOnMap();

      // ─────────────────────────────────────────────────────────────
      // 2) بعد معرفة current target الحقيقي نحسب ETA له.
      //    هذه الخطوة قد تحدّث visual origin أيضًا.
      // ─────────────────────────────────────────────────────────────
      await calculateCurrentStopSmartEta(isInitialLoad: true);

      // ─────────────────────────────────────────────────────────────
      // 3) نحفظ ETAs التراكمية لكل الركاب بعد تثبيت ETA الحالي.
      // ─────────────────────────────────────────────────────────────
      await calculateAllRemainingPassengersEtaAndPersist();

      // ─────────────────────────────────────────────────────────────
      // 4) نعيد بناء route مرة ثانية بعد ETA الجديد وموقع البداية
      //    المحدث، حتى تصبح userLiveView/polyline متوافقة مع ETA.
      // ─────────────────────────────────────────────────────────────
      await loadCurrentRouteOnMap();

      await Future.wait([
        _tripRepository.saveCurrentTargetSnapshot(
          tripId: tripId,
          phase: phase,
          planVersion: planVersion,
          targetPassengerId: currentStopData?['passengerId'] ?? '',
          targetStopId: currentStopId,
        ),
        _locationController.startLiveDriverTracking(tripId: tripId),
      ]);

      await _syncCurrentTargetBookingState();

      // ─────────────────────────────────────────────────────────────
      // [إضافة]
      // بدء الاستماع الحي لإشارات إعادة التخطيط الخارجية
      // مثل USER_CANCELLED القادم من تطبيق الراكب.
      // ─────────────────────────────────────────────────────────────
      _listenToExternalReplanningSignals();

      statusMessage = 'تم تحميل بيانات الرحلة بنجاح';

      if (kDebugMode) {
        await _etaController.debugAllPassengersEta(
          tripId: tripId,
          optimizedStops: optimizedStops,
          passengerNames: passengerNames,
        );
      }
    } catch (e) {
      statusMessage = 'فشل تحميل بيانات الرحلة: $e';
    } finally {
      setLoading(false);
    }
  }

  /*
  ======================================================================
  الدالة: _onDriverLocationUpdated (callback خاص)

  الهدف:
  يُستدعى من TripLocationController عند كل تحديث GPS حقيقي.
  يقرر هل يجب إعادة رسم الخريطة أو تحديث ETA بناءً على:
  - الوقت المنقضي منذ آخر تحديث
  - المسافة التي قطعها السائق منذ آخر رسم
  ======================================================================
  */
  Future<void> _onDriverLocationUpdated(LatLng newPosition) async {
    if (_isHandlingLiveTick) return;
    _isHandlingLiveTick = true;

    try {
      final now = DateTime.now();

      final bool enoughTimeForRoute = _lastRouteUpdateTime == null ||
          now.difference(_lastRouteUpdateTime!) >= _routeUpdateInterval;

      final bool enoughDistanceForRoute = _lastRouteRebuildOrigin == null ||
          Geolocator.distanceBetween(
                _lastRouteRebuildOrigin!.latitude,
                _lastRouteRebuildOrigin!.longitude,
                newPosition.latitude,
                newPosition.longitude,
              ) >=
              _routeRebuildDistanceMeters;

      final bool shouldRebuildRoute =
          enoughTimeForRoute && enoughDistanceForRoute;

      final bool shouldUpdateEta = _lastEtaUpdateTime == null ||
          now.difference(_lastEtaUpdateTime!) >= _etaUpdateInterval;

      // ─────────────────────────────────────────────────────────────
      // الأهم: نحدث ETA أولًا.
      // لأن calculateCurrentStopSmartEta قد يحدّث origin/visual position،
      // ولو رسمنا route قبلها قد نرسم من موقع قديم.
      // ─────────────────────────────────────────────────────────────
      if (shouldUpdateEta && currentStopId.isNotEmpty) {
        _lastEtaUpdateTime = now;
        await calculateCurrentStopSmartEta();
        await calculateAllRemainingPassengersEtaAndPersist();
      }

      // ─────────────────────────────────────────────────────────────
      // بعد ETA الجديد وموقع البداية الأحدث نعيد بناء route.
      // ─────────────────────────────────────────────────────────────
      if (shouldRebuildRoute) {
        _lastRouteUpdateTime = now;
        _lastRouteRebuildOrigin = newPosition;
        await loadCurrentRouteOnMap();
      }
    } finally {
      _isHandlingLiveTick = false;
    }
  }

  /*
  ======================================================================
  الدالة: _onPassengerActionCompleted (callback خاص)

  الهدف:
  يُستدعى من TripPassengerActionsController بعد اكتمال أي إجراء
  تشغيلي (صعود، إنزال، غياب، إلغاء، اكتمال الالتقاط).
  يُعيد بناء الخريطة ويحسب ETA الجديد ويحفظ الـ snapshot.

  [إضافة موضعية]
  قبل إعادة بناء الخريطة، نعيد تشغيل optimizeRouteStops()
  حتى يتم استهلاك نتيجة replanning فعلياً داخل ذاكرة الكنترولر،
  وليس فقط في Firestore أو في الخدمة الخارجية.

  [تعديل متعلق بفصل الإشعارات]
  في النسخة السابقة كان هذا الموضع يرسل إشعار replanningDone
  عبر TripLiveNotifications القديمة.

  الآن:
  - أبقينا منطق التحديث التشغيلي كما هو
  - وأزلنا الإرسال المباشر من الكنترولر
  - لأن عرض هذا النوع سيُدار لاحقًا من طبقة Live Trip
    المخصصة للإشعارات الحية
  ======================================================================
  */
  Future<void> _onPassengerActionCompleted() async {
    _etaController.resetDisplayedEtaCache();
    _lastRouteUpdateTime = null;

    await loadTripStopStates();

    // ─────────────────────────────────────────────────────────────
    // [إضافة]
    // بعد أي حدث تشغيلي مؤثر على المسار (cancel / no-show / boarded / ...)
    // يجب إعادة تشغيل تحسين الترتيب أولاً حتى تتحدث:
    // - currentReplannedStops
    // - currentDropoffStops
    // - current target
    // قبل إعادة رسم الخريطة وحساب ETA.
    // ─────────────────────────────────────────────────────────────
    await optimizeRouteStops();

    // ─────────────────────────────────────────────────────────────
    // 1) أولاً نزامن current target الجديد بعد أي action
    //    لأن الإجراء قد يغير المحطة الحالية.
    // ─────────────────────────────────────────────────────────────
    await loadCurrentRouteOnMap();

    // ─────────────────────────────────────────────────────────────
    // 2) بعدها فقط نحسب ETA للهدف الحالي الجديد.
    // ─────────────────────────────────────────────────────────────
    await calculateCurrentStopSmartEta();

    // ─────────────────────────────────────────────────────────────
    // 3) ثم نحسب ETAs التراكمية.
    // ─────────────────────────────────────────────────────────────
    await calculateAllRemainingPassengersEtaAndPersist();

    // ─────────────────────────────────────────────────────────────
    // 4) وأخيرًا نعيد بناء route مرة ثانية
    //    حتى تتطابق userLiveView/polyline مع ETA الجديد.
    // ─────────────────────────────────────────────────────────────
    await loadCurrentRouteOnMap();

    await _tripRepository.saveCurrentTargetSnapshot(
      tripId: tripId,
      phase: phase,
      planVersion: planVersion,
      targetPassengerId: currentStopData?['passengerId'] ?? '',
      targetStopId: currentStopId,
    );

    await _syncCurrentTargetBookingState();

    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: _onPickupCompleted

  الهدف:
  يُستدعى بعد الضغط على "تم التقاط جميع الركاب".
  يختلف عن _onPassengerActionCompleted في أنه:
  1- يُحدِّث phase إلى 'dropoff'
  2- يُحدِّث currentDropoffStops من نتيجة إعادة التخطيط
  3- يُعيد بناء الخريطة بمحطات الإنزال الجديدة

  ملاحظة مهمة:
  لم نضف هنا Validation جديداً لأن التحقق من صحة الانتقال من
  pickup إلى dropoff يتم مسبقاً داخل:
  TripPassengerActionsController.completePickupAndBuildDropoff()

  وبذلك نتجنب تكرار نفس الشرط مرتين.
  ======================================================================
  */
  Future<void> _onPickupCompleted() async {
    _etaController.resetDisplayedEtaCache();
    _lastRouteUpdateTime = null;

    await loadTripStopStates();

    // الانتقال الرسمي إلى dropoff
    setPhase('dropoff');

    // تحميل محطات الإنزال الجديدة بعد اكتمال pickup
    await optimizeRouteStops();

    // ─────────────────────────────────────────────────────────────
    // 1) أول تحميل route فقط لمزامنة current target الجديد في dropoff
    // ─────────────────────────────────────────────────────────────
    await loadCurrentRouteOnMap();

    // ─────────────────────────────────────────────────────────────
    // 2) حساب ETA للمحطة الحالية الجديدة
    // ─────────────────────────────────────────────────────────────
    await calculateCurrentStopSmartEta();

    // ─────────────────────────────────────────────────────────────
    // 3) حساب ETAs التراكمية
    // ─────────────────────────────────────────────────────────────
    await calculateAllRemainingPassengersEtaAndPersist();

    // ─────────────────────────────────────────────────────────────
    // 4) إعادة بناء route بعد ETA الجديد لضمان تطابق الخريطة
    // ─────────────────────────────────────────────────────────────
    await loadCurrentRouteOnMap();

    await _tripRepository.saveCurrentTargetSnapshot(
      tripId: tripId,
      phase: phase,
      planVersion: planVersion,
      targetPassengerId: currentStopData?['passengerId'] ?? '',
      targetStopId: currentStopId,
    );

    await _syncCurrentTargetBookingState();

    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: loadTripStopStates

  الهدف:
  تحميل الحالة التشغيلية لجميع محطات الرحلة من Firestore.
  تُستدعى عند التهيئة لبناء القائمة الأولية لـ tripStopStates.
  ======================================================================
  */
  Future<void> loadTripStopStates() async {
    tripStopStates = await _tripRepository.loadTripStopStates(
      tripId: tripId,
    );
    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: _loadPassengerNames (خاصة)

  الهدف:
  تحميل أسماء وأرقام جوال الركاب من مجموعة users في Firestore.
  تُستدعى مرة واحدة فقط عند التهيئة لتجنب تكرار الطلبات.
  ======================================================================
  */
  Future<void> _loadPassengerNames() async {
    try {
      final passengerIds =
          tripStopStates.map((s) => s.passengerId).toSet().toList();

      final result = await _tripRepository.loadPassengerNames(
        passengerIds: passengerIds,
      );

      passengerNames = result.names;
      passengerPhones = result.phones;
      notifyListeners();
    } catch (_) {}
  }

  /*
  ======================================================================
  الدالة: optimizeRouteStops

  الهدف:
  تشغيل خوارزمية DVRP لترتيب محطات الرحلة بالشكل الأمثل.
  تُحدّث optimizedStops + currentReplannedStops أو currentDropoffStops
  حسب المرحلة الحالية.
  ======================================================================
  */
  Future<void> optimizeRouteStops() async {
    isOptimizingRoute = true;
    routeOptimizationStatus = 'جاري ترتيب التوقفات الذكي...';
    notifyListeners();

    try {
      final results = await _routeOptimizerService.optimizeTripStops(
        tripId: tripId,
        phase: phase,
      );

      optimizedStops = results;

      if (phase == 'pickup') {
        currentReplannedStops =
            results.where((s) => s.stopType == 'pickup').toList();
      } else {
        currentDropoffStops =
            results.where((s) => s.stopType == 'dropoff').toList();
      }

      debugPrint('✅ [DVRP] تم ترتيب ${results.length} محطة:');
      for (int i = 0; i < results.length; i++) {
        final s = results[i];
        debugPrint(
          '   ${i + 1}- ${s.label} | ${s.passengerId} | ${s.stopType}',
        );
      }

      // [FIX] نحفظ الترتيب الجديد في Firestore (batch atomic).
      // هذا يضمن أن أي مكان يقرأ orderBy('sequence') — بما فيه تطبيق
      // الراكب — يرى نفس الترتيب الذي يسير عليه السائق فعلياً.
      // الكتابة في الخلفية: فشلها لا يوقف الرحلة.
      if (results.isNotEmpty) {
        _routeOptimizerService
            .persistOptimizedSequence(
              tripId: tripId,
              orderedStops: results,
            )
            .catchError((e) {
          debugPrint('⚠️ [DVRP] فشل حفظ الترتيب في Firestore: $e');
        });
      }

      routeOptimizationStatus = results.isEmpty
          ? 'لا توجد محطات مطابقة للمرحلة الحالية'
          : 'تم ترتيب ${results.length} محطة بنجاح';
    } catch (e) {
      routeOptimizationStatus = 'فشل ترتيب التوقفات: $e';
    } finally {
      isOptimizingRoute = false;
      notifyListeners();
    }
  }

  /*
  ======================================================================
  الدالة: loadCurrentRouteOnMap

  الهدف:
  إعادة بناء عناصر الخريطة الكاملة (markers + polylines) بناءً على
  المرحلة والمحطات الحالية. تُستدعى بعد كل تغيير في المسار أو
  الهدف أو موقع السائق.
  ======================================================================
  */
  Future<void> loadCurrentRouteOnMap() async {
    final visibleStops = _mapBuilder.getVisibleStopsForCurrentPhase(
      phase: phase,
      currentReplannedStops: currentReplannedStops,
      optimizedStops: optimizedStops,
      currentDropoffStops: currentDropoffStops,
      tripStopStates: tripStopStates,
    );

    final syncResult = _mapBuilder.syncCurrentTargetFromVisibleStops(
      visibleStops: visibleStops,
    );

    if (syncResult != null) {
      currentStopId = syncResult['stopId'];
      currentStopLabel = syncResult['label'];
      currentStopLatLng = syncResult['latLng'];
      currentStopData = {
        'stopId': syncResult['stopId'],
        'passengerId': syncResult['passengerId'],
        'stopType': syncResult['stopType'],
        'label': syncResult['label'],
        'location': syncResult['geoPoint'],
      };
    } else {
      currentStopId = '';
      currentStopLabel = 'لا توجد محطة حالية';
      currentStopLatLng = null;
      currentStopData = null;
    }

    await _tripRepository.saveCurrentTargetSnapshot(
      tripId: tripId,
      phase: phase,
      planVersion: planVersion,
      targetPassengerId: syncResult?['passengerId'] ?? '',
      targetStopId: syncResult?['stopId'] ?? '',
    );

    final LatLng? busPosition =
        _locationController.currentDriverVisualLatLng ??
            _locationController.currentDriverRawLatLng ??
            _locationController.currentDriverLatLng;

    await _mapBuilder.buildRouteOnMap(
      tripId: tripId,
      phase: phase,
      planVersion: planVersion,
      currentStopId: currentStopId,

      // ─────────────────────────────────────────────────────────────
      // [تعديل آمن]
      // هنا كان يتم تمرير ETA الخام دائماً إلى الخريطة.
      // الآن نمرر ETA فقط إذا كان يجب أن يظهر فعلاً.
      //
      // لو كنا في:
      // - نهاية pickup قبل الضغط على "تم التقاط جميع الركاب"
      // - أو نهاية dropoff قبل/عند إنهاء الرحلة
      //
      // نمرر 0 حتى تختفي بطاقة ETA من العرض فقط.
      // ─────────────────────────────────────────────────────────────
      currentStopEtaSeconds:
          shouldShowEtaOnMap ? _etaController.currentStopEtaSeconds : 0,

      visibleStops: visibleStops,
      busPosition: busPosition,
      allPickupHandled: _mapBuilder.areAllPickupPassengersHandled(
        tripStopStates,
      ),
      currentDropoffStops: currentDropoffStops,
    );

    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: calculateCurrentStopSmartEta

  الهدف:
  حساب ETA الذكي للمحطة الحالية فقط وتحديث الواجهة.
  تُستدعى عند التهيئة (isInitialLoad: true) أو عند تحديث GPS.
  لا تحسب ETA التراكمي لبقية الركاب.
  ======================================================================
  */
  Future<void> calculateCurrentStopSmartEta({
    bool isInitialLoad = false,
  }) async {
    if (currentStopId.isEmpty) {
      statusMessage = 'لا توجد محطة حالية لحساب ETA';
      notifyListeners();
      return;
    }

    if (isInitialLoad) setLoading(true);

    statusMessage = 'جاري حساب ETA الذكي...';

    try {
      await _etaController.calculateCurrentStopSmartEta(
        tripId: tripId,
        currentStopId: currentStopId,
        currentStopData: currentStopData,
        onOriginResolved: _locationController.updateVisualPosition,
        isInitialLoad: isInitialLoad,
      );

      statusMessage = 'تم حساب ETA الذكي بنجاح';
    } catch (e) {
      statusMessage = 'فشل حساب ETA: $e';
    } finally {
      if (isInitialLoad) setLoading(false);
    }
  }

  /*
  ======================================================================
  الدالة: calculateAllRemainingPassengersEtaAndPersist

  الهدف:
  حساب ETA التراكمي لجميع الركاب المتبقين وحفظه في Firestore.
  يعتمد على ترتيب Weijhah الحالي للمحطات وليس Google.
  ======================================================================
  */
  Future<void> calculateAllRemainingPassengersEtaAndPersist() async {
    await _etaController.calculateAllRemainingPassengersEtaAndPersist(
      tripId: tripId,
      visibleStops: _mapBuilder.getVisibleStopsForCurrentPhase(
        phase: phase,
        currentReplannedStops: currentReplannedStops,
        optimizedStops: optimizedStops,
        currentDropoffStops: currentDropoffStops,
        tripStopStates: tripStopStates,
      ),
    );
    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: smoothMoveBusMarker

  الهدف:
  تحريك أيقونة الباص على الخريطة بسلاسة عبر الـ interpolation
  القادم من الصفحة — بدون إعادة رسم كامل للخريطة.
  ======================================================================
  */
  void smoothMoveBusMarker(LatLng interpolatedLatLng) {
    _locationController.updateVisualPosition(interpolatedLatLng);
    _mapBuilder.updateBusMarkerPosition(interpolatedLatLng);
    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: refreshDriverLocation

  الهدف:
  تحديث موقع السائق يدوياً عند التهيئة أو عند الحاجة.
  ======================================================================
  */
  Future<void> refreshDriverLocation() async {
    try {
      await _locationController.refreshDriverLocation(tripId: tripId);
      notifyListeners();
    } catch (e) {
      statusMessage = 'فشل تحميل موقع السائق: $e';
      notifyListeners();
    }
  }

  /*
  ======================================================================
  الدالة: toggleLiveDriverTracking

  الهدف:
  تشغيل أو إيقاف التتبع الحي لموقع السائق يدوياً.
  ======================================================================
  */
  Future<void> toggleLiveDriverTracking() async {
    if (_locationController.isLiveTrackingActive) {
      await _locationController.stopLiveDriverTracking();
      statusMessage = 'تم إيقاف التتبع الحي';
    } else {
      await _locationController.startLiveDriverTracking(tripId: tripId);
    }
    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: completeTripInFirestore

  الهدف:
  تحديث حالة الرحلة إلى COMPLETED في Firestore عند إنهاء الرحلة.
  تُستدعى من زر "إنهاء الرحلة" في الصفحة.

  [إضافة]
  قبل إنهاء الرحلة، نتحقق أن كل الركاب الذين دخلوا مرحلة الإنزال فعلياً
  قد أصبحوا DROPPED_OFF.

  لماذا؟
  حتى لا تُغلق الرحلة مبكراً بينما يوجد راكب صعد ولم يُنزّل بعد.

  [التعديل المهم]
  هنا أصبحنا نجمع فقط حالات dropoff للركاب الذين كانت
  حالة pickup الخاصة بهم = BOARDED.
  وهذا يمنع أن تتسبب حالات cancelled/no_show في منع
  إنهاء الرحلة بشكل خاطئ.

  مهم:
  لم نغير منطق الإنهاء نفسه،
  فقط صححنا البيانات التي تُرسل إلى validator.
  ======================================================================
  */
  Future<void> completeTripInFirestore() async {
    try {
      final dropoffStatuses = _collectRelevantDropoffStatuses();

      final validation = _validator.validateTripCompletion(
        boardedPassengerDropoffStatuses: dropoffStatuses,
      );

      if (!validation.isValid) {
        statusMessage = validation.message;
        notifyListeners();
        return;
      }

      await _tripRepository.completeTrip(tripId: tripId);

      // رسالة نجاح محلية تساعد الصفحة على التمييز بين
      // نجاح الإنهاء ورفضه من الـ validator.
      statusMessage = 'تم إنهاء الرحلة';
      notifyListeners();
    } catch (e) {
      statusMessage = 'فشل تحديث حالة الرحلة: $e';
      notifyListeners();
    }
  }

  /*
  ======================================================================
  الدالة: setLoading

  الهدف:
  تغيير حالة التحميل العامة وإخطار الواجهة.
  ======================================================================
  */
  void setLoading(bool value) {
    isLoading = value;
    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: setPhase

  الهدف:
  تغيير مرحلة الرحلة يدوياً عند الحاجة.
  ======================================================================
  */
  void setPhase(String value) {
    phase = value;

    // إخبار etaController بالمرحلة الجديدة حتى يعرض
    // النص الصحيح: "إلى الراكب" أو "إلى نقطة الإنزال"
    _etaController.setPhase(value);

    statusMessage = 'تم تغيير المرحلة إلى $value';
    notifyListeners();
  }

  /*
======================================================================
الدالة: startTrip

الهدف:
بدء الرحلة فعلياً من جهة السائق، وتحديث الحالة في Firestore
حتى يعرف الراكب أن الرحلة بدأت.

ماذا تفعل الآن:
1- تفعّل الحالة المحلية (UI)
2- تحدث حالة الرحلة في Firestore إلى ACTIVE
3- تُشعر الواجهة بالتحديث

مهم:
- لا نعتمد فقط على isTripStarted لأنها محلية
- المصدر الحقيقي للحالة هو Firestore (trip.status)
======================================================================
*/
  Future<void> startTrip() async {
    // حماية صحيحة
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ startTrip: tripId فارغ');
      return;
    }

    // تحديث UI
    isTripStarted = true;
    statusMessage = 'تم بدء الرحلة';
    notifyListeners();

    try {
      // 🔥 التحديث الحقيقي في Firestore
      await _tripRepository.startTrip(tripId: tripId);

      debugPrint('✅ تم تحديث الحالة إلى ACTIVE');

      // ─────────────────────────────────────────────────────────────
      // [إصلاح حاسم]
      // بعد تغيير حالة الرحلة إلى ACTIVE مباشرةً،
      // نزامن حالة booking للراكب الحالي حتى يحصل على:
      //   - canTrackLive = true
      //   - rideStatus = DRIVER_ON_THE_WAY
      //
      // قبل هذا الإصلاح كان هناك فجوة زمنية بين:
      //   trips/{id}.status = 'ACTIVE'        ← يُكتب هنا
      //   bookings/{id}.canTrackLive = true    ← كان يُكتب فقط بعد
      //                                           أول حدث تشغيلي للراكب
      //
      // هذه الفجوة كانت تجعل زر "تتبع الرحلة" على جهة الراكب
      // يبقى معطلاً رغم بدء الرحلة فعلياً.
      // ─────────────────────────────────────────────────────────────
      await _syncCurrentTargetBookingState();
    } catch (e) {
      debugPrint('❌ فشل بدء الرحلة: $e');

      // [إصلاح]
      // إعادة الحالة المحلية إلى false حتى لا يتباين UI مع Firestore
      // في حالة فشل الكتابة.
      isTripStarted = false;
      statusMessage = 'فشل بدء الرحلة';
      notifyListeners();
    }
  }

  void stopTrip() {
    isTripStarted = false;
    statusMessage = 'تم إيقاف الرحلة';
    notifyListeners();
  }

  /*
  ======================================================================
  Private Helpers
  ======================================================================
  */

  // ────────────────────────────────────────────────────────────────────
  // [تعديل] استخراج حالات الإنزال ذات الصلة بإنهاء الرحلة
  //
  // الهدف:
  // جمع حالات dropoff للركاب الذين صعدوا فعلياً فقط.
  //
  // لماذا هذا التعديل مهم؟
  // لأن وجود dropoff stop لراكب أصبح NO_SHOW أو CANCELLED
  // لا يعني أنه دخل مرحلة الإنزال فعلاً.
  // ولو مررنا جميع حالات dropoff إلى validator فسنحصل أحياناً
  // على رفض خاطئ لإنهاء الرحلة.
  //
  // المنطق الصحيح:
  // 1) نحدد الركاب الذين كانت محطة pickup الخاصة بهم = BOARDED
  // 2) نأخذ فقط dropoff statuses الخاصة بهؤلاء
  // 3) هذه فقط هي التي يجب أن تصبح DROPPED_OFF قبل إنهاء الرحلة
  // ────────────────────────────────────────────────────────────────────
  List<String> _collectRelevantDropoffStatuses() {
    // نحدد أولاً الركاب الذين صعدوا فعلياً من خلال pickup stop
    final Set<String> boardedPassengerIds = tripStopStates
        .where(
          (s) => s.stopType == 'pickup' && s.status == 'BOARDED',
        )
        .map((s) => s.passengerId)
        .where((id) => id.trim().isNotEmpty)
        .toSet();

    // إذا لم يوجد أي راكب صعد، نرجع قائمة فارغة
    // وسيقرر الـ validator الرسالة المناسبة.
    if (boardedPassengerIds.isEmpty) return [];

    // نرجع فقط حالات dropoff التابعة للركاب الذين صعدوا
    return tripStopStates
        .where(
          (s) =>
              s.stopType == 'dropoff' &&
              boardedPassengerIds.contains(s.passengerId),
        )
        .map((s) => s.status)
        .toList();
  }

  // ────────────────────────────────────────────────────────────────────
  // [إضافة آمنة] هل يجب إخفاء ETA أثناء الانتقال من pickup إلى dropoff؟
  //
  // متى؟
  // عندما تكون phase الحالية ما زالت pickup
  // ولكن جميع ركاب الالتقاط تم التعامل معهم بالفعل
  // (أي المرحلة الانتقالية التي يظهر فيها زر
  // "تم التقاط جميع الركاب")
  //
  // لماذا؟
  // لأن عرض ETA هنا يكون مضللاً، إذ لا توجد "محطة pickup حالية"
  // منطقياً، والسائق بانتظار تأكيد الانتقال إلى dropoff فقط.
  // ────────────────────────────────────────────────────────────────────
  bool _shouldHideEtaDuringPickupToDropoffTransition() {
    if (phase != 'pickup') return false;

    return _mapBuilder.areAllPickupPassengersHandled(tripStopStates);
  }

  // ────────────────────────────────────────────────────────────────────
  // [إضافة آمنة] هل يجب إخفاء ETA في مرحلة إنهاء الرحلة؟
  //
  // متى؟
  // عندما نكون في dropoff phase
  // وكل الركاب الذين صعدوا فعلياً أصبحوا DROPPED_OFF
  //
  // لماذا؟
  // لأن هذه هي المرحلة التي لا نريد فيها إظهار شريط ETA،
  // بل نريد فقط إظهار واجهة/زر إنهاء الرحلة.
  //
  // ملاحظة:
  // نحن لا نعتمد على جميع dropoff stops بشكل أعمى،
  // بل فقط على ركاب BOARDED الفعليين،
  // بنفس منطق التحقق المعتمد في completeTripInFirestore().
  // ────────────────────────────────────────────────────────────────────
  bool _shouldHideEtaAtTripFinishStage() {
    if (phase != 'dropoff') return false;

    final relevantDropoffStatuses = _collectRelevantDropoffStatuses();

    // إذا لم يوجد ركاب صعدوا أصلاً فلا نعتبرها مرحلة ETA نشطة
    if (relevantDropoffStatuses.isEmpty) return true;

    return relevantDropoffStatuses.every((status) => status == 'DROPPED_OFF');
  }

  // ────────────────────────────────────────────────────────────────────
  // [إضافة] مزامنة حالة الحجوزات مع الهدف الحالي في مرحلة الالتقاط
  //
  // الهدف:
  // إنشاء "الجسر" الناقص بين:
  // - currentTargetPassengerId في الرحلة
  // - rideStatus داخل booking
  //
  // لماذا نحتاج هذا الجسر؟
  // لأن جهة الراكب لا تكتفي بأن يكون هو الهدف الحالي داخل trip,
  // بل تشترط أيضاً أن يكون booking.rideStatus = DRIVER_ON_THE_WAY
  // مع isCurrentTarget = true.
  //
  // ماذا تفعل هذه الدالة؟
  // 1) تحدد الراكب الهدف الحالي من currentStopData/currentTarget
  // 2) تحدّث booking الخاص به إلى:
  //    - rideStatus = DRIVER_ON_THE_WAY
  //    - isCurrentTarget = true
  //    - canTrackLive = true
  // 3) تحدّث بقية ركاب الالتقاط المنتظرين إلى:
  //    - isCurrentTarget = false
  //    - rideStatus تبقى WAITING
  //
  // مهم جداً:
  // - هذه الدالة تعمل فقط في مرحلة pickup
  // - لا تلمس حالات ARRIVED / BOARDED / NO_SHOW / CANCELLED / COMPLETED
  // - لا تغيّر منطق المسار أو ETA
  // - فقط تزامن حالة العرض المطلوبة لجهة الراكب
  // ────────────────────────────────────────────────────────────────────
  Future<void> _syncCurrentTargetBookingState() async {
    try {
      // نعمل فقط أثناء مرحلة الالتقاط
      if (phase != 'pickup') return;

      // يجب أن يكون عندنا راكب حالي واضح
      final String currentPassengerId =
          (currentStopData?['passengerId'] ?? '').toString();

      if (currentPassengerId.isEmpty) return;

      // نمر فقط على ركاب الالتقاط
      final pickupStates =
          tripStopStates.where((s) => s.stopType == 'pickup').toList();

      for (final stopState in pickupStates) {
        final passengerId = stopState.passengerId;

        // لا نلمس الحالات المنتهية أو التشغيلية المتقدمة
        final isTerminalOrHandled =
            stopState.status == 'ARRIVED' ||
                stopState.status == 'BOARDED' ||
                stopState.status == 'NO_SHOW' ||
                stopState.status == 'CANCELLED' ||
                stopState.status == 'COMPLETED';

        if (isTerminalOrHandled) continue;

        // ==========================================================
        // 1) الراكب الهدف الحالي
        // ==========================================================
        if (passengerId == currentPassengerId) {
          await _bookingRepository.updateBookingForPassenger(
            tripId: tripId,
            passengerId: passengerId,
            data: {
              'rideStatus': 'DRIVER_ON_THE_WAY',
              'isCurrentTarget': true,
              'canTrackLive': true,
            },
          );

          // تحديث snapshot الهدف الحالي
          await _tripRepository.saveCurrentTargetSnapshot(
            tripId: tripId,
            phase: phase,
            planVersion: planVersion,
            targetPassengerId: passengerId,
            targetStopId: currentStopId,
          );

          // حفظ ETA للراكب الحالي بدون حذف بقية الـ ETAs
          if (_etaController.currentStopEtaSeconds > 0 &&
              currentStopId.isNotEmpty) {
            final Map<String, dynamic> mergedEtaMap = {};

            // ننسخ الموجود حاليًا من كنترولر ETA نفسه
            for (final entry
                in _etaController.livePassengerEtaSeconds.entries) {
              mergedEtaMap[entry.key] = {
                'etaSeconds': entry.value,
                'stopId': entry.key == passengerId ? currentStopId : '',
                'stopType': 'pickup',
                'label': entry.key == passengerId ? currentStopLabel : '',
                'sequence': entry.key == passengerId ? 1 : 0,
              };
            }

            // نضمن تحديث الراكب الحالي بالقيمة الأحدث
            mergedEtaMap[passengerId] = {
              'etaSeconds': _etaController.currentStopEtaSeconds,
              'stopId': currentStopId,
              'stopType': 'pickup',
              'label': currentStopLabel,
              'sequence': 1,
            };

            await _tripRepository.savePassengerEtas(
              tripId: tripId,
              etaMap: mergedEtaMap,
            );
          }
        } else {
          // ==========================================================
          // 2) بقية الركاب المنتظرين في مرحلة الالتقاط
          // ==========================================================
          await _bookingRepository.updateBookingForPassenger(
            tripId: tripId,
            passengerId: passengerId,
            data: {
              'rideStatus': 'WAITING',
              'isCurrentTarget': false,
              'canTrackLive': true,
            },
          );
        }
      }
    } catch (e) {
      debugPrint('⚠️ فشل مزامنة booking مع الهدف الحالي: $e');
    }
  }

  /*
  ======================================================================
  الدالة: _listenToExternalReplanningSignals

  الهدف:
  الاستماع الحي إلى مستند الرحلة لاكتشاف إشارات إعادة التخطيط
  القادمة من خارج شاشة السائق، مثل:
  - USER_CANCELLED من جهة الراكب

  لماذا نحتاجها؟
  لأن جهة الراكب قد تكتب:
  - needsReplanning = true
  - replanningReason = USER_CANCELLED

  بينما الكنترولر هنا لا يلتقط ذلك تلقائياً بدون listener.

  ماذا نفعل عند وصول الإشارة؟
  1) نتحقق أن الإشارة جديدة وليست مكررة
  2) نعيد تحميل المسار والـ ETA عبر _onPassengerActionCompleted()
  3) ننظف الإشارة بعد معالجتها حتى لا تتكرر
  ======================================================================
  */
  void _listenToExternalReplanningSignals() {
    _tripDocSubscription?.cancel();

    if (tripId.trim().isEmpty) return;

    _tripDocSubscription = FirebaseFirestore.instance
        .collection('trips')
        .doc(tripId)
        .snapshots()
        .listen((doc) async {
      if (!doc.exists) return;
      if (_isHandlingExternalReplanning) return;

      final data = doc.data() ?? {};
      final bool needsReplanning = data['needsReplanning'] == true;
      final String reason = (data['replanningReason'] ?? '').toString().trim();

      // حالياً نلتقط فقط الإلغاء القادم من جهة الراكب
      if (!needsReplanning || reason != 'USER_CANCELLED') return;

      final dynamic updatedAt = data['updatedAt'];
      final String token = '${reason}_${updatedAt?.toString() ?? 'no_time'}';

      if (token == _lastHandledExternalReplanningToken) return;
      _lastHandledExternalReplanningToken = token;

      _isHandlingExternalReplanning = true;

      try {
        statusMessage = 'تم رصد إلغاء من الراكب، جارٍ تحديث المسار...';
        notifyListeners();

        await _onPassengerActionCompleted();

        // تنظيف الإشارة بعد نجاح المعالجة
        await FirebaseFirestore.instance.collection('trips').doc(tripId).update({
          'needsReplanning': false,
          'replanningReason': FieldValue.delete(),
          'replanningHandledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        statusMessage = 'تم تحديث المسار بعد إلغاء الراكب';
        notifyListeners();
      } catch (e) {
        debugPrint('⚠️ فشل التعامل مع إعادة التخطيط الخارجية: $e');
      } finally {
        _isHandlingExternalReplanning = false;
      }
    });
  }

  /*
  ======================================================================
  dispose

  الهدف:
  تنظيف الموارد عند إغلاق الصفحة — يُوقف التتبع الحي ويلغي
  الاشتراكات النشطة.
  ======================================================================
  */
  @override
  void dispose() {
    _tripDocSubscription?.cancel();
    _locationController.dispose();
    super.dispose();
  }
}