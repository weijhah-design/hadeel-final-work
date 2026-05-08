/*
======================================================================
اسم الملف: tracking_map_controller.dart

المسار المقترح:
lib/presentation_layer/ui/user/trip_live/services/tracking_map_controller.dart

الطبقة:
Presentation Layer / User / Trip Live / Services

الهدف:
عزل كامل منطق الخريطة (markers + polylines + bus animation)
عن الصفحة الرئيسية.

قبل الـ refactoring:
كل هذا المنطق كان مدفوناً داخل _TrackingPageState مباشرة،
مما جعل الصفحة ثقيلة وصعبة القراءة.

بعد الـ refactoring:
الصفحة تستدعي فقط:
  mapCtrl.syncWithController(controller)
  mapCtrl.markers
  mapCtrl.polylines

لماذا هنا وليس في UserLiveTripController؟
لأن هذا المنطق يعتمد على AnimationController (Vsync) وGoogleMapController
وهذان مرتبطان بـ widget lifecycle، وليس بـ data lifecycle.

من يستخدم هذا الملف؟
_TrackingPageState فقط
======================================================================
*/
/*
======================================================================
اسم الملف: tracking_map_controller.dart

المسار:
lib/presentation_layer/ui/user/trip_live/services/tracking_map_controller.dart

التحديث — توحيد شكل الخريطة مع السائق:
- أيقونة الباص      : createBusMarkerBytes()              ← نفس السائق
- أيقونة المحطة     : createStopDotBytes(isCurrent: true) ← نفس السائق
- لون Polyline      : 0xFF0F172A عرض 5                   ← نفس السائق
- animation الباص   : easeInOut 1200ms                    ← نفس السائق

الفرق الوحيد المقصود عن السائق:
الراكب يقرأ polyline جاهزة من Firestore (userLiveView.polylinePoints)
لأن السائق هو من يحسبها عبر Google Directions ويحفظها فيه.
======================================================================
*/

import 'dart:async';
import 'dart:math' show min, max;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/map_marker_painter.dart';
import 'package:flutter_weijhah_app/data/models/user_live_trip_models.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/controllers/user_live_trip_controller.dart';
import 'package:flutter_weijhah_app/microservices/eta_service/eta_service.dart';

class TrackingMapController {

  // ──────────────────────────────────────────────────────────────────────
  // كنترولر خريطة Google
  // ──────────────────────────────────────────────────────────────────────
  final Completer<GoogleMapController> _mapCompleter =
      Completer<GoogleMapController>();

  void onMapCreated(GoogleMapController c) {
    if (!_mapCompleter.isCompleted) _mapCompleter.complete(c);
  }

  bool get isMapReady => _mapCompleter.isCompleted;

  // ──────────────────────────────────────────────────────────────────────
  // Cache الأيقونات المخصصة — نفس نظام السائق
  // ──────────────────────────────────────────────────────────────────────
  BitmapDescriptor? _cachedBusIcon;
  BitmapDescriptor? _cachedCurrentStopIcon;

  /// تحميل أيقونات الماركر مرة واحدة فقط ثم إعادة استخدامها.
  /// نفس الأيقونات المستخدمة في خريطة السائق (trip_map_builder.dart)
  Future<void> _ensureIconsLoaded() async {
    _cachedBusIcon ??=
        BitmapDescriptor.fromBytes(await createBusMarkerBytes());
    _cachedCurrentStopIcon ??= BitmapDescriptor.fromBytes(
      await createStopDotBytes(isCurrent: true, isDropoff: false),
    );
  }

  // ──────────────────────────────────────────────────────────────────────
  // Animation الباص
  // ──────────────────────────────────────────────────────────────────────
  late final AnimationController _busAnimCtrl;

  void initAnimation(TickerProvider vsync) {
    _busAnimCtrl = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 1200),
    )..addListener(_onBusAnimTick);
  }

  LatLng? _animStart;
  LatLng? _animEnd;
  LatLng? animatedBusLatLng;
  LatLng? _lastRawLatLng;

  // آخر موقع ناجح للباص — يُستخدم كـ fallback عند انقطاع GPS
  // يُحدَّث تلقائياً في كل مرة يُحلَّ فيها busPos بنجاح
  LatLng? _lastKnownBusPos;

  // ──────────────────────────────────────────────────────────────────────
  // [DROPOFF DIRECT ROUTE] كاش المسار المباشر للراكب غير المستهدف
  //
  // بدلاً من الاعتماد على dropoffFullRoutePoints المحفوظ في Firestore
  // (والذي قد يكون فارغاً أو قديماً)، نحسب المسار مباشرة من
  // موقع الباص الحالي إلى محطة هذا الراكب تحديداً.
  //
  // الكاش يمنع إعادة الطلب في كل rebuild.
  // يُبطَل عند: تغيير محطة الإنزال، أو تحرك الباص أكثر من ~150م.
  // ──────────────────────────────────────────────────────────────────────
  List<LatLng>? _dropoffRouteCache;
  LatLng?       _dropoffRouteCacheBusPos;
  String?       _dropoffRouteCacheStopId;
  bool          _isComputingDropoffRoute = false;

  // ──────────────────────────────────────────────────────────────────────
  // عناصر الخريطة
  // ──────────────────────────────────────────────────────────────────────
  Set<Marker>   markers   = {};
  Set<Polyline> polylines = {};

  final VoidCallback onMapUpdated;

  /// خدمة ETA — تُستخدم لحساب مسار حقيقي للراكب غير المستهدف خلال الإنزال
  final EtaService _etaService;

  TrackingMapController({
    required this.onMapUpdated,
    EtaService? etaService,
  }) : _etaService = etaService ?? EtaService();

  // ──────────────────────────────────────────────────────────────────────
  // sync — تُستدعى من controller.addListener في الصفحة
  // ──────────────────────────────────────────────────────────────────────
  Future<void> sync(UserLiveTripController ctrl) async {
    final trip = ctrl.trip;
    if (trip == null) return;

    final geo = trip.currentDriverLocation;
    if (geo != null) {
      final newRaw = LatLng(geo.latitude, geo.longitude);
      if (_lastRawLatLng == null) {
        _lastRawLatLng    = newRaw;
        animatedBusLatLng = newRaw;
      } else if (_hasChanged(_lastRawLatLng!, newRaw)) {
        _startAnim(from: animatedBusLatLng ?? _lastRawLatLng!, to: newRaw);
        _lastRawLatLng = newRaw;
      }
    }

    // ══════════════════════════════════════════════════════════════
    // [VALIDATION LOG] — تحقق من مصدر ETA
    // يُجيب: هل ETA يأتي من userLiveView أم livePassengerEtas؟
    // ══════════════════════════════════════════════════════════════
    debugPrint('═══════════════════════════════════════════════════════');
    debugPrint('🗺️  [VALIDATE-MAP-SYNC] sync() استُدعيت');
    debugPrint('   ├ showLiveMap         : ${ctrl.showLiveMap}');
    debugPrint('   ├ routePhase          : ${ctrl.trip?.routePhase}');
    debugPrint('   ├ isCurrentUserTarget : ${ctrl.isCurrentUserTarget}');
    debugPrint('   ├ userLiveView?.targetPassengerId: ${trip.userLiveView?.targetPassengerId}');
    debugPrint('   ├ userLiveView?.etaSec: ${trip.userLiveView?.etaSeconds}');
    debugPrint('   ├ polylinePoints.len  : ${ctrl.userLivePolylinePoints.length}');
    debugPrint('   ├ livePassengerEtas[userId]: ${trip.livePassengerEtas[ctrl.trip?.currentTargetPassengerId]}');
    debugPrint('   ├ displayedEtaText    : ${ctrl.displayedEtaText}');
    debugPrint('   └ displayedEtaSec     : ${ctrl.displayedEtaSeconds}');
    final etaSource = (ctrl.isCurrentUserTarget &&
        trip.userLiveView != null &&
        trip.userLiveView!.targetPassengerId == ctrl.trip?.currentTargetPassengerId)
        ? 'userLiveView.etaSeconds'
        : 'livePassengerEtas[userId]';
    debugPrint('   🔍 ETA source detected: $etaSource');
    debugPrint('═══════════════════════════════════════════════════════');
    // ══════════════════════════════════════════════════════════════

    await _rebuild(ctrl);
  }

  // ──────────────────────────────────────────────────────────────────────
  // _rebuild — يبني markers + polylines بالأيقونات الموحّدة مع السائق
  // ──────────────────────────────────────────────────────────────────────
  Future<void> _rebuild(UserLiveTripController ctrl) async {
    // تحميل الأيقونات المخصصة (مرة واحدة فقط — مثل السائق)
    await _ensureIconsLoaded();

    final newMarkers   = <Marker>{};
    final newPolylines = <Polyline>{};

    // هل الراكب صعد بالفعل؟
    final bool hasBoarded = ctrl.booking?.rideStatus == RideStatus.boarded ||
                            ctrl.booking?.rideStatus == RideStatus.dropoffInProgress;

    // ── 1) Marker الباص ───────────────────────────────────────────────
    // سلسلة الأولوية (من الأفضل للأدنى):
    // 1. animatedBusLatLng                    — الموقع المتحرك الحالي
    // 2. driver.currentLocation               — stream السائق المباشر
    // 3. _lastKnownBusPos                     — آخر موقع معروف (fallback GPS)
    // 4. ctrl.userLivePolylinePoints.first    — fallback عبر userLiveView (الراكب الحالي)
    // 5. trip.currentDriverLocation           — [DROPOFF FIX] مباشر من مستند الرحلة
    // 6. trip.userLiveView.polylinePoints[0]  — [DROPOFF FIX] موقع الباص عند آخر حساب مسار
    LatLng? busPos = animatedBusLatLng;

    // Fallback 2: موقع السائق من stream السائق
    if (busPos == null) {
      final driverGeo = ctrl.driver?.currentLocation;
      if (driverGeo != null) {
        busPos = LatLng(driverGeo.latitude, driverGeo.longitude);
        animatedBusLatLng = busPos;
      }
    }

    // Fallback 3: آخر موقع معروف للباص (يُحفظ من الـ rebuilds السابقة)
    // يضمن استمرار ظهور الباص حتى لو انقطع GPS مؤقتاً
    if (busPos == null && _lastKnownBusPos != null) {
      busPos = _lastKnownBusPos;
      debugPrint('   🔁 [BUS-FALLBACK-3] استخدام آخر موقع معروف: $_lastKnownBusPos');
    }

    // Fallback 4: أول نقطة في polyline (إذا كانت متاحة)
    // يضمن وجود باص دائماً طالما الرحلة نشطة ولها مسار
    if (busPos == null) {
      final pts = ctrl.userLivePolylinePoints;
      if (pts.isNotEmpty) {
        busPos = LatLng(pts.first.lat, pts.first.lng);
        debugPrint('   🔁 [BUS-FALLBACK-4] استخدام أول نقطة polyline: $busPos');
      }
    }

    // ── [DROPOFF FIX] Fallback 5: موقع السائق من trip مباشرة ────────
    //
    // لماذا هذا الـ fallback موجود هنا؟
    // خلال مرحلة الإنزال، الراكب الذي ليس الهدف الحالي للسائق
    // لن تحتوي userLivePolylinePoints على أي نقاط (تُرجع [] دائماً)،
    // لأن userLiveView.targetPassengerId يشير لراكب آخر.
    //
    // بالتالي: Fallback 4 يفشل أيضاً (pts فارغة).
    //
    // الحل: نقرأ currentDriverLocation مباشرة من مستند الرحلة —
    // وهو نفس المصدر الذي يستخدمه sync() في الأعلى.
    // هذا يضمن أن busPos دائماً غير null طالما السائق يُرسل موقعه،
    // بصرف النظر عن من هو الهدف الحالي في userLiveView.
    //
    // الخصوصية محفوظة: busPos هو موقع الباص فقط، وليس وجهة أي راكب آخر.
    if (busPos == null && ctrl.isInDropoffPhaseAndBoarded) {
      final driverGeo = ctrl.trip?.currentDriverLocation;
      if (driverGeo != null) {
        busPos = LatLng(driverGeo.latitude, driverGeo.longitude);
        animatedBusLatLng = busPos;
        debugPrint('   🔁 [BUS-FALLBACK-5-DROPOFF] قراءة currentDriverLocation مباشرة خلال الإنزال: $busPos');
      }
    }

    // ── [DROPOFF FIX] Fallback 6: أول نقطة من trip.userLiveView.polylinePoints ──
    //
    // لماذا هذا الـ fallback ضروري؟
    // الحالة المؤكدة من السجلات:
    //   - animatedBusLatLng         = null  (لم يبدأ animation بعد)
    //   - driver.currentLocation    = null  (stream السائق لم يتصل بعد)
    //   - _lastKnownBusPos          = null  (أول render لهذه الجلسة)
    //   - userLivePolylinePoints     = []   (يعود [] للراكب غير المستهدف)
    //   - trip.currentDriverLocation = null  (حقل الموقع في الرحلة فارغ)
    //
    // النتيجة بدون هذا الـ fallback: busPos = null → لا باص ولا مسار.
    //
    // الحل:
    // trip.userLiveView.polylinePoints موجود دائماً خلال الإنزال
    // (حُسب للراكب الأول). أول نقطة في هذا المسار = موقع الباص
    // حين حُسب المسار آخر مرة، وهو تقريب كافٍ لعرض المسار.
    //
    // الخصوصية محفوظة تماماً:
    //   - نأخذ فقط النقطة الأولى (= موقع الباص، ليس وجهة أحد)
    //   - المسار يُرسم نحو وجهة هذا الراكب تحديداً (stopLatLng)
    //   - وجهة الراكب الأول لا تُستخدم ولا تُعرض هنا
    //
    // مرحلة الالتقاط (pickup) لا تتأثر:
    //   isInDropoffPhaseAndBoarded = false أثناء pickup → لا يُنفَّذ هذا الـ fallback.
    if (busPos == null && ctrl.isInDropoffPhaseAndBoarded) {
      final liveViewPts = ctrl.trip?.userLiveView?.polylinePoints;
      if (liveViewPts != null && liveViewPts.isNotEmpty) {
        final firstPt = liveViewPts.first;
        busPos = LatLng(firstPt.lat, firstPt.lng);
        animatedBusLatLng = busPos;
        debugPrint('   🔁 [BUS-FALLBACK-6-DROPOFF] موقع الباص من userLiveView.polylinePoints[0]: $busPos');
      }
    }

    // حفظ آخر موقع ناجح للباص
    if (busPos != null) {
      _lastKnownBusPos = busPos;
    }

    // سجل موجز للحالة بعد حل busPos — يُساعد في المتابعة المستقبلية
    debugPrint('🖼️  [REBUILD] phase=${ctrl.trip?.routePhase} | isDropoffBoarded=${ctrl.isInDropoffPhaseAndBoarded} | busPos=${busPos != null ? "OK" : "NULL"} | polyline=${ctrl.userLivePolylinePoints.length} | dropoffStop=${ctrl.dropoffStop?.stopId ?? "null"}');

    if (busPos != null) {
      newMarkers.add(Marker(
        markerId  : const MarkerId('bus'),
        position  : busPos,
        icon      : _cachedBusIcon ?? BitmapDescriptor.defaultMarker,
        anchor    : const Offset(0.5, 0.5),
        zIndex    : 10,
        infoWindow: const InfoWindow(title: 'موقع الباص'),
      ));
    }

    // ── 2) Marker المحطة (الالتقاط أو الوجهة) ──────────────────────────
    // الأولوية: tripStop.location → booking.pickupLocation/destinationLocation
    GeoPoint? stopGeo;
    String stopLabel;

    if (hasBoarded) {
      stopGeo = ctrl.dropoffStop?.location ?? ctrl.booking?.destinationLocation;
      stopLabel = 'وجهتك (نقطة الوصول)';
    } else {
      stopGeo = ctrl.pickupStop?.location ?? ctrl.booking?.pickupLocation;
      stopLabel = 'نقطة الالتقاط الخاصة بك';
    }

    // [FIX 3] Fallback: بحث في tripStops بـ stopId أو passengerId
    //
    // طبقة 1: بحث بـ stopId (من booking.pickupStopId/dropoffStopId)
    // طبقة 2: إذا فشل → بحث بـ passengerId + stopType (أكثر مرونة)
    //
    // لماذا نحتاج الطبقة 2؟
    // - إذا كان booking.pickupStopId لا يتطابق مع doc.id في tripstops
    //   (بسبب بيانات قديمة أو مشكلة في الكتابة)
    //   الطبقة الأولى تفشل، لكن الطبقة الثانية تجد المحطة بـ passengerId
    if (stopGeo == null && ctrl.tripStops.isNotEmpty) {
      // === طبقة 1: بحث بـ stopId ===
      final stopId = hasBoarded
          ? (ctrl.booking?.dropoffStopId ?? '')
          : (ctrl.booking?.pickupStopId ?? '');
      if (stopId.isNotEmpty) {
        try {
          final found = ctrl.tripStops.firstWhere((s) => s.stopId == stopId);
          stopGeo = found.location;
          debugPrint('   ✅ [FIX3-L1] stopGeo resolved by stopId: ${found.location}');
        } catch (_) {
          // [LOG DIAGNOSIS] طباعة جميع stopIds المتاحة لمقارنتها بـ pickupStopId
          debugPrint('   ⚠️ [FIX3-L1-FAIL] stopId=$stopId NOT FOUND in tripStops');
          debugPrint('   ⚠️ Available stopIds in tripStops:');
          for (final s in ctrl.tripStops) {
            debugPrint('      → stopId=${s.stopId} | passengerId=${s.passengerId} | type=${s.stopType} | loc=${s.location}');
          }
        }
      }

      // === طبقة 2: بحث بـ passengerId + stopType إذا فشلت الطبقة 1 ===
      if (stopGeo == null) {
        final userId = ctrl.booking?.userId ?? '';
        final targetType = hasBoarded ? StopType.dropoff : StopType.pickup;
        if (userId.isNotEmpty) {
          try {
            final found = ctrl.tripStops.firstWhere(
              (s) => s.passengerId == userId && s.stopType == targetType,
            );
            stopGeo = found.location;
            debugPrint('   ✅ [FIX3-L2] stopGeo resolved by passengerId+type: ${found.location}');
          } catch (_) {
            debugPrint('   ❌ [FIX3-L2-FAIL] passengerId=$userId, type=$targetType not found');
          }
        }
      }
    }

    // ══════════════════════════════════════════════════════════════
    // [VALIDATION LOG] — تحقق من نتيجة stopGeo
    // ══════════════════════════════════════════════════════════════
    debugPrint('   ├ stopGeo (for marker) : ${stopGeo != null ? "OK(${stopGeo.latitude}, ${stopGeo.longitude})" : "NULL ← Stop marker لن يُرسم! [السبب الجذري]"}');
    if (stopGeo == null) {
      debugPrint('   ├   ↳ pickupStop?.location    = ${ctrl.pickupStop?.location}');
      debugPrint('   ├   ↳ booking?.pickupLocation = ${ctrl.booking?.pickupLocation}');
      debugPrint('   └   ↳ [CONFIRMED] كلاهما null → لا marker محطة');
    }
    // ══════════════════════════════════════════════════════════════

    LatLng? stopLatLng;
    if (stopGeo != null) {
      stopLatLng = LatLng(stopGeo.latitude, stopGeo.longitude);
      newMarkers.add(Marker(
        markerId  : const MarkerId('user_point'),
        position  : stopLatLng,
        icon      : _cachedCurrentStopIcon ?? BitmapDescriptor.defaultMarker,
        anchor    : const Offset(0.5, 0.5),
        infoWindow: InfoWindow(title: stopLabel),
      ));
    }

    // ── 3) Polyline ← المسار الحالي ──────────────────────────────────
    // نُظهره إذا كان التتبع متاحاً أو إذا كان الراكب قد صعد (مرحلة الإنزال)
    final bool showRoute = ctrl.showLiveMap || hasBoarded || ctrl.trip?.routePhase == 'dropoff';

    if (showRoute) {
      final pts = ctrl.userLivePolylinePoints
          .map((p) => LatLng(p.lat, p.lng))
          .toList();

      // ── [DROPOFF FIX] Fallback الخط المستقيم ────────────────────────
      //
      // متى يُفعَّل هذا الـ fallback؟
      // في حالتين:
      //
      // أ) الراكب الأول في الإنزال (الهدف الحالي):
      //    إذا فشل Google Directions في جلب polyline → نرسم خطاً مستقيماً.
      //
      // ب) [الحالة الأساسية للإصلاح] الراكب الثاني أو الثالث في الإنزال:
      //    userLivePolylinePoints تُرجع [] دائماً لهم لأن
      //    userLiveView.targetPassengerId يشير لراكب آخر.
      //    هنا نرسم خطاً مستقيماً من موقع السائق ← وجهة هذا الراكب تحديداً.
      //
      // الخصوصية محفوظة:
      //    stopLatLng هنا هو وجهة هذا الراكب فقط (من dropoffStop/destinationLocation),
      //    وليس وجهة الراكب الأول أو أي راكب آخر.
      //
      // مرحلة الالتقاط (pickup) لا تتأثر:
      //    في pickup، hasBoarded = false ومرحلة الرحلة != 'dropoff'،
      //    لذا هذا الـ fallback لا يُفعَّل إلا إذا كان showLiveMap صحيحاً
      //    (أي السائق متجه لهذا الراكب فعلاً).
      List<LatLng> routePoints = pts;

      // ── [DROPOFF DIRECT ROUTE] مسار حقيقي مباشر للراكب غير المستهدف ─────
      //
      // المشكلة السابقة:
      // الراكب B يحصل على userLivePolylinePoints = [] لأن userLiveView
      // يشير للراكب A. كان الحل القديم يقرأ dropoffFullRoutePoints من
      // Firestore ويقتطعه، لكن هذا يفشل عندما يكون الحقل فارغاً أو قديماً.
      //
      // الحل الجديد:
      // نحسب مسار حقيقي مباشرة: موقع الباص الحالي → محطة هذا الراكب فقط.
      // هذا يضمن دائماً مساراً حقيقياً بصرف النظر عن حالة Firestore.
      //
      // الكاش يمنع استدعاء Google Directions في كل rebuild:
      // يُعاد الحساب فقط عند تغيير محطة الإنزال أو تحرك الباص > ~150م.
      //
      // الخصوصية محفوظة:
      //   - المسار يُحسب من busPos إلى محطة هذا الراكب فقط
      //   - لا تُستخدم مواقع الركاب الآخرين
      //
      // مرحلة الالتقاط (pickup) لا تتأثر:
      //   isInDropoffPhaseAndBoarded = false في pickup → هذا الكود لا يُنفَّذ.
      if (routePoints.length < 2 &&
          ctrl.isInDropoffPhaseAndBoarded &&
          !ctrl.isLiveViewTargetingUser &&
          busPos != null &&
          stopLatLng != null) {
        final currentStopId = ctrl.dropoffStop?.stopId ?? '';

        // هل يمكن استخدام الكاش؟
        // الكاش صالح إذا: لم تتغير المحطة + لم يتحرك الباص كثيراً
        final bool stopChanged = currentStopId != _dropoffRouteCacheStopId;
        final bool busMoved   = _dropoffRouteCacheBusPos == null ||
            _distanceSq(_dropoffRouteCacheBusPos!, busPos) > 2e-6; // ~150م
        final bool cacheValid = !stopChanged &&
            !busMoved &&
            _dropoffRouteCache != null &&
            _dropoffRouteCache!.length >= 2;

        if (cacheValid) {
          // الكاش صالح — نستخدمه مباشرة دون طلب API
          routePoints = _dropoffRouteCache!;
          debugPrint('🔁 [DROPOFF-DIRECT-ROUTE] كاش صالح: ${_dropoffRouteCache!.length} نقطة → $currentStopId');
        } else if (!_isComputingDropoffRoute) {
          // الكاش منتهي أو غير موجود — نطلب مساراً جديداً من Google Directions
          _isComputingDropoffRoute = true;
          debugPrint('🌐 [DROPOFF-DIRECT-ROUTE] جلب مسار جديد: bus → $currentStopId');
          try {
            final pts2 = await _etaService.getGoogleRoutePolylinePoints(
              origin: GeoPoint(busPos.latitude, busPos.longitude),
              orderedStops: [
                GeoPoint(stopLatLng.latitude, stopLatLng.longitude),
              ],
            );
            if (pts2.length >= 2) {
              // حفظ المسار الجديد في الكاش
              _dropoffRouteCache      = pts2;
              _dropoffRouteCacheBusPos = busPos;
              _dropoffRouteCacheStopId = currentStopId;
              routePoints = pts2;
              debugPrint('✅ [DROPOFF-DIRECT-ROUTE] مسار حقيقي (${pts2.length} نقطة) → $currentStopId');
            } else {
              debugPrint('⚠️ [DROPOFF-DIRECT-ROUTE] Google Directions أعاد < 2 نقطة');
            }
          } catch (e) {
            debugPrint('⚠️ [DROPOFF-DIRECT-ROUTE] فشل الطلب: $e');
          } finally {
            _isComputingDropoffRoute = false;
          }
        } else if (_dropoffRouteCache != null && _dropoffRouteCache!.length >= 2) {
          // طلب جارٍ حالياً — نستخدم الكاش القديم مؤقتاً للعرض
          routePoints = _dropoffRouteCache!;
          debugPrint('⏳ [DROPOFF-DIRECT-ROUTE] طلب جارٍ → كاش مؤقت: ${_dropoffRouteCache!.length} نقطة');
        }
        // إذا فشل الكل يكمل إلى الخط المستقيم أدناه
      }


      // Fallback: خط مستقيم إذا لم يتوفر مسار حقيقي (race condition / أول render)
      if (routePoints.length < 2 && busPos != null && stopLatLng != null) {
        routePoints = [busPos, stopLatLng];
        debugPrint('   ⚡ [DROPOFF-FALLBACK] خط مستقيم: موقع السائق → وجهة هذا الراكب (isDropoff=${ctrl.isInDropoffPhaseAndBoarded})');
      } else if (routePoints.length < 2 && ctrl.isInDropoffPhaseAndBoarded) {
        debugPrint('   ⚠️ [DROPOFF-NO-ROUTE] لا يمكن رسم مسار: busPos=$busPos | stopLatLng=$stopLatLng');
      }

      // ══════════════════════════════════════════════════════════════
      // [VALIDATION LOG] — نتيجة Polyline
      // ══════════════════════════════════════════════════════════════
      debugPrint('   ├ routePoints.length   : ${routePoints.length}  ${routePoints.length >= 2 ? "← Polyline ستُرسم ✓" : "← Polyline لن تُرسم ✗ [busPos=$busPos, stopLatLng=$stopLatLng]"}');
      // ══════════════════════════════════════════════════════════════

      if (routePoints.length >= 2) {
        newPolylines.add(Polyline(
          polylineId: const PolylineId('live_route'),
          points    : routePoints,
          color     : const Color(0xFF0F172A),
          width     : 5,
          jointType : JointType.round,
          startCap  : Cap.roundCap,
          endCap    : Cap.roundCap,
        ));
      }
    } else {
      // ══════════════════════════════════════════════════════════════
      // [VALIDATION LOG] — showRoute = false
      // ══════════════════════════════════════════════════════════════
      debugPrint('   ├ showRoute = false → Polyline لن تُرسم أصلاً');
      // ══════════════════════════════════════════════════════════════
    }

    debugPrint('   └ RESULT: markers=${newMarkers.length}, polylines=${newPolylines.length}');
    debugPrint('───────────────────────────────────────────────────────');

    // ── 4) تحريك الكاميرا لتشمل الباص والمحطة معاً ─────────────────────
    //
    // [CAMERA FIX] بدلاً من التركيز على الباص فقط (الذي يُخفي المحطة خارج الشاشة)،
    // نستخدم fitBounds لإظهار كلاهما عند توفرهما.
    //
    // الحالات:
    // A) busPos + stopLatLng متاحان → fitBounds يُظهر كليهما مع padding
    // B) أحدهما فقط متاح          → newLatLng (السلوك الأصلي)
    // C) كلاهما null              → لا تحريك
    if (isMapReady) {
      if (busPos != null && stopLatLng != null) {
        // الحالة A: كلاهما متاح → اضبط الكاميرا لتشمل الاثنين
        final bounds = LatLngBounds(
          southwest: LatLng(
            min(busPos.latitude,  stopLatLng.latitude),
            min(busPos.longitude, stopLatLng.longitude),
          ),
          northeast: LatLng(
            max(busPos.latitude,  stopLatLng.latitude),
            max(busPos.longitude, stopLatLng.longitude),
          ),
        );
        _mapCompleter.future.then(
          (c) => c.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80)),
        );
      } else {
        // الحالة B: نقطة واحدة فقط → السلوك الأصلي
        final single = busPos ?? stopLatLng;
        if (single != null) {
          _mapCompleter.future.then(
            (c) => c.animateCamera(CameraUpdate.newLatLng(single)),
          );
        }
      }
    }

    markers   = newMarkers;
    polylines = newPolylines;
    onMapUpdated();
  }

  // ──────────────────────────────────────────────────────────────────────
  // Animation Helpers
  // ──────────────────────────────────────────────────────────────────────
  void _startAnim({required LatLng from, required LatLng to}) {
    _animStart = from;
    _animEnd   = to;
    _busAnimCtrl..stop()..reset()..forward();
  }

  void _onBusAnimTick() {
    if (_animStart == null || _animEnd == null) return;
    final t = Curves.easeInOut.transform(_busAnimCtrl.value);
    animatedBusLatLng = LatLng(
      _animStart!.latitude  + (_animEnd!.latitude  - _animStart!.latitude)  * t,
      _animStart!.longitude + (_animEnd!.longitude - _animStart!.longitude) * t,
    );

    // ════════════════════════════════════════════════════════════════
    // [إصلاح حاسم]: يجب تحديث Set<Marker> هنا لكي تتحرك الأيقونة!
    // بدون هذا التحديث، كانت الخريطة لا تعكس الحركة لأن markers لم تتغير.
    // ════════════════════════════════════════════════════════════════
    final existing = markers.where((m) => m.markerId == const MarkerId('bus')).toList();
    if (existing.isNotEmpty) {
      final oldMarker = existing.first;
      markers.remove(oldMarker);
      markers.add(oldMarker.copyWith(positionParam: animatedBusLatLng));
    }

    onMapUpdated();
  }

  bool _hasChanged(LatLng a, LatLng b) {
    const eps = 0.000001;
    return (a.latitude  - b.latitude).abs()  > eps ||
           (a.longitude - b.longitude).abs() > eps;
  }

  // ──────────────────────────────────────────────────────────────────────
  // حساب موقع الكاميرا الابتدائي
  // ──────────────────────────────────────────────────────────────────────
  LatLng resolveInitialCameraTarget(UserLiveTripController ctrl) {
    if (animatedBusLatLng != null) return animatedBusLatLng!;
    final geo = ctrl.trip?.currentDriverLocation;
    if (geo != null) return LatLng(geo.latitude, geo.longitude);
    final pickup = ctrl.pickupStop?.location;
    if (pickup != null) return LatLng(pickup.latitude, pickup.longitude);
    // [Production Cleanup]
    // Fixed fallback from Riyadh coordinates to Jeddah (app's service area).
    return const LatLng(21.4858, 39.1925);
  }

  /// مسافة مربعة تقريبية بين نقطتين — كافية للمقارنة النسبية بدون Haversine
  // تُستخدم لتحديد ما إذا تحرك الباص بما يكفي لإبطال كاش المسار
  double _distanceSq(LatLng a, LatLng b) {
    final dlat = a.latitude  - b.latitude;
    final dlng = a.longitude - b.longitude;
    return dlat * dlat + dlng * dlng;
  }

  // ──────────────────────────────────────────────────────────────────────
  // dispose
  // ──────────────────────────────────────────────────────────────────────
  void dispose() {
    _busAnimCtrl.dispose();
  }
}