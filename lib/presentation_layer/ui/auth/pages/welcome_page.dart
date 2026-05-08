import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/branding_logo.dart';
import 'phone_entry_page.dart';
import 'login_page.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: DarkGradientBackground(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      WhiteCard(
                        padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
                        child: Column(
                          children: [
                            // ── شعار وجهة الاحترافي ──
                            const WeijhahLogo(widthFactor: 0.75),

                            const SizedBox(height: 20),

                            // ── مرحبا بك ──
                            const Text(
                              'مرحبا بك في وجهة',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textDark,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              'الرجاء اختيار الخيار المناسب',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.black.withValues(alpha: 0.55),
                                fontWeight: FontWeight.w500,
                              ),
                            ),

                            const SizedBox(height: 28),

                            // ── زر إنشاء حساب ──
                            AppPrimaryButton(
                              text: 'إنشاء حساب',
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const PhoneEntryPage(),
                                  ),
                                );
                              },
                            ),

                            const SizedBox(height: 12),

                            // ── زر تسجيل الدخول ──
                            AppOutlinedButton(
                              text: 'تسجيل الدخول',
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const LoginPage(),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
