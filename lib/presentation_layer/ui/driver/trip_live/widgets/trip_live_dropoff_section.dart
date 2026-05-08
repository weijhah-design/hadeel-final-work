// =============================================================
// الملف: trip_live_dropoff_section.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// قائمة محطات الإنزال الكاملة مع timeline مرئي.
// تعرض: header المسار + كل محطة مع ركابها + زر الوصول.
//
// الاستخدام:
// TripLiveDropoffSection(
//   stations: _groupedDropoffStations,
//   totalPassengers: _dropoffStops.length,
//   currentStopId: _ctrl.currentStopId,
//   getPassengerName: _passengerName,
//   getPassengerInitial: _initialFromPassenger,
//   getStopLabel: _arabicLabel,
//   onStationArrived: _onDropoffStationArrived,
// )
// =============================================================

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripLiveDropoffSection extends StatelessWidget {
  final List<Map<String, dynamic>> stations;
  final int totalPassengers;
  final String currentStopId;
  final String Function(String passengerId) getPassengerName;
  final String Function(String passengerId) getPassengerInitial;
  final String Function(dynamic stop) getStopLabel;
  final Future<void> Function(List<dynamic> stops) onStationArrived;

  const TripLiveDropoffSection({
    super.key,
    required this.stations,
    required this.totalPassengers,
    required this.currentStopId,
    required this.getPassengerName,
    required this.getPassengerInitial,
    required this.getStopLabel,
    required this.onStationArrived,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header المسار ────────────────────────────────────
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: TripLiveColors.navy,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.flag_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مسار الإنزال',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: TripLiveColors.navy,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  '${stations.length} محطة  ·  $totalPassengers راكب',
                  style: const TextStyle(
                    fontSize: 11,
                    color: TripLiveColors.sub,
                  ),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 12),

        // ── قائمة المحطات ────────────────────────────────────
        ...stations.asMap().entries.map((entry) {
          final int index = entry.key;
          final Map<String, dynamic> station = entry.value;
          final String label = station['label'] as String;
          final List<dynamic> stops = station['stops'] as List<dynamic>;
          final bool isDone = station['isDone'] as bool;
          final bool isLast = index == stations.length - 1;

          final bool isCurrent =
              stops.any((s) => s.stopId == currentStopId) ||
                  (!isDone &&
                      stations
                          .sublist(0, index)
                          .every((s) => s['isDone'] == true));

          return _DropoffStationItem(
            index: index,
            label: label,
            stops: stops,
            isDone: isDone,
            isLast: isLast,
            isCurrent: isCurrent,
            getPassengerName: getPassengerName,
            getPassengerInitial: getPassengerInitial,
            getStopLabel: getStopLabel,
            onArrived: () => onStationArrived(stops),
          );
        }),
      ],
    );
  }
}

// =============================================================
// محطة إنزال واحدة مع timeline
// =============================================================
class _DropoffStationItem extends StatelessWidget {
  final int index;
  final String label;
  final List<dynamic> stops;
  final bool isDone;
  final bool isLast;
  final bool isCurrent;
  final String Function(String passengerId) getPassengerName;
  final String Function(String passengerId) getPassengerInitial;
  final String Function(dynamic stop) getStopLabel;
  final VoidCallback onArrived;

  const _DropoffStationItem({
    required this.index,
    required this.label,
    required this.stops,
    required this.isDone,
    required this.isLast,
    required this.isCurrent,
    required this.getPassengerName,
    required this.getPassengerInitial,
    required this.getStopLabel,
    required this.onArrived,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Timeline ────────────────────────────────────────
          SizedBox(
            width: 36,
            child: Column(
              children: [
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: isCurrent ? 32 : 26,
                  height: isCurrent ? 32 : 26,
                  decoration: BoxDecoration(
                    color: isDone
                        ? TripLiveColors.green
                        : isCurrent
                            ? TripLiveColors.navy
                            : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: TripLiveColors.navy.withOpacity(0.25),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: isDone
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        )
                      : Text(
                          '${index + 1}',
                          style: TextStyle(
                            color: isCurrent
                                ? Colors.white
                                : TripLiveColors.sub,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: isDone
                            ? TripLiveColors.green
                            : TripLiveColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // ── بطاقة المحطة ─────────────────────────────────
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: TripLiveColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDone
                      ? TripLiveColors.green.withOpacity(0.3)
                      : isCurrent
                          ? TripLiveColors.navy.withOpacity(0.25)
                          : TripLiveColors.border,
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x08000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── صف المعلومات ──────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isDone
                                ? TripLiveColors.greenBg
                                : isCurrent
                                    ? TripLiveColors.navy
                                    : TripLiveColors.bg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isDone
                                ? Icons.check_circle_rounded
                                : Icons.location_on_rounded,
                            size: 16,
                            color: isDone
                                ? TripLiveColors.green
                                : isCurrent
                                    ? Colors.white
                                    : TripLiveColors.greyDot,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                RegExp(r'[\u0600-\u06FF]').hasMatch(label)
                                    ? label
                                    : getStopLabel(stops.first),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: isDone
                                      ? TripLiveColors.green
                                      : TripLiveColors.dark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                stops
                                    .map((s) =>
                                        getPassengerName(s.passengerId as String))
                                    .join(' · '),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TripLiveColors.sub,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDone
                                ? TripLiveColors.green
                                : isCurrent
                                    ? TripLiveColors.navy
                                    : TripLiveColors.bg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            isDone ? '✓ تم' : '${stops.length} راكب',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isDone
                                  ? Colors.white
                                  : isCurrent
                                      ? Colors.white
                                      : TripLiveColors.sub,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── avatars الركاب (إذا أكثر من راكب) ───────
                  if (stops.length > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                      child: Row(
                        children: stops.map<Widget>((stop) {
                          return Container(
                            width: 28,
                            height: 28,
                            margin: const EdgeInsets.only(left: 4),
                            decoration: BoxDecoration(
                              color: TripLiveColors.navy,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: TripLiveColors.white,
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              getPassengerInitial(stop.passengerId as String),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                  // ── زر الوصول (للمحطة الحالية فقط) ──────────
                  if (isCurrent && !isDone)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: GestureDetector(
                        onTap: onArrived,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: TripLiveColors.green,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x3316A34A),
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'تم الوصول — إنزال الركاب ✓',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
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