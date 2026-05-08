/*
======================================================================
اسم الملف: live_trip_map_view.dart

المسار:
lib/presentation_layer/shared/widgets/live_trip_map_view.dart

الطبقة:
Presentation Layer / Shared / Widgets

الهدف:
GoogleMap wrapper موحد يُستخدم من صفحة السائق وصفحة الراكب.

الفرق بين الطرفين:
- السائق : bottomReservedFraction = 0.0  (الخريطة تملأ الشاشة)
            isOptimizingRoute = true/false (يظهر overlay تحسين المسار)
- الراكب : bottomReservedFraction = 0.2  (يترك مساحة للـ DraggableSheet)
            isOptimizingRoute = false دائماً (الراكب لا يحسن المسار)

الاستخدام من السائق:
LiveTripMapView(
  initialTarget      : target,
  markers            : _ctrl.mapService.markers,
  polylines          : _ctrl.mapService.polylines,
  isOptimizingRoute  : _ctrl.isOptimizingRoute,
  onMapCreated       : (c) { _mapCtrl = c; },
)

الاستخدام من الراكب:
LiveTripMapView(
  initialTarget         : initialTarget,
  markers               : _mapCtrl.markers,
  polylines             : _mapCtrl.polylines,
  onMapCreated          : _mapCtrl.onMapCreated,
  bottomReservedFraction: 0.2,
)
======================================================================
*/

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class LiveTripMapView extends StatelessWidget {
  /// موقع الكاميرا الابتدائي
  final LatLng initialTarget;

  /// Markers المرسومة على الخريطة
  final Set<Marker> markers;

  /// Polylines المرسومة على الخريطة
  final Set<Polyline> polylines;

  /// callback عند جاهزية GoogleMapController
  final void Function(GoogleMapController) onMapCreated;

  /// نسبة الشاشة المحجوزة من الأسفل (0.0 = بلا حجز، 0.2 = للـ DraggableSheet)
  /// السائق: 0.0 — الراكب: 0.2
  final double bottomReservedFraction;

  /// هل يجري تحسين المسار الآن؟ — يُظهر overlay صغير في الزاوية
  /// السائق فقط — الراكب يتركه false دائماً
  final bool isOptimizingRoute;

  /// لون مؤشر تحسين المسار
  final Color optimizingIndicatorColor;

  /// callback عند تحريك الكاميرا — اختياري
  /// يُستخدم لكشف الحركة اليدوية وإيقاف Follow Mode (سائق وراكب)
  final void Function(CameraPosition)? onCameraMove;

  const LiveTripMapView({
    super.key,
    required this.initialTarget,
    required this.markers,
    required this.polylines,
    required this.onMapCreated,
    this.bottomReservedFraction = 0.0,
    this.isOptimizingRoute = false,
    this.optimizingIndicatorColor = const Color(0xFFEA580C),
    this.onCameraMove,
  });

  @override
  Widget build(BuildContext context) {
    // حساب المساحة المحجوزة من الأسفل
    // السائق: 0.0 → لا حجز، الراكب: 0.2 → يترك مساحة للـ DraggableSheet
    final double bottomOffset = bottomReservedFraction > 0
        ? MediaQuery.of(context).size.height * bottomReservedFraction
        : 0;

    // GoogleMap — نفس الـ params بين السائق والراكب
    final googleMap = GoogleMap(
      mapType: MapType.normal,
      initialCameraPosition: CameraPosition(
        target: initialTarget,
        zoom: 14,
      ),
      markers               : markers,
      polylines             : polylines,
      onMapCreated          : onMapCreated,
      zoomControlsEnabled   : false,
      myLocationButtonEnabled: false,
      mapToolbarEnabled     : false,
      compassEnabled        : false,
      onCameraMove          : onCameraMove,
    );

    // لو لا يوجد overlay → نرجع GoogleMap مباشرة بدون Stack
    // هذا يحافظ على نفس المنطق الأصلي عند الراكب
    if (!isOptimizingRoute) {
      return Positioned.fill(
        bottom: bottomOffset,
        child: googleMap,
      );
    }

    // لو يوجد overlay (السائق فقط) → نلف بـ Stack
    return Positioned.fill(
      bottom: bottomOffset,
      child: Stack(
        children: [
          googleMap,

          // ── overlay تحسين المسار ─────────────────────────────
          Positioned(
            bottom: 10,
            left  : 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color        : Colors.white.withOpacity(0.95),
                borderRadius : BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width : 10,
                    height: 10,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color      : optimizingIndicatorColor,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'تحسين المسار...',
                    style: TextStyle(
                      fontSize  : 10,
                      color     : optimizingIndicatorColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}