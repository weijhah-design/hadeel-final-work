/*
======================================================================
اسم الملف: live_trip_action_button.dart

المسار:
lib/presentation_layer/shared/widgets/live_trip_action_button.dart

الطبقة:
Presentation Layer / Shared / Widgets

الهدف:
زر أساسي موحد يُستخدم من صفحة السائق وصفحة الراكب.

يجمع ميزات الطرفين:
- لون متغير          ← من TripLivePrimaryButton
- ظل متغير           ← من TripLivePrimaryButton
- حالة loading       ← من PassengerCancelButton
- حالة disabled      ← من PassengerCancelButton (onTap = null)
- ارتفاع ثابت        ← من PassengerCancelButton

الاستخدام من السائق (بديل TripLivePrimaryButton):
LiveTripActionButton(
  label      : 'تم الوصول للمحطة',
  color      : TripLiveColors.navy,
  shadowColor: const Color(0x400F172A),
  onTap      : () => ...,
)

الاستخدام من الراكب (بديل PassengerCancelButton):
LiveTripActionButton(
  label    : 'إلغاء الحجز',
  color    : const Color(0xFFC62828),
  isLoading: ctrl.isCancelling,
  onTap    : ctrl.isCancelling ? null : _onCancelTap,
)

ما لا يتغير:
- السائق لا يمرر isLoading → false افتراضياً
- الراكب لا يمرر shadowColor → شفاف افتراضياً
======================================================================
*/

import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class LiveTripActionButton extends StatelessWidget {
  /// النص الظاهر على الزر
  final String label;

  /// لون خلفية الزر
  final Color color;

  /// لون الظل — شفاف افتراضياً (الراكب لا يحتاجه)
  final Color shadowColor;

  /// هل يجري تنفيذ عملية الآن؟ — يُظهر spinner بدل النص
  final bool isLoading;

  /// callback عند الضغط — null = معطّل
  final VoidCallback? onTap;

  const LiveTripActionButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    this.shadowColor = Colors.transparent,
    this.isLoading   = false,
  });

  @override
  Widget build(BuildContext context) {
    // هل الزر معطّل؟ (loading أو onTap = null)
    final bool disabled = isLoading || onTap == null;

    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          // لون خافت عند التعطيل
          color: disabled
              ? color.withOpacity(0.55)
              : color,
          borderRadius: BorderRadius.circular(15),
          boxShadow: disabled || shadowColor == Colors.transparent
              ? []
              : [
                  BoxShadow(
                    color     : shadowColor,
                    blurRadius: 18,
                    offset    : const Offset(0, 6),
                  ),
                ],
        ),
        child: isLoading
            // ── حالة التحميل ────────────────────────────────
            ? const SizedBox(
                width : 22,
                height: 22,
                child : CircularProgressIndicator(
                  color      : Colors.white,
                  strokeWidth: 2,
                ),
              )
            // ── النص الاعتيادي ───────────────────────────────
            : Text(
                label,
                style: const TextStyle(
                  color     : Colors.white,
                  fontSize  : 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}