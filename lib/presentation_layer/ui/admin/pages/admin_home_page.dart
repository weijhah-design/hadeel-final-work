import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../controllers/admin_home_controller.dart';
import '../controllers/admin_profile_controller.dart';
import '../widgets/admin_overview_card.dart';
import '../widgets/admin_join_requests_card.dart';
import '../../admin/pages/admin_shell_page.dart';
import '../../../shared/theme/app_theme.dart';

/// صفحة الرئيسية للمسؤول.
/// تعرض تحية شخصية للمسؤول، بطاقة النظرة السريعة، وكارد طلبات الانضمام.
class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  // كنترولر إحصائيات الصفحة الرئيسية
  final AdminHomeController controller = AdminHomeController();
  // كنترولر بيانات الأدمن (لعرض الاسم في التحية)
  final AdminProfileController profileController = AdminProfileController();

  @override
  void initState() {
    super.initState();
    // نُسجّل الصفحة كمستمع للكنترولرين لإعادة البناء عند أي تغيير
    controller.addListener(_refreshPage);
    profileController.addListener(_refreshPage);
    // نبدأ تحميل البيانات فور فتح الصفحة
    controller.loadHomeStats();
    profileController.loadAdminAccountData();
  }

  // دالة تُعيد بناء الصفحة عند إطلاق notifyListeners من الكنترولر
  void _refreshPage() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    // نفك ارتباط المستمعين لتجنب استدعاء الدالة بعد إغلاق الصفحة
    controller.removeListener(_refreshPage);
    profileController.removeListener(_refreshPage);
    profileController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              // ── Header: عنوان الصفحة وأيقونات الدعم والإشعارات ──
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    const Text(
                      'الرئيسية',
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
                          onPressed: () {
                            AdminShellPage.shellKey.currentState?.changeTab(2);
                          },
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            color: AppColors.textDark,
                            size: 24,
                          ),
                          onPressed: () {
                            // TODO: notifications page
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.divider),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  children: [
                    // ── تحية شخصية باسم المسؤول ──
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'مرحبا ${profileController.data.fullName.isNotEmpty ? profileController.data.fullName : 'المسؤول'}',
                          style: const TextStyle(
                            color: AppColors.textDark,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.waving_hand_rounded,
                          size: 20,
                          color: Color(0xFFF59E0B),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat("EEEE - d MMMM", 'ar').format(DateTime.now()),
                      style: const TextStyle(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 18),
                    // ── بطاقة النظرة السريعة: إحصائيات الشركات والطلبات والدعم ──
                    AdminOverviewCard(controller: controller),
                    const SizedBox(height: 16),
                    // ── بطاقة طلبات الانضمام: تُحدِّث إحصائيات الصفحة عند معالجة أي طلب ──
                    AdminJoinRequestsCard(
                      onRequestHandled: () async {
                        await controller.loadHomeStats();
                      },
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
