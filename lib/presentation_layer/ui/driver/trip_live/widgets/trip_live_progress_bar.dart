// =============================================================
// الملف: trip_live_progress_bar.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// شريط التقدم المرئي لمراحل الرحلة.
// يحتوي على widget-en منفصلين داخلياً:
//   - PickupProgressBar  → نقاط الالتقاط
//   - DropoffProgressBar → محطات الإنزال
// الصفحة تختار المناسب بناءً على phase.
//
// الاستخدام:
// TripLiveProgressBar(
//   phase: _ctrl.phase,
//   pickupStops: _pickupStops,
//   dropoffStations: _groupedDropoffStations,
//   currentStopId: _ctrl.currentStopId,
//   currentPickupStop: _currentPickupStop,
//   tripStopStates: _ctrl.tripStopStates,
// )
// =============================================================

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/microservices/route_optimization_service/replanning_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/helpers/trip_live_view_helper.dart';
import 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart'
    show TripPassengerStatuses;
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripLiveProgressBar extends StatelessWidget {
  final String phase;
  final List<dynamic> pickupStops;
  final List<Map<String, dynamic>> dropoffStations;
  final String currentStopId;
  final dynamic currentPickupStop;
  final List<ReplanningStopState> tripStopStates;

  const TripLiveProgressBar({
    super.key,
    required this.phase,
    required this.pickupStops,
    required this.dropoffStations,
    required this.currentStopId,
    required this.currentPickupStop,
    required this.tripStopStates,
  });

  @override
  Widget build(BuildContext context) {
    if (phase == 'dropoff') {
      return _DropoffProgressBar(
        stations: dropoffStations,
        currentStopId: currentStopId,
      );
    }

    return _PickupProgressBar(
      stops: pickupStops,
      currentStopId: currentStopId,
      currentPickupStop: currentPickupStop,
      tripStopStates: tripStopStates,
    );
  }
}

// =============================================================
// Pickup Progress Bar
// =============================================================
class _PickupProgressBar extends StatelessWidget {
  final List<dynamic> stops;
  final String currentStopId;
  final dynamic currentPickupStop;
  final List<ReplanningStopState> tripStopStates;

  const _PickupProgressBar({
    required this.stops,
    required this.currentStopId,
    required this.currentPickupStop,
    required this.tripStopStates,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(stops.length, (index) {
              final stop = stops[index];

              final status = TripLiveViewHelper.stateOf(
                    tripStopStates: tripStopStates,
                    passengerId: stop.passengerId,
                    stopType: 'pickup',
                  )?.status ??
                  TripPassengerStatuses.pending;

              final bool isDone = TripLiveViewHelper.isDone(status);
              final bool isBoarded = status == TripPassengerStatuses.boarded;
              final bool isCurrent =
                  stop.stopId == currentStopId || stop == currentPickupStop;

              final Color dotColor = isDone
                  ? (isBoarded ? TripLiveColors.green : TripLiveColors.red)
                  : isCurrent
                      ? TripLiveColors.navy
                      : TripLiveColors.greyDot;

              final double dotSize = isCurrent ? 18 : 12;

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: dotSize,
                        height: dotSize,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                          boxShadow: isCurrent
                              ? [
                                  BoxShadow(
                                    color: TripLiveColors.navy.withOpacity(0.25),
                                    blurRadius: 8,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: isDone
                            ? Icon(
                                isBoarded
                                    ? Icons.check_rounded
                                    : Icons.close_rounded,
                                size: 7,
                                color: Colors.white,
                              )
                            : isCurrent
                                ? Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  )
                                : null,
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 50,
                        child: Text(
                          'محطة ${index + 1}',
                          style: TextStyle(
                            fontSize: 9,
                            color: isCurrent
                                ? TripLiveColors.navy
                                : isDone
                                    ? (isBoarded
                                        ? TripLiveColors.green
                                        : TripLiveColors.red)
                                    : TripLiveColors.greyLight,
                            fontWeight:
                                isCurrent ? FontWeight.w700 : FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                  if (index < stops.length - 1)
                    Container(
                      width: 24,
                      height: 2,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: isDone
                            ? (isBoarded
                                ? TripLiveColors.green
                                : TripLiveColors.red)
                            : TripLiveColors.greyLine,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// Dropoff Progress Bar
// =============================================================
class _DropoffProgressBar extends StatelessWidget {
  final List<Map<String, dynamic>> stations;
  final String currentStopId;

  const _DropoffProgressBar({
    required this.stations,
    required this.currentStopId,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(stations.length, (index) {
              final station = stations[index];
              final bool isDone = station['isDone'] as bool;
              final List<dynamic> stops = station['stops'] as List<dynamic>;

              final bool isCurrent =
                  stops.any((s) => s.stopId == currentStopId) ||
                      (!isDone &&
                          stations
                              .sublist(0, index)
                              .every((s) => s['isDone'] == true));

              final Color dotColor = isDone
                  ? TripLiveColors.green
                  : isCurrent
                      ? TripLiveColors.navy
                      : TripLiveColors.greyDot;

              final double dotSize = isCurrent ? 18 : 12;

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: dotSize,
                        height: dotSize,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                          boxShadow: isCurrent
                              ? [
                                  BoxShadow(
                                    color: TripLiveColors.navy.withOpacity(0.25),
                                    blurRadius: 8,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: isDone
                            ? const Icon(
                                Icons.check,
                                size: 11,
                                color: Colors.white,
                              )
                            : isCurrent
                                ? Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  )
                                : null,
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 50,
                        child: Text(
                          '${stops.length} راكب',
                          style: TextStyle(
                            fontSize: 9,
                            color: isCurrent
                                ? TripLiveColors.navy
                                : isDone
                                    ? TripLiveColors.green
                                    : TripLiveColors.greyLight,
                            fontWeight:
                                isCurrent ? FontWeight.w700 : FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                        ),
                      ),
                    ],
                  ),
                  if (index < stations.length - 1)
                    Container(
                      width: 24,
                      height: 2,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: isDone ? TripLiveColors.green : TripLiveColors.greyLine,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}