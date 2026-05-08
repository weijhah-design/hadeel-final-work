
import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';

class AdminAccountCard extends StatelessWidget {
  final String companyName;
  final String statusText;
  final bool showDetailsButton;
  final VoidCallback? onDetailsTap;
  final VoidCallback? onDeleteTap;
  final VoidCallback? onEditTap;

  const AdminAccountCard({
    super.key,
    required this.companyName,
    required this.statusText,
    this.showDetailsButton = false,
    this.onDetailsTap,
    this.onDeleteTap,
    this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.fieldBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.business_rounded,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  companyName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  statusText,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textGrey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (showDetailsButton)
            _buildDetailsButton()
          else
            Row(
              children: [
                _buildActionIcon(
                  Icons.edit_rounded,
                  AppColors.fieldBg,
                  AppColors.textDark,
                  onEditTap,
                ),
                const SizedBox(width: 8),
                _buildActionIcon(
                  Icons.delete_rounded,
                  const Color(0xFFFEE2E2),
                  const Color(0xFFDC2626),
                  onDeleteTap,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildActionIcon(
    IconData icon,
    Color bgColor,
    Color iconColor,
    VoidCallback? onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 18,
          color: iconColor,
        ),
      ),
    );
  }

  Widget _buildDetailsButton() {
    return OutlinedButton(
      onPressed: onDetailsTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        side: BorderSide(color: AppColors.textDark.withValues(alpha: 0.15)),
        foregroundColor: AppColors.textDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        minimumSize: const Size(0, 36),
      ),
      child: const Text(
        'عرض التفاصيل',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}