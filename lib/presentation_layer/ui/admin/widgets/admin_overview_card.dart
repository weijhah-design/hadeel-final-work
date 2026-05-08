

import 'package:flutter/material.dart';
import '../controllers/admin_home_controller.dart';
import 'admin_stat_tile.dart';
import '../../../shared/theme/app_theme.dart';

class AdminOverviewCard extends StatefulWidget {
  final AdminHomeController controller;

  const AdminOverviewCard({
    super.key,
    required this.controller,
  });

  @override
  State<AdminOverviewCard> createState() => _AdminOverviewCardState();
}

class _AdminOverviewCardState extends State<AdminOverviewCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final totalCompaniesValue = widget.controller.isLoading
        ? '...'
        : '${widget.controller.stats.totalCompanies}';

    final pendingJoinRequestsValue = widget.controller.isLoading
        ? '...'
        : '${widget.controller.stats.pendingJoinRequests}';

    final supportMessagesValue = widget.controller.isLoading
        ? '...'
        : '${widget.controller.stats.supportMessages}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: AppColors.fieldBg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'نظرة سريعة',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.0 : 0.5,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(
                    Icons.expand_more_rounded,
                    color: AppColors.textGrey,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '',
            style: TextStyle(
              color: AppColors.textGrey,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState:
                _expanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AdminStatTile(
                        value: totalCompaniesValue,
                        label: 'الشركات المسجلة',
                        icon: Icons.apartment_outlined,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AdminStatTile(
                        value: pendingJoinRequestsValue,
                        label: 'طلبات الانضمام',
                        icon: Icons.group_add_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AdminStatTile(
                        value: supportMessagesValue,
                        label: 'رسائل الدعم',
                        icon: Icons.help_outline_rounded,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: SizedBox.shrink(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}