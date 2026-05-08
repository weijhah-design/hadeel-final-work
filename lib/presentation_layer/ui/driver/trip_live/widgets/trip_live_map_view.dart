// =============================================================
// الملف: trip_live_map_view.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// عرض خريطة Google مع overlay تحسين المسار.
// مسؤول عن: GoogleMap + مؤشر "تحسين المسار..." فقط.
//
// الاستخدام:
// TripLiveMapView(
//   initialTarget: target,
//   markers: _ctrl.mapService.markers,
//   polylines: _ctrl.mapService.polylines,
//   isOptimizingRoute: _ctrl.isOptimizingRoute,
//   onMapCreated: (controller) { _mapCtrl = controller; ... },
// )
// =============================================================

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripLiveMapView extends StatelessWidget {
  final LatLng initialTarget;
  final Set<Marker> markers;
  final Set<Polyline> polylines;
  final bool isOptimizingRoute;
  final void Function(GoogleMapController) onMapCreated;

  const TripLiveMapView({
    super.key,
    required this.initialTarget,
    required this.markers,
    required this.polylines,
    required this.isOptimizingRoute,
    required this.onMapCreated,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // ── الخريطة الأساسية ─────────────────────────────────
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: initialTarget,
            zoom: 14,
          ),
          onMapCreated: onMapCreated,
          markers: markers,
          polylines: polylines,
          myLocationEnabled: false,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          compassEnabled: false,
        ),

        // ── overlay تحسين المسار ─────────────────────────────
        if (isOptimizingRoute)
          Positioned(
            bottom: 10,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: TripLiveColors.star,
                    ),
                  ),
                  SizedBox(width: 5),
                  Text(
                    'تحسين المسار...',
                    style: TextStyle(
                      fontSize: 10,
                      color: TripLiveColors.star,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}