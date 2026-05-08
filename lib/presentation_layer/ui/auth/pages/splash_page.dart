/*
======================================================================
اسم الملف:
splash_page.dart

المسار:
lib/presentation_layer/ui/auth/pages/splash_page.dart
أو حسب مكانك الحالي في المشروع

الطبقة:
Presentation Layer / Splash

الغرض من الصفحة:
هذه الصفحة هي شاشة البداية (Splash Screen) التي تظهر مباشرة عند
فتح التطبيق.

مهمتها:
1) عرض شعار "وجهة" بشكل بصري جذاب
2) تشغيل animation بسيط:
   - Fade
   - Scale
3) الانتظار لبضع ثوانٍ أثناء ظهور الهوية البصرية
4) ثم توجيه المستخدم إلى صفحة الترحيب WelcomePage

ملاحظة:
بناءً على القرار الحالي في المشروع:
- صفحة الترحيب هي أول صفحة تظهر بعد السبلش
- لذلك لا يتم هنا فحص الجلسة أو الأدوار
- الصفحة التالية ستكون WelcomePage مباشرة
======================================================================
*/

import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/shared/widgets/branding_logo.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/welcome_page.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  /*
  ======================================================================
  متحكمات الأنيميشن
  ======================================================================
  _controller      : المتحكم الرئيسي بالأنيميشن
  _fadeAnimation   : مسؤول عن تدرج الظهور
  _scaleAnimation  : مسؤول عن تكبير الشعار بشكل ناعم
  */
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    /*
    ====================================================================
    تهيئة AnimationController
    ====================================================================
    مدة الأنيميشن الأساسية: 1500 ms
    */
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    /*
    ====================================================================
    أنيميشن الظهور التدريجي (Fade)
    ====================================================================
    يبدأ من 0 وينتهي إلى 1
    */
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
      ),
    );

    /*
    ====================================================================
    أنيميشن التكبير التدريجي (Scale)
    ====================================================================
    يبدأ بحجم أصغر قليلاً ثم يصل للحجم الطبيعي
    */
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
      ),
    );

    /*
    ====================================================================
    تشغيل الأنيميشن
    ====================================================================
    */
    _controller.forward();

    /*
    ====================================================================
    الانتقال إلى صفحة الترحيب بعد 3 ثوانٍ
    ====================================================================
    هنا السبلش لا يحدد نوع المستخدم ولا يفحص الجلسة،
    بل يذهب مباشرة إلى WelcomePage حسب القرار الحالي للمشروع.
    */
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const WelcomePage()),
        );
      }
    });
  }

  @override
  void dispose() {
    /*
    ====================================================================
    تحرير AnimationController عند إغلاق الصفحة
    ====================================================================
    */
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF0E2233), // Navy
                Color(0xFF0B1520), // Darker Navy
              ],
            ),
          ),
          child: Stack(
            children: [
              /*
              ============================================================
              الشعار في المنتصف
              ============================================================
              يظهر بأنيميشن:
              - FadeTransition
              - ScaleTransition
              */
              Center(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: ScaleTransition(
                    scale: _scaleAnimation,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Transform.scale(
                        scale: 2.5,
                        child: const WeijhahLogo(
                          isLight: true,
                          widthFactor: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              /*
              ============================================================
              مؤشر تحميل بصري أسفل الشاشة
              ============================================================
              الهدف منه فقط إعطاء إحساس بصري أن التطبيق في طور الدخول
              */
              Positioned(
                bottom: 50,
                left: 0,
                right: 0,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Center(
                    child: SizedBox(
                      width: 40,
                      height: 2,
                      child: LinearProgressIndicator(
                        backgroundColor: Colors.white.withValues(alpha: 0.1),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
