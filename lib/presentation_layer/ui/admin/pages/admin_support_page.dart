import 'package:flutter/material.dart';

import '../controllers/admin_support_controller.dart';
import '../models/support_ticket.dart';
import '../widgets/support_ticket_card.dart';
import '../../admin/pages/admin_shell_page.dart';
import '../../../shared/theme/app_theme.dart';

/// صفحة مركز الدعم الفني للمسؤول.
/// تعرض استفسارات شركات النقل مع خيار تصفية (الكل / الجديدة / تم الرد).
class AdminSupportPage extends StatefulWidget {
  const AdminSupportPage({super.key});

  @override
  State<AdminSupportPage> createState() => _AdminSupportPageState();
}

class _AdminSupportPageState extends State<AdminSupportPage> {
  // كنترولر صفحة الدعم الفني
  final AdminSupportController controller = AdminSupportController();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SupportTicket>>(
      stream: controller.ticketsStream(controller.selected),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final tickets = snapshot.data ?? [];
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header: عنوان الصفحة وأيقونات التنقل ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      children: [
                        const Text(
                          'مركز الدعم',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        const Spacer(),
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
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: AppColors.divider),
                  // ── قائمة التذاكر مع أزرار الفلترة ──
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                      children: [
                        // عنوان القسم
                        const Text(
                          'استفسارات شركات النقل',
                          style: TextStyle(
                            color: AppColors.textGrey,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 14),
                        // ── شريط أزرار الفلترة ──
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.fieldBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _SupportFilterChip(
                                  label: 'الكل',
                                  active: controller.selected == SupportFilter.all,
                                  onTap: () {
                                    setState(() {
                                      controller.selected = SupportFilter.all;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _SupportFilterChip(
                                  label: 'الجديدة',
                                  active: controller.selected == SupportFilter.newOnly,
                                  onTap: () {
                                    setState(() {
                                      controller.selected = SupportFilter.newOnly;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _SupportFilterChip(
                                  label: 'تم الرد',
                                  active: controller.selected == SupportFilter.replied,
                                  onTap: () {
                                    setState(() {
                                      controller.selected = SupportFilter.replied;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (tickets.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 24),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: 40,
                                horizontal: 24,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.fieldBg,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Icon(
                                      Icons.support_agent_rounded,
                                      size: 32,
                                      color: AppColors.textGrey,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _emptyMessage(controller.selected),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: AppColors.textGrey,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (tickets.isNotEmpty)
                          ...tickets.map(
                            (t) => Column(
                              children: [
                                SupportTicketCard(
                                  ticket: t,
                                ),
                                const SizedBox(height: 12),
                              ],
                            ),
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
      },
    );
  }

  /// تُعيد رسالة الحالة الفارغة حسب الفلتر المحدد.
  String _emptyMessage(SupportFilter filter) {
    switch (filter) {
      case SupportFilter.all:
        return 'لا توجد استفسارات';
      case SupportFilter.newOnly:
        return 'لا توجد استفسارات جديدة';
      case SupportFilter.replied:
        return 'لا توجد استفسارات تم الرد عليها';
    }
  }
}

/// ويجت زر فلترة داخلي في صفحة مركز الدعم.
/// يتغيّر مظهره حسب حالة التحديد (active/inactive).
class _SupportFilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SupportFilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: active ? AppColors.textDark : AppColors.textGrey,
              fontSize: 14,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}