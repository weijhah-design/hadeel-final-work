import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/app_widgets.dart';
import 'notification_permission_page.dart';

class LocationPermissionPage extends StatefulWidget {
  const LocationPermissionPage({super.key});

  @override
  State<LocationPermissionPage> createState() => _LocationPermissionPageState();
}

class _LocationPermissionPageState extends State<LocationPermissionPage> {
  bool _isRequesting = false;
  // null = initial, false = denied, true = deniedForever
  bool? _deniedForever;

  Future<void> _requestLocationPermission() async {
    if (_isRequesting) return;
    setState(() => _isRequesting = true);

    try {
      // Check current status first
      LocationPermission status = await Geolocator.checkPermission();

      if (status == LocationPermission.deniedForever) {
        setState(() {
          _deniedForever = true;
          _isRequesting = false;
        });
        return;
      }

      // Trigger the real system dialog
      status = await Geolocator.requestPermission();

      if (!mounted) return;

      if (status == LocationPermission.whileInUse ||
          status == LocationPermission.always) {
        // ✅ Granted → proceed to notifications
        _goToNotifications();
      } else if (status == LocationPermission.deniedForever) {
        setState(() {
          _deniedForever = true;
          _isRequesting = false;
        });
      } else {
        // Denied (not forever) — show inline message
        setState(() {
          _deniedForever = false;
          _isRequesting = false;
        });
      }
    } catch (_) {
      setState(() => _isRequesting = false);
    }
  }

  void _goToNotifications() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const NotificationPermissionPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // deniedForever → show settings screen
    if (_deniedForever == true) {
      return _PermissionDeniedForever(
        icon: Icons.location_off_rounded,
        title: 'الموقع مرفوض نهائياً',
        description:
            'يرجى فتح إعدادات الجهاز وتفعيل صلاحية الموقع لتطبيق وجهة يدوياً.',
        onOpenSettings: () async {
          await Geolocator.openAppSettings();
        },
        onSkip: _goToNotifications,
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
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
                    // أيقونة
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

                    // العنوان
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

                    // الوصف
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

                    // رسالة الرفض (مؤقتة)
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
                            SizedBox(width: 10),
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

                    // زر السماح
                    _isRequesting
                        ? const CircularProgressIndicator()
                        : AppPrimaryButton(
                            text: 'السماح',
                            onPressed: _requestLocationPermission,
                          ),

                    const SizedBox(height: 16),

                    // زر لاحقاً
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

// ── شاشة الرفض النهائي ─────────────────────────────────────────────────────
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
                  AppPrimaryButton(
                    text: 'فتح الإعدادات',
                    onPressed: onOpenSettings,
                  ),
                  const SizedBox(height: 14),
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
