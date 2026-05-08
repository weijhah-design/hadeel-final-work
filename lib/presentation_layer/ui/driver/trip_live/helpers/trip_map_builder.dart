/*
======================================================================
اسم الملف: trip_map_builder.dart

الطبقة: Presentation Layer / Driver / Trip Live / Helpers

الهدف:
بناء وتحديث عناصر الخريطة (markers + polylines) بناءً على
حالة الرحلة الحالية.

المسؤوليات:
1- تحديد المحطات المرئية حسب المرحلة الحالية
2- رسم marker الباص
3- رسم markers المحطات
4- رسم polyline المسار الحالي (كحلي) والقادم (رمادي)
5- مزامنة الهدف الحالي مع المحطات المرئية

مهم:
هذا الملف لا يحفظ في Firestore مباشرة.
يعتمد على TripFirestoreRepository لأي عملية حفظ.

[التعديل في هذه النسخة]
تم إصلاح مشكلة بقاء الراكب الذي أصبح BOARDED داخل visibleStops
في مرحلة pickup.

النتيجة السابقة للمشكلة:
- الراكب يصعد فعليًا
- لكن يبقى أول عنصر مرئي في القائمة
- فيظل current target والكارد السفلي والخريطة أحيانًا على نفس الراكب
- ولا يتصحح الوضع إلا بعد الخروج والدخول

الآن:
- في مرحلة pickup نستبعد كل المحطات التي حالتها منتهية تشغيليًا
  مثل:
  BOARDED / NO_SHOW / CANCELLED
- وبالتالي أول عنصر في visibleStops يصبح هو الراكب التالي الحقيقي

هذا التعديل لا يغير منطق DVRP
ولا يغير منطق ETA
ولا يغير منطق التخزين
بل يصحح فقط "القائمة المرئية الحالية" حسب الواقع التشغيلي.
======================================================================
*/

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color, Offset;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:flutter_weijhah_app/microservices/route_optimization_service/map_service.dart';
import 'package:flutter_weijhah_app/microservices/route_optimization_service/replanning_service.dart';
import 'package:flutter_weijhah_app/microservices/route_optimization_service/route_optimizer_service.dart';
import 'package:flutter_weijhah_app/microservices/eta_service/eta_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/map_marker_painter.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/trip_firestore_repository.dart';
import 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart'
    show TripPassengerStatuses;

class TripMapBuilder extends ChangeNotifier {
  /*
  ======================================================================
  الخدمات والـ repositories
  ======================================================================
  */
  final MapService mapService;
  final EtaService _etaService;
  final TripFirestoreRepository _tripRepository;

  /*
  ======================================================================
  Cache الأيقونات
  ======================================================================
  */
  BitmapDescriptor? _cachedBusIcon;
  BitmapDescriptor? _cachedCurrentStopIcon;
  BitmapDescriptor? _cachedNormalStopIcon;

  /*
  ======================================================================
  المُنشئ Constructor
  ======================================================================
  */
  TripMapBuilder({
    required TripFirestoreRepository tripRepository,
    EtaService? etaService,
    MapService? mapService,
  })  : _tripRepository = tripRepository,
        _etaService = etaService ?? EtaService(),
        mapService = mapService ?? MapService();

  /*
  ======================================================================
  الدالة: ensureMarkerIconsLoaded

  الهدف:
  تحميل أيقونات الماركر مرة واحدة فقط ثم إعادة استخدامها.
  ======================================================================
  */
  Future<void> ensureMarkerIconsLoaded() async {
    _cachedBusIcon ??=
        BitmapDescriptor.fromBytes(await createBusMarkerBytes());

    _cachedCurrentStopIcon ??= BitmapDescriptor.fromBytes(
      await createStopDotBytes(isCurrent: true, isDropoff: false),
    );

    _cachedNormalStopIcon ??= BitmapDescriptor.fromBytes(
      await createStopDotBytes(isCurrent: false, isDropoff: false),
    );
  }

  /*
  ======================================================================
  الدالة: areAllPickupPassengersHandled

  الهدف:
  معرفة هل كل ركاب الالتقاط تم التعامل معهم تشغيليًا أم لا.

  الحالات التي نعتبر فيها الراكب "تم التعامل معه":
  - صعد BOARDED
  - لم يحضر NO_SHOW
  - ألغى CANCELLED
  ======================================================================
  */
  bool areAllPickupPassengersHandled(
    List<ReplanningStopState> tripStopStates,
  ) {
    final pickupStates =
        tripStopStates.where((s) => s.stopType == 'pickup').toList();

    if (pickupStates.isEmpty) return false;

    return pickupStates.every((s) {
      return s.status == TripPassengerStatuses.boarded ||
          s.status == TripPassengerStatuses.noShow ||
          s.status == TripPassengerStatuses.cancelled;
    });
  }

  /*
  ======================================================================
  الدالة: getVisibleStopsForCurrentPhase

  الهدف:
  تحديد القائمة المرئية الحالية حسب phase بشكل صريح.

  مهم:
  - في pickup لا نسمح بإظهار محطات الإنزال قبل الانتقال الرسمي
  - في dropoff نعرض فقط currentDropoffStops

  [التعديل المهم]
  في pickup أصبحنا نمرر tripStopStates إلى _visiblePickupStops
  حتى نستبعد المحطات التي انتهت تشغيليًا.
  ======================================================================
  */
  List<OptimizedStopResult> getVisibleStopsForCurrentPhase({
    required String phase,
    required List<OptimizedStopResult> currentReplannedStops,
    required List<OptimizedStopResult> optimizedStops,
    required List<OptimizedStopResult> currentDropoffStops,
    required List<ReplanningStopState> tripStopStates,
  }) {
    if (phase == 'dropoff') {
      return currentDropoffStops
          .where((s) => s.stopType == 'dropoff')
          .toList();
    }

    final pickupStops = _visiblePickupStops(
      currentReplannedStops: currentReplannedStops,
      optimizedStops: optimizedStops,
      tripStopStates: tripStopStates,
    );

    if (pickupStops.isEmpty &&
        areAllPickupPassengersHandled(tripStopStates) &&
        currentDropoffStops.isEmpty) {
      return [];
    }

    return pickupStops;
  }

  /*
  ======================================================================
  الدالة: syncCurrentTargetFromVisibleStops

  الهدف:
  مزامنة الهدف الحالي مع أول محطة مرئية.

  الإرجاع:
  Map يحتوي:
  - currentStopId
  - currentStopLabel
  - currentStopLatLng
  - currentStopData
  ======================================================================
  */
  Map<String, dynamic>? syncCurrentTargetFromVisibleStops({
    required List<OptimizedStopResult> visibleStops,
  }) {
    if (visibleStops.isEmpty) return null;

    final firstStop = visibleStops.first;

    return {
      'stopId': firstStop.stopId,
      'label': firstStop.label,
      'passengerId': firstStop.passengerId,
      'stopType': firstStop.stopType,
      'latLng': LatLng(
        firstStop.location.latitude,
        firstStop.location.longitude,
      ),
      'geoPoint': GeoPoint(
        firstStop.location.latitude,
        firstStop.location.longitude,
      ),
    };
  }

  /*
  ======================================================================
  الدالة: buildRouteOnMap

  الهدف:
  إعادة بناء markers + polylines بناءً على المسار الحالي.

  ما الذي يحدث هنا؟
  1- تنظيف الخريطة
  2- رسم الباص
  3- رسم المحطات المرئية
  4- رسم المسار الحالي نحو الهدف الحالي
  5- رسم المسار القادم لبقية المحطات
  6- حفظ live route الخاص بالهدف الحالي ليستخدمه الراكب
  ======================================================================
  */
  Future<void> buildRouteOnMap({
    required String tripId,
    required String phase,
    required int planVersion,
    required String currentStopId,
    required int currentStopEtaSeconds,
    required List<OptimizedStopResult> visibleStops,
    required LatLng? busPosition,
    required bool allPickupHandled,
    required List<OptimizedStopResult> currentDropoffStops,
  }) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ buildRouteOnMap: tripId فارغ');
      return;
    }

    mapService.clearMap();
    await ensureMarkerIconsLoaded();

    final bool shouldShowBusOnly = phase == 'pickup' &&
        visibleStops.isEmpty &&
        allPickupHandled &&
        currentDropoffStops.isEmpty;

    // ── إضافة marker الباص ────────────────────────────────────────────
    if (busPosition != null) {
      mapService.markers.add(
        Marker(
          markerId: const MarkerId('driver_bus'),
          position: busPosition,
          icon: _cachedBusIcon ?? BitmapDescriptor.defaultMarker,
          anchor: const Offset(0.5, 0.5),
          zIndex: 10,
        ),
      );
    }

    // حالة انتقالية:
    // لا توجد محطات مرئية الآن، لكن نريد إبقاء الباص فقط ظاهرًا
    if (shouldShowBusOnly) {
      notifyListeners();
      return;
    }

    final List<GeoPoint> orderedGeoStops = [];

    // ── رسم markers المحطات ───────────────────────────────────────────
    for (int i = 0; i < visibleStops.length; i++) {
      final stop = visibleStops[i];
      final LatLng stopLatLng = LatLng(
        stop.location.latitude,
        stop.location.longitude,
      );

      orderedGeoStops.add(
        GeoPoint(stop.location.latitude, stop.location.longitude),
      );

      final bool isCurrentStop = stop.stopId == currentStopId;

      mapService.markers.add(
        Marker(
          markerId: MarkerId(stop.stopId),
          position: stopLatLng,
          icon: isCurrentStop
              ? (_cachedCurrentStopIcon ?? BitmapDescriptor.defaultMarker)
              : (_cachedNormalStopIcon ?? BitmapDescriptor.defaultMarker),
          anchor: const Offset(0.5, 0.5),
          infoWindow: InfoWindow(title: stop.label),
        ),
      );
    }

    // ── رسم polyline الحالي والقادم ──────────────────────────────────
    if (busPosition != null && orderedGeoStops.isNotEmpty) {
      final int currentIdx =
          visibleStops.indexWhere((s) => s.stopId == currentStopId);

      // إذا لم نجد currentStopId في visibleStops نعتبر أول محطة هي الحالية
      final int splitIdx = currentIdx >= 0 ? currentIdx : 0;

      final GeoPoint activeTarget = orderedGeoStops[splitIdx];
      final List<GeoPoint> activeStops = [activeTarget];

      final List<GeoPoint> upcomingStops = splitIdx + 1 < orderedGeoStops.length
          ? orderedGeoStops.sublist(splitIdx + 1)
          : [];

      try {
        // ==============================================================
        // 1) رسم المسار الحالي نحو الهدف الحالي (كحلي)
        // ==============================================================
        final List<LatLng> activePoints =
            await _etaService.getGoogleRoutePolylinePoints(
          origin: GeoPoint(busPosition.latitude, busPosition.longitude),
          orderedStops: activeStops,
        );

        if (activePoints.isNotEmpty) {
          mapService.polylines.add(
            Polyline(
              polylineId: const PolylineId('route_active'),
              points: activePoints,
              color: const Color(0xFF0F172A),
              width: 5,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
              jointType: JointType.round,
            ),
          );

          // حفظ live route الخاص بالهدف الحالي ليستفيد منه الراكب الحالي
          try {
            await _tripRepository.saveCurrentTargetLiveRoute(
              tripId: tripId,
              phase: phase,
              planVersion: planVersion,
              targetPassengerId: visibleStops[splitIdx].passengerId,
              targetStopId: visibleStops[splitIdx].stopId,
              etaSeconds: currentStopEtaSeconds,
              polylinePoints: activePoints,
            );
          } catch (e) {
            debugPrint('⚠️ فشل حفظ live route الحالي: $e');
          }
        }

        // ==============================================================
        // 2) رسم المسار القادم للمحطات اللاحقة (رمادي متقطع)
        // ==============================================================

        // نُعلن upcomingPoints هنا (خارج الـ if) حتى نستطيع الوصول إليها
        // لاحقاً لحفظ المسار الكامل للإنزال (activePoints + upcomingPoints)
        List<LatLng> upcomingPoints = [];
        if (upcomingStops.isNotEmpty) {
          final LatLng upcomingOrigin = LatLng(
            activeTarget.latitude,
            activeTarget.longitude,
          );

          upcomingPoints =
              await _etaService.getGoogleRoutePolylinePoints(
            origin: GeoPoint(
              upcomingOrigin.latitude,
              upcomingOrigin.longitude,
            ),
            orderedStops: upcomingStops,
          );

          if (upcomingPoints.isNotEmpty) {
            mapService.polylines.add(
              Polyline(
                polylineId: const PolylineId('route_upcoming'),
                points: upcomingPoints,
                color: const Color(0xFF94A3B8),
                width: 3,
                startCap: Cap.roundCap,
                endCap: Cap.roundCap,
                jointType: JointType.round,
                patterns: [PatternItem.dash(10), PatternItem.gap(6)],
              ),
            );
          }
        }

        // ── [DROPOFF FIX] حفظ المسار الكامل للإنزال ─────────────────
        //
        // لماذا نحفظ هذا المسار؟
        // userLiveView يحتوي فقط على: bus → الراكب المستهدف (A).
        // الركاب الآخرون (B, C...) لن يروا مساراً حقيقياً بدون هذا الحقل.
        //
        // المسار الكامل = activePoints + upcomingPoints:
        //   bus → stop A → stop B → stop C → ...
        // يقرأه كل راكب ويقتطعه عند محطته الخاصة (في tracking_map_controller).
        //
        // مهم:
        // - مُقيَّد تماماً بـ phase == 'dropoff' لا يعمل في pickup
        // - لا يُغيِّر ترتيب المحطات أو منطق السائق أو activePoints
        // - saveCurrentTargetLiveRoute لم يُمس
        // [DROPOFF-FULL-ROUTE-SAVE-ATTEMPT] تسجيل قبل الحفظ للتحقق من القيم
        debugPrint(
          '💾 [DROPOFF-FULL-ROUTE-SAVE-ATTEMPT] phase=$phase | active=${activePoints.length} | upcoming=${upcomingPoints.length}',
        );

        if (phase == 'dropoff' && activePoints.isNotEmpty) {
          final List<LatLng> fullDropoffRoute = [
            ...activePoints,
            ...upcomingPoints,
          ];
          try {
            await _tripRepository.saveDropoffFullRoute(
              tripId: tripId,
              polylinePoints: fullDropoffRoute,
            );
            // [DROPOFF-FULL-ROUTE-SAVED] تأكيد نجاح الحفظ
            debugPrint(
              '✅ [DROPOFF-FULL-ROUTE-SAVED] count=${fullDropoffRoute.length} → Firestore',
            );
          } catch (e) {
            debugPrint('⚠️ فشل حفظ المسار الكامل للإنزال: $e');
          }
        } else {
          // [DROPOFF-FULL-ROUTE-SAVE-SKIPPED] يُظهر لماذا تم تخطي الحفظ
          debugPrint(
            '⏭️ [DROPOFF-FULL-ROUTE-SAVE-SKIPPED] phase=$phase | activeEmpty=${activePoints.isEmpty}',
          );
        }

      } catch (e) {
        // ==============================================================
        // Fallback:
        // إذا فشل Google Directions نرسم خطوطًا مستقيمة بدلًا من كسر الخريطة
        // ==============================================================
        debugPrint('⚠️ fallback route بسبب فشل Directions: $e');

        final activeLatLng =
            LatLng(activeTarget.latitude, activeTarget.longitude);

        final fallbackActivePoints = [busPosition, activeLatLng];

        mapService.polylines.add(
          Polyline(
            polylineId: const PolylineId('route_active_fallback'),
            points: fallbackActivePoints,
            color: const Color(0xFF0F172A),
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        );

        try {
          await _tripRepository.saveCurrentTargetLiveRoute(
            tripId: tripId,
            phase: phase,
            planVersion: planVersion,
            targetPassengerId: visibleStops[splitIdx].passengerId,
            targetStopId: visibleStops[splitIdx].stopId,
            etaSeconds: currentStopEtaSeconds,
            polylinePoints: fallbackActivePoints,
          );
        } catch (e) {
          debugPrint('⚠️ فشل حفظ fallback live route: $e');
        }

        if (upcomingStops.isNotEmpty) {
          final List<LatLng> upcomingFallback = [activeLatLng];

          for (final geo in upcomingStops) {
            upcomingFallback.add(
              LatLng(geo.latitude, geo.longitude),
            );
          }

          mapService.polylines.add(
            Polyline(
              polylineId: const PolylineId('route_upcoming_fallback'),
              points: upcomingFallback,
              color: const Color(0xFF94A3B8),
              width: 3,
              patterns: [PatternItem.dash(10), PatternItem.gap(6)],
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
            ),
          );
        }
      }
    }

    notifyListeners();
  }

  /*
  ======================================================================
  الدالة: updateBusMarkerPosition

  الهدف:
  تحديث موقع marker الباص فقط بدون إعادة رسم كل الخريطة.

  هذه الدالة تستخدمها الصفحة عند تحريك الباص بسلاسة
  عبر interpolation بين موقعين.
  ======================================================================
  */
  void updateBusMarkerPosition(LatLng interpolatedLatLng) {
    final existing = mapService.markers
        .where((m) => m.markerId == const MarkerId('driver_bus'))
        .toList();

    final newMarker = Marker(
      markerId: const MarkerId('driver_bus'),
      position: interpolatedLatLng,
      icon: existing.isNotEmpty
          ? existing.first.icon
          : (_cachedBusIcon ?? BitmapDescriptor.defaultMarker),
      anchor: const Offset(0.5, 0.5),
      zIndex: 10,
    );

    if (existing.isNotEmpty) {
      mapService.markers.remove(existing.first);
    }

    mapService.markers.add(newMarker);
    notifyListeners();
  }

  /*
  ======================================================================
  Private Helpers
  ======================================================================
  */

  /// هل حالة pickup منتهية تشغيليًا؟
  ///
  /// نعتبر الحالات التالية منتهية:
  /// - BOARDED
  /// - NO_SHOW
  /// - CANCELLED
  ///
  /// ولا نستبعد ARRIVED لأنه ما زال الراكب الحالي الفعلي.
  bool _isPickupHandledStatus(String status) {
    return status == TripPassengerStatuses.boarded ||
        status == TripPassengerStatuses.noShow ||
        status == TripPassengerStatuses.cancelled;
  }

  /// في مرحلة pickup:
  /// إذا وُجد currentReplannedStops نستخدمه
  /// وإلا نرجع إلى optimizedStops الأساسي
  ///
  /// [التعديل المهم]
  /// أصبحنا نستبعد أي محطة pickup حالتها التشغيلية منتهية،
  /// حتى لا تبقى ظاهرة كهدف حالي بعد صعود الراكب أو إلغائه أو غيابه.
  List<OptimizedStopResult> _visiblePickupStops({
    required List<OptimizedStopResult> currentReplannedStops,
    required List<OptimizedStopResult> optimizedStops,
    required List<ReplanningStopState> tripStopStates,
  }) {
    final List<OptimizedStopResult> source = currentReplannedStops.isNotEmpty
        ? currentReplannedStops.where((s) => s.stopType == 'pickup').toList()
        : optimizedStops.where((s) => s.stopType == 'pickup').toList();

    return source.where((stop) {
      final ReplanningStopState? stopState = _findPickupState(
        tripStopStates: tripStopStates,
        passengerId: stop.passengerId,
      );

      // إذا لم نجد حالة تشغيلية نسمح بظهور المحطة احتياطًا
      if (stopState == null) return true;

      return !_isPickupHandledStatus(stopState.status);
    }).toList();
  }

  /// إيجاد حالة pickup الخاصة براكب معين من tripStopStates
  ReplanningStopState? _findPickupState({
    required List<ReplanningStopState> tripStopStates,
    required String passengerId,
  }) {
    try {
      return tripStopStates.firstWhere(
        (s) => s.passengerId == passengerId && s.stopType == 'pickup',
      );
    } catch (_) {
      return null;
    }
  }
}