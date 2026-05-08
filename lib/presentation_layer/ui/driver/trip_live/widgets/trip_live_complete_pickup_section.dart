// =============================================================
// الملف: trip_live_complete_pickup_section.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// قسم إنهاء مرحلة الالتقاط.
// يظهر عند اكتمال كل محطات الالتقاط.
// يعرض: ملخص الأرقام (صعد / لم يصعد / إجمالي) + زر الانتقال للإنزال.
//
// الاستخدام:
// TripLiveCompletePickupSection(
//   boardedCount: _boardedCount,
//   noShowCount: _noShowCount,
//   totalPickupCount: _totalPickupCount,
//   onCompletePickup: _onCompletePickup,
// )
// =============================================================

import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';
import 'trip_live_primary_button.dart';

class TripLiveCompletePickupSection extends StatelessWidget {
  final int boardedCount;
  final int noShowCount;
  final int totalPickupCount;
  final VoidCallback onCompletePickup;

  const TripLiveCompletePickupSection({
    super.key,
    required this.boardedCount,
    required this.noShowCount,
    required this.totalPickupCount,
    required this.onCompletePickup,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: TripLiveColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TripLiveColors.greenBrd, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── صف الأيقونة + النص ───────────────────────────
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: TripLiveColors.greenBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: TripLiveColors.green,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'انتهت جميع محطات الالتقاط',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: TripLiveColors.dark,
                      ),
                    ),
                    Text(
                      boardedCount > 0
                          ? 'صعد $boardedCount راكب — اضغط للانتقال لمسار الإنزال'
                          : 'لم يصعد أي راكب',
                      style: const TextStyle(
                        fontSize: 12,
                        color: TripLiveColors.sub,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── ملخص الأرقام ─────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TripLiveColors.blueBrd),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _SummaryItem(
                  label: 'صعد',
                  value: '$boardedCount',
                  color: TripLiveColors.green,
                ),
                Container(width: 1, height: 28, color: TripLiveColors.border),
                _SummaryItem(
                  label: 'لم يصعد',
                  value: '$noShowCount',
                  color: TripLiveColors.red,
                ),
                Container(width: 1, height: 28, color: TripLiveColors.border),
                _SummaryItem(
                  label: 'الإجمالي',
                  value: '$totalPickupCount',
                  color: TripLiveColors.navy,
                ),
              ],
            ),
          ),

          // ── زر الانتقال ──────────────────────────────────
          TripLivePrimaryButton(
            label: 'تم التقاط جميع الركاب 🏁',
            color: TripLiveColors.navy,
            shadowColor: const Color(0x500F172A),
            onTap: onCompletePickup,
          ),
        ],
      ),
    );
  }
}

// =============================================================
// عنصر ملخص صغير — داخلي فقط
// =============================================================
class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: TripLiveColors.sub),
        ),
      ],
    );
  }
}