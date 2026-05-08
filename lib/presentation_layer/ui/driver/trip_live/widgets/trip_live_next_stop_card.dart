// =============================================================
// الملف: trip_live_next_stop_card.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// بطاقة المحطة التالية في مرحلة الالتقاط.
// تظهر بشفافية 0.7 كإشارة بصرية أنها "قادمة لاحقاً".
//
// الاستخدام:
// TripLiveNextStopCard(
//   passengerInitial: _initialFromPassenger(nextStop.passengerId),
//   stopLabel: _arabicLabel(nextStop),
// )
// =============================================================

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripLiveNextStopCard extends StatelessWidget {
  final String passengerInitial;
  final String stopLabel;

  const TripLiveNextStopCard({
    super.key,
    required this.passengerInitial,
    required this.stopLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.7,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: TripLiveColors.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: TripLiveColors.border),
        ),
        child: Row(
          children: [
            // ── Avatar ──────────────────────────────────────
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: TripLiveColors.navy,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                passengerInitial,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),

            const SizedBox(width: 12),

            // ── label + اسم المحطة ───────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'المحطة التالية',
                    style: TextStyle(
                      color: TripLiveColors.sub,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stopLabel,
                    style: const TextStyle(
                      color: TripLiveColors.navy,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            // ── سهم ─────────────────────────────────────────
            const Icon(
              Icons.arrow_back_ios_rounded,
              color: TripLiveColors.greyDot,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}