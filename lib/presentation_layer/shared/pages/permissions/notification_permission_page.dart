// استيراد المكتبات للواجهات والثيم والويدجت والصفحة الترحيبية والمتحكم والصلاحيات
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../../ui/auth/pages/welcome_page.dart';
import '../../controllers/permission_controller.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_weijhah_app/microservices/shared/onboarding_service.dart';
import 'package:flutter_weijhah_app/microservices/permission_service/permission_service.dart';

// صفحة طلب صلاحية إرسال التنبيهات (Notifications)
class NotificationPermissionPage extends StatefulWidget {
  const NotificationPermissionPage({super.key});

  @override
  State<NotificationPermissionPage> createState() =>
      _NotificationPermissionPageState();
}

class _NotificationPermissionPageState
    extends State<NotificationPermissionPage> {
  bool _isRequesting = false; // حالة الطلب
  final PermissionController _permissionController = PermissionController(); // متحكم الصلاحيات

  @override
  void initState() {
    super.initState();
    _checkInitialStatus(); // التحقق لو الصلاحية موجودة مسبقاً
  }

  // دالة للتحقق من الصلاحية عند فتح الصفحة
  Future<void> _checkInitialStatus() async {
    final permissions = PermissionService();
    if (await permissions.isNotificationGranted) {
      _goToNextPage(); // لو ممنوحة انتقل للصفحة التالية
    }
  }

  // دالة لطلب صلاحية التنبيهات من نظام التشغيل
  Future<void> _requestNotificationPermission() async {
    if (_isRequesting) return;
    setState(() => _isRequesting = true);

    try {
      // طلب الإذن عبر المتحكم
      await _permissionController.requestPermission(Permission.notification);
    } catch (e) {
      debugPrint('Notification permission error: $e');
    } finally {
      if (mounted) {
        setState(() => _isRequesting = false);
        _goToNextPage(); // الانتقال للصفحة التالية سواء وافق أو لا
      }
    }
  }

  // حفظ الحالة والانتقال لصفحة الترحيب الرئيسية
  Future<void> _goToNextPage() async {
    final prefs = await SharedPreferences.getInstance();
    await OnboardingService(prefs).setHasHandledNotifications();
    
    if (!mounted) return;
    // مسح كل الصفحات السابقة وفتح صفحة الترحيب
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomePage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // أيقونة التنبيهات
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.fieldBg,
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: const Icon(
                        Icons.notifications_active_rounded,
                        size: 56,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 40),
                    // عنوان الصفحة
                    const Text(
                      'الإشعارات',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // شرح أهمية التنبيهات
                    const Text(
                      'السماح بالإشعارات يضمن تنبيهات في الوقت المناسب خلال رحلتك',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 48),
                    // زر "السماح"
                    _isRequesting
                        ? const CircularProgressIndicator()
                        : AppPrimaryButton(
                            text: 'السماح',
                            onPressed: _requestNotificationPermission,
                          ),
                    const SizedBox(height: 16),
                    // زر "لاحقاً"
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: TextButton(
                        onPressed: _isRequesting ? null : _goToNextPage,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textGrey,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'لاحقًا',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
