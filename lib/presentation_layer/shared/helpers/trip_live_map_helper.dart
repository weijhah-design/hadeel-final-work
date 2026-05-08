// =============================================================
// الملف: trip_live_map_helper.dart
// الطبقة: Presentation Layer / Driver / trip_live / helpers
//
// الهدف:
// حساب bounds الخريطة وضبط الكاميرا لتظهر الباص + المحطات.
// منفصل عن الصفحة حتى لا تحتوي على geo/map logic.
//
// الاستخدام:
// await TripLiveMapHelper.fitMapToCurrentRoute(
//   mapCtrl: _mapCtrl,
//   phase: _ctrl.phase,
//   driverLatLng: _ctrl.currentDriverVisualLatLng,
//   stops: _ctrl.currentDropoffStops,
// );
// =============================================================

import 'package:google_maps_flutter/google_maps_flutter.dart';

abstract final class TripLiveMapHelper {

  // ============================================================
  // يضبط الكاميرا لتشمل الباص + كل المحطات المرئية
  // ============================================================
  static Future<void> fitMapToCurrentRoute({
    required GoogleMapController? mapCtrl,
    required String phase,
    required LatLng? driverLatLng,
    required List<dynamic> stops,
  }) async {
    if (mapCtrl == null) return;

    final List<LatLng> points = [];

    // أضف موقع الباص
    if (driverLatLng != null) {
      points.add(driverLatLng);
    }

    // أضف مواقع المحطات
    for (final stop in stops) {
      points.add(LatLng(
        stop.location.latitude,
        stop.location.longitude,
      ));
    }

    if (points.isEmpty) return;

    // احسب الـ bounds
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    // إذا كانت كل النقاط متطابقة تقريباً → zoom عادي
    final bool isDegenerate =
        (maxLat - minLat).abs() < 0.00001 ||
        (maxLng - minLng).abs() < 0.00001;

    try {
      if (isDegenerate) {
        await mapCtrl.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: points.first, zoom: 15),
          ),
        );
        return;
      }

      final bounds = LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      );

      await mapCtrl.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 70),
      );
    } catch (_) {
      if (points.isNotEmpty) {
        await mapCtrl.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: points.first, zoom: 14),
          ),
        );
      }
    }
  }

  // ============================================================
  // يحسب موقع الباص المتحرك بين نقطتين بناءً على قيمة t (0.0 → 1.0)
  // يُستخدم في _onBusAnimTick داخل الصفحة
  // ============================================================
  static LatLng interpolatePosition({
    required LatLng from,
    required LatLng to,
    required double t,
  }) {
    return LatLng(
      from.latitude + (to.latitude - from.latitude) * t,
      from.longitude + (to.longitude - from.longitude) * t,
    );
  }
}