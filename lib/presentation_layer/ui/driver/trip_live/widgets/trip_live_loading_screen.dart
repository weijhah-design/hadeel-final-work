// =============================================================
// الملف: trip_live_loading_screen.dart
// الطبقة: Presentation Layer / Driver / trip_live / widgets
//
// الهدف:
// شاشة التحميل الأولية للرحلة الحية.
// تعرض رسالة ذكية بناءً على statusMessage القادم من الكنترولر.
// مستقلة تماماً — لا تعتمد على أي state خارجي.
//
// الاستخدام:
// if (_ctrl.isLoading && _ctrl.currentStopId.isEmpty)
//   return TripLiveLoadingScreen(statusMessage: _ctrl.statusMessage);
// =============================================================

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

class TripLiveLoadingScreen extends StatelessWidget {
  final String statusMessage;

  const TripLiveLoadingScreen({
    super.key,
    this.statusMessage = '',
  });

  // ── تحويل statusMessage إلى subtitle مناسب ─────────────────
  String get _subtitle {
    if (statusMessage.contains('توقف') || statusMessage.contains('ترتيب')) {
      return 'جاري ترتيب المحطات بالذكاء الاصطناعي...';
    }
    if (statusMessage.contains('خريطة') || statusMessage.contains('مسار')) {
      return 'جاري رسم المسار على الخريطة...';
    }
    if (statusMessage.contains('ETA') || statusMessage.contains('وصول')) {
      return 'جاري حساب وقت الوصول الذكي...';
    }
    if (statusMessage.contains('موقع') || statusMessage.contains('تتبع')) {
      return 'جاري تحديد موقعك...';
    }
    return 'يتم تحسين المسار وحساب وقت الوصول';
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: TripLiveColors.white,
        body: Container(
          color: TripLiveColors.navy,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'جاري تحميل الرحلة',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    _subtitle,
                    key: ValueKey(_subtitle),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white54,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}