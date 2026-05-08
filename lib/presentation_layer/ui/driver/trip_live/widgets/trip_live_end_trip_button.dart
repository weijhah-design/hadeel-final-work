// =============================================================
// الملف: trip_live_end_trip_button.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// بطاقة إنهاء الرحلة التي تظهر بعد اكتمال كل محطات الإنزال.
// تعرض: رسالة تأكيد + زر إنهاء الرحلة.
//
// الاستخدام:
// TripLiveEndTripButton(
//   onEndTrip: _onEndTrip,
// )
// =============================================================

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';
import 'trip_live_primary_button.dart';

class TripLiveEndTripButton extends StatelessWidget {
  final VoidCallback onEndTrip;

  const TripLiveEndTripButton({
    super.key,
    required this.onEndTrip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: TripLiveColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TripLiveColors.greenBrd, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: TripLiveColors.green.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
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
                  color: TripLiveColors.green,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تم إنزال جميع الركاب',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: TripLiveColors.dark,
                      ),
                    ),
                    Text(
                      'اضغط لإنهاء الرحلة والعودة للقائمة',
                      style: TextStyle(
                        fontSize: 12,
                        color: TripLiveColors.sub,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── زر الإنهاء ───────────────────────────────────
          TripLivePrimaryButton(
            label: '🏁  إنهاء الرحلة',
            color: TripLiveColors.green,
            shadowColor: const Color(0x4016A34A),
            onTap: onEndTrip,
          ),
        ],
      ),
    );
  }
}