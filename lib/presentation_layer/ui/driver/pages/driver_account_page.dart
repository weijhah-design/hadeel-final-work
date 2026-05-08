

import 'package:flutter/material.dart';
import '../controllers/driver_account_controller.dart';
import '../controllers/driver_notification_controller.dart';
import '../../driver/widgets/account_profile_card.dart';
import '../widgets/driver_notifications_popup.dart';
import '../widgets/driver_support_dialog.dart';
import '../../auth/pages/login_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';

class DriverAccountPage extends StatefulWidget {
  const DriverAccountPage({super.key});

  @override
  State<DriverAccountPage> createState() => _DriverAccountPageState();
}

class _DriverAccountPageState extends State<DriverAccountPage> {
  final GlobalKey _notificationKey = GlobalKey();

  final DriverNotificationController notificationController =
      DriverNotificationController();

  final DriverAccountController controller = DriverAccountController();

  @override
  void initState() {
    super.initState();
    controller.addListener(_refreshPage);
    controller.loadDriverAccountData();
  }

  @override
  void dispose() {
    controller.removeListener(_refreshPage);
    controller.dispose();
    super.dispose();
  }

  void _refreshPage() {
    if (mounted) {
      setState(() {});
    }
  }

  void _showNotificationsMenu(List notifications) async {
    final RenderBox button =
        _notificationKey.currentContext!.findRenderObject() as RenderBox;

    final RenderBox overlay =
        Navigator.of(context).overlay!.context.findRenderObject() as RenderBox;

    final RelativeRect position = RelativeRect.fromRect(
      Rect.fromPoints(
        button.localToGlobal(Offset.zero, ancestor: overlay),
        button.localToGlobal(
          button.size.bottomRight(Offset.zero),
          ancestor: overlay,
        ),
      ),
      Offset.zero & overlay.size,
    );

    await showMenu(
      context: context,
      position: position,
      color: Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      items: [
        PopupMenuItem(
          enabled: false,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: DriverNotificationsPopup(
            notifications: notifications.cast(),
          ),
        ),
      ],
    );

    final hasUnread = notifications.any((item) => item.isRead == false);
    if (hasUnread) {
      await notificationController.markAllAsRead();
    }
  }

  void _showSupportDialog() {
    showDriverSupportDialog(
      context,
      driverId: FirebaseAuth.instance.currentUser?.uid ?? '',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              /// 🔹 الهيدر
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    const Text(
                      'حسابي',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            color: AppColors.textDark,
                            size: 24,
                          ),
                          onPressed: _showSupportDialog,
                        ),
                        StreamBuilder(
                          stream: notificationController.watchNotifications(),
                          builder: (context, snapshot) {
                            final notifications = snapshot.data ?? [];
                            final hasUnread =
                                notifications.any((item) => item.isRead == false);

                            return IconButton(
                              key: _notificationKey,
                              onPressed: () =>
                                  _showNotificationsMenu(notifications),
                              icon: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  const Icon(
                                    Icons.notifications_none_rounded,
                                    color: AppColors.textDark,
                                  ),
                                  if (hasUnread)
                                    Positioned(
                                      top: -1,
                                      right: -1,
                                      child: Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.divider),

              /// 🔹 المحتوى
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const SizedBox(height: 28),

                      if (controller.isLoading)
                        const Padding(
                          padding: EdgeInsets.only(top: 60),
                          child: CircularProgressIndicator(),
                        )
                      else if (controller.errorMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 60),
                          child: Text(
                            controller.errorMessage!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        AccountProfileCard(
                          data: controller.data,
                          onChangePassword: (current, newPass) async {
                            await controller.onChangePassword(
                              currentPassword: current,
                              newPassword: newPass,
                            );
                          },
                        ),

                      const SizedBox(height: 18),

                      AppPrimaryButton(
                        text: 'تسجيل الخروج',
                        onPressed: () async {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LoginPage(),
                            ),
                            (route) => false,
                          );
                        },
                      ),

                      const SizedBox(height: 20),
                    ],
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