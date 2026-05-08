import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/branding_logo.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'permissions/location_permission_page.dart';

class StartPage extends StatelessWidget {
  const StartPage({super.key});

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
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(flex: 3),
                      // ── شعار وجهة الاحترافي ──
                      Transform.scale(
                        scale: 2.5, // Visually zoom in to ignore image padding
                        child: const WeijhahLogo(
                          widthFactor: 1.0, // Layout takes full width
                        ),
                      ),

                      const Spacer(flex: 3),

                      // ── زر ابدأ ──
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.textDark,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LocationPermissionPage(),
                              ),
                            );
                          },
                          child: const Text(
                            'ابدأ',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ── نص سياسة الاستخدام ──
                      RichText(
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                            fontFamily: 'Tajawal',
                            height: 1.5,
                          ),
                          children: [
                            const TextSpan(
                              text: 'بالضغط على "ابدأ" أنت توافق على ',
                            ),
                            TextSpan(
                              text: 'سياسات الاستخدام',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () {
                                  _showPolicyDialog(context);
                                },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),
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

  void _showPolicyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'سياسات الاستخدام',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: SingleChildScrollView(
                    child: Text(
                      '1. الموافقة على الشروط:\nاستخدامك لهذا التطبيق يعني موافقتك الكاملة على الشروط والأحكام.\n\n2. الخصوصية:\nنحن نحترم خصوصيتك ونلتزم بحماية بياناتك الشخصية.\n\n3. الاستخدام المقبول:\nيجب استخدام التطبيق لأغراض مشروعة فقط.\n\n4. المسؤولية:\nالتطبيق وسيط بينك وبين شركات النقل ولا يتحمل مسؤولية تصرفات الطرف الثالث.\n\n5. التحديثات:\nيحق لنا تحديث هذه السياسات في أي وقت.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.8,
                        color: AppColors.textGrey,
                      ),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: AppPrimaryButton(
                    text: 'حسناً',
                    onPressed: () => Navigator.pop(context),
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
