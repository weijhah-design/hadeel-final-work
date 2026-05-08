import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/app_widgets.dart';
import '../../../../ui/auth/pages/welcome_page.dart';
import '../../../../shared/controllers/permission_controller.dart';
import 'package:permission_handler/permission_handler.dart';

class NotificationPermissionPage extends StatefulWidget {
  const NotificationPermissionPage({super.key});

  @override
  State<NotificationPermissionPage> createState() =>
      _NotificationPermissionPageState();
}

class _NotificationPermissionPageState
    extends State<NotificationPermissionPage> {
  bool _isRequesting = false;
  final PermissionController _permissionController = PermissionController();

  Future<void> _requestNotificationPermission() async {
    if (_isRequesting) return;
    setState(() => _isRequesting = true);

    try {
      // Use the generic permission_handler via our controller
      await _permissionController.requestPermission(Permission.notification);
    } catch (e) {
      debugPrint('Notification permission error: $e');
    } finally {
      if (mounted) {
        setState(() => _isRequesting = false);
        _goToNextPage();
      }
    }
  }

  void _goToNextPage() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomePage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    _isRequesting
                        ? const CircularProgressIndicator()
                        : AppPrimaryButton(
                            text: 'السماح',
                            onPressed: _requestNotificationPermission,
                          ),
                    const SizedBox(height: 16),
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
