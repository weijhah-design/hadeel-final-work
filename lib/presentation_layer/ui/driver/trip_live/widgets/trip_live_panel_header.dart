// =============================================================
// الملف: trip_live_panel_header.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// عنوان البانيل السفلي مع عداد المحطات (x / total).
// يعرض: عنوان المرحلة + subtitle + badge العداد.
//
// الاستخدام:
// TripLivePanelHeader(
//   phase: _ctrl.phase,
//   totalPickupCount: _totalPickupCount,
//   boardedCount: _boardedCount,
//   noShowCount: _noShowCount,
// )
// =============================================================

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripLivePanelHeader extends StatelessWidget {
  final String phase;
  final int totalPickupCount;
  final int boardedCount;
  final int noShowCount;

  const TripLivePanelHeader({
    super.key,
    required this.phase,
    required this.totalPickupCount,
    required this.boardedCount,
    required this.noShowCount,
  });

  @override
  Widget build(BuildContext context) {
    final int total = totalPickupCount;
    final int done = boardedCount + noShowCount;
    final int stepNumber =
        total == 0 ? 0 : (done >= total ? total : done + 1);

    return Row(
      children: [
        // ── العنوان + subtitle ───────────────────────────────
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              phase == 'pickup' ? 'نقاط الالتقاط' : 'نقاط الإنزال',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: TripLiveColors.navy,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'تابع تقدم محطة بمحطة',
              style: TextStyle(fontSize: 11, color: TripLiveColors.sub),
            ),
          ],
        ),

        const Spacer(),

        // ── badge العداد ─────────────────────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: TripLiveColors.navy,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Text(
                '$stepNumber',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                ' / $total',
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}