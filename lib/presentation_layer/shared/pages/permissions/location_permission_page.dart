// استيراد المكتبات اللازمة للواجهة وتحديد الموقع والثيم والويدجت والخدمات
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import 'notification_permission_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_weijhah_app/microservices/shared/onboarding_service.dart';
import 'package:flutter_weijhah_app/microservices/permission_service/permission_service.dart';

// صفحة طلب صلاحية الوصول للموقع الجغرافي
class LocationPermissionPage extends StatefulWidget {
  const LocationPermissionPage({super.key});

  @override
  State<LocationPermissionPage> createState() => _LocationPermissionPageState();
}

class _LocationPermissionPageState extends State<LocationPermissionPage> {
  bool _isRequesting = false; // حالة طلب الصلاحية حالياً
  bool? _deniedForever; // هل الصلاحية مرفوضة بشكل دائم من إعدادات النظام؟

  @override
  void initState() {
    super.initState();
    _checkInitialStatus(); // التحقق من حالة الصلاحية عند فتح الصفحة
  }

  // دالة للتحقق الأولي لو كانت الصلاحية ممنوحة مسبقاً
  Future<void> _checkInitialStatus() async {
    final permissions = PermissionService();
    if (await permissions.isLocationGranted) {
      _goToNotifications(); // لو ممنوحة، انتقل للصفحة التالية مباشرة
    }
  }

  // دالة لطلب الصلاحية من المستخدم
  Future<void> _requestLocationPermission() async {
    if (_isRequesting) return; // منع تكرار الطلب
    setState(() => _isRequesting = true);

    try {
      // فحص الحالة الحالية للصلاحية
      LocationPermission status = await Geolocator.checkPermission();

      // لو مرفوضة نهائياً، أظهر واجهة توجيه للإعدادات
      if (status == LocationPermission.deniedForever) {
        setState(() {
          _deniedForever = true;
          _isRequesting = false;
        });
        return;
      }

      // إظهار نافذة النظام لطلب الصلاحية
      status = await Geolocator.requestPermission();

      if (!mounted) return;

      // التعامل مع النتيجة
      if (status == LocationPermission.whileInUse ||
          status == LocationPermission.always) {
        // تم المنح بنجاح
        _goToNotifications();
      } else if (status == LocationPermission.deniedForever) {
        // تم الرفض النهائي
        setState(() {
          _deniedForever = true;
          _isRequesting = false;
        });
      } else {
        // تم الرفض العادي (ممكن يطلب مرة ثانية)
        setState(() {
          _deniedForever = false;
          _isRequesting = false;
        });
      }
    } catch (_) {
      setState(() => _isRequesting = false);
    }
  }

  // الانتقال لصفحة صلاحيات التنبيهات وحفظ الحالة
  Future<void> _goToNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    await OnboardingService(prefs).setHasHandledLocation();
    
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const NotificationPermissionPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // لو الرفض نهائي، أعرض واجهة "مرفوض نهائياً"
    if (_deniedForever == true) {
      return _PermissionDeniedForever(
        icon: Icons.location_off_rounded,
        title: 'الموقع مرفوض نهائياً',
        description:
            'يرجى فتح إعدادات الجهاز وتفعيل صلاحية الموقع لتطبيق وجهة يدوياً.',
        onOpenSettings: () async {
          await Geolocator.openAppSettings(); // فتح إعدادات التطبيق في الجوال
        },
        onSkip: _goToNotifications, // زر للتخطي بدون صلاحية
      );
    }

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
                    // أيقونة الموقع داخل مربع مزخرف
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.fieldBg,
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        size: 56,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 40),

                    // عنوان الصفحة
                    const Text(
                      'الموقع',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // شرح سبب طلب الصلاحية
                    const Text(
                      'السماح بالموقع يسهّل متابعتك ويوصل تنبيهات دقيقة عن رحلتك',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    // رسالة تنبيه لو تم الرفض (غير النهائي)
                    if (_deniedForever == false) ...[
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Colors.red,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'تم رفض الإذن. يمكنك السماح بالموقع لاحقاً من الإعدادات.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.red,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 48),

                    // زر "السماح" مع حالة تحميل
                    _isRequesting
                        ? const CircularProgressIndicator()
                        : AppPrimaryButton(
                            text: 'السماح',
                            onPressed: _requestLocationPermission,
                          ),

                    const SizedBox(height: 16),

                    // زر "لاحقاً" للتخطي
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: TextButton(
                        onPressed: _isRequesting ? null : _goToNotifications,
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

// ── شاشة الرفض النهائي (توجيه للإعدادات) ──
class _PermissionDeniedForever extends StatelessWidget {
  const _PermissionDeniedForever({
    required this.icon,
    required this.title,
    required this.description,
    required this.onOpenSettings,
    required this.onSkip,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onOpenSettings;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // أيقونة الرفض
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 48, color: Colors.red.shade400),
                  ),
                  const SizedBox(height: 28),
                  // عنوان الرفض
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 14),
                  // وصف يوضح كيفية الحل من الإعدادات
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: AppColors.textGrey,
                    ),
                  ),
                  const SizedBox(height: 40),
                  // زر فتح الإعدادات
                  AppPrimaryButton(
                    text: 'فتح الإعدادات',
                    onPressed: onOpenSettings,
                  ),
                  const SizedBox(height: 14),
                  // زر التخطي
                  TextButton(
                    onPressed: onSkip,
                    child: const Text(
                      'تخطي',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
