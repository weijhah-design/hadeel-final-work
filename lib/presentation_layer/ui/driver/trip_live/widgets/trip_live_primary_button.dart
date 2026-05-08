// =============================================================
// الملف: trip_live_primary_button.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// زر أساسي موحد يُستخدم عبر كل widgets الرحلة الحية.
// يقبل لون + ظل + callback.
//
// الاستخدام:
// TripLivePrimaryButton(
//   label: 'تم الوصول للمحطة',
//   color: TripLiveColors.navy,
//   shadowColor: const Color(0x400F172A),
//   onTap: () => ...,
// )
// =============================================================

import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripLivePrimaryButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color shadowColor;
  final VoidCallback onTap;

  const TripLivePrimaryButton({
    super.key,
    required this.label,
    required this.color,
    required this.shadowColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: shadowColor,
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}