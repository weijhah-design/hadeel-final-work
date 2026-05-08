// =============================================================
// الملف: trip_completed_dialog.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// Dialog احتفالي يظهر عند إنهاء الرحلة بنجاح.
// مستقل تماماً — يُغلق نفسه عبر Navigator.pop().
// يحتوي على scale animation عند الظهور.
//
// الاستخدام:
// await showDialog(
//   context: context,
//   barrierDismissible: false,
//   builder: (_) => const TripCompletedDialog(),
// );
// =============================================================

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripCompletedDialog extends StatefulWidget {
  const TripCompletedDialog({super.key});

  @override
  State<TripCompletedDialog> createState() => _TripCompletedDialogState();
}

class _TripCompletedDialogState extends State<TripCompletedDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _scaleAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.elasticOut,
    );
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
        decoration: BoxDecoration(
          color: TripLiveColors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 40,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── أيقونة النجاح مع animation ──────────────────
            ScaleTransition(
              scale: _scaleAnim,
              child: Container(
                width: 90,
                height: 90,
                decoration: const BoxDecoration(
                  color: TripLiveColors.navy,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x300F172A),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 44,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // ── العنوان ─────────────────────────────────────
            const Text(
              'تم إنهاء الرحلة بنجاح!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: TripLiveColors.dark,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 10),

            // ── الرسالة ─────────────────────────────────────
            const Text(
              'شكراً يا كابتن على الرحلة 🌟\nرحلة رائعة !! ومميزة',
              style: TextStyle(
                fontSize: 14,
                color: TripLiveColors.mid,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 24),

            // ── badge اكتمال المحطات ─────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: TripLiveColors.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: TripLiveColors.green,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'اكتملت جميع المحطات بنجاح',
                    style: TextStyle(
                      fontSize: 13,
                      color: TripLiveColors.green,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── زر الإغلاق ──────────────────────────────────
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: TripLiveColors.navy,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x400F172A),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Text(
                  'العودة لقائمة الرحلات',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}