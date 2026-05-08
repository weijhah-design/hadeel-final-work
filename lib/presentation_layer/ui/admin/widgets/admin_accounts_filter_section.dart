

import 'package:flutter/material.dart';

import '../pages/admin_accounts_page.dart';
import '../../../shared/theme/app_theme.dart';

class AdminAccountsFilterSection extends StatelessWidget {
  final AdminAccountsFilter selectedFilter;
  final ValueChanged<AdminAccountsFilter> onFilterSelected;

  const AdminAccountsFilterSection({
    super.key,
    required this.selectedFilter,
    required this.onFilterSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.fieldBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildFilterButton(
              title: 'الشركات المسجلة',
              isSelected:
                  selectedFilter == AdminAccountsFilter.registeredCompanies,
              onTap: () {
                onFilterSelected(AdminAccountsFilter.registeredCompanies);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildFilterButton(
              title: 'الشركات المعلقة',
              isSelected:
                  selectedFilter == AdminAccountsFilter.pendingCompanies,
              onTap: () {
                onFilterSelected(AdminAccountsFilter.pendingCompanies);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterButton({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected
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
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? AppColors.textDark : AppColors.textGrey,
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}