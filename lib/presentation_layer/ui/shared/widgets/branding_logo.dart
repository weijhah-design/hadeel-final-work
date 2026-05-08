import 'package:flutter/material.dart';

/// ويدجت الشعار الاحترافي - نسخة مستقرة ومتزنة
/// تم تبسيط الكود لضمان ظهور الشعار كاملاً بدون أي قص (Clipping) أو تشويه
class WeijhahLogo extends StatelessWidget {
  final bool isLight;

  /// نسبة العرض من الشاشة (0.50 تعني 50% من العرض)
  final double widthFactor;

  const WeijhahLogo({
    super.key,
    this.isLight = false,
    this.widthFactor = 0.50, // الحجم الافتراضي الاحترافي (50%)
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        double baseWidth = constraints.maxWidth;
        // Fallback to media query if infinite (e.g. unconstrained scroll view)
        if (baseWidth == double.infinity) {
          baseWidth = MediaQuery.of(context).size.width;
        }

        final targetWidth = baseWidth * widthFactor;

        return Center(
          child: SizedBox(
            width: targetWidth,
            child: Image.asset(
              'assets/images/logo.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(
                  Icons.broken_image,
                  size: 60,
                  color: Colors.red,
                );
              },
            ),
          ),
        );
      },
    );
  }
}
