// استيراد المكتبات اللازمة للواجهة والخطوط والشعار والثيم والخدمات
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../widgets/branding_logo.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'permissions/location_permission_page.dart';
import 'package:flutter_weijhah_app/microservices/shared/onboarding_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// صفحة البداية (الترحيب) التي تظهر للمستخدم أول مرة
class StartPage extends StatelessWidget {
  const StartPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          // خلفية بتدرج لوني كحلي داكن
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF0E2233), // لون كحلي
                Color(0xFF0B1520), // كحلي أغمق
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460), // أقصى عرض للواجهة
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(flex: 3), // مسافة مرنة في الأعلى
                      // ── عرض شعار التطبيق ──
                      Transform.scale(
                        scale: 2.5, // تكبير الشعار بصرياً
                        child: const WeijhahLogo(
                          widthFactor: 1.0,
                        ),
                      ),

                      const Spacer(flex: 3), // مسافة مرنة في الوسط

                      // ── زر "ابدأ" للدخول للتطبيق ──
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
                          onPressed: () async {
                            // حفظ أن المستخدم شاهد صفحة الترحيب
                            final prefs = await SharedPreferences.getInstance();
                            await OnboardingService(prefs).setHasSeenWelcome();
                            
                            if (context.mounted) {
                              // الانتقال لصفحة طلب صلاحيات الموقع
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LocationPermissionPage(),
                                ),
                              );
                            }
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

                      // ── نص الموافقة على سياسة الاستخدام ──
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
                            // نص قابل للضغط يفتح نافذة السياسات
                            TextSpan(
                              text: 'سياسات الاستخدام',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () {
                                  _showPolicyDialog(context); // إظهار نافذة السياسات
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

  // دالة لإظهار نافذة سياسات الاستخدام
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
                // عرض نص السياسات داخل منطقة قابلة للتمرير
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
                // زر لإغلاق النافذة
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
