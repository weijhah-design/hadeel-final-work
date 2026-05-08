// استيراد مكتبة فلاتر وثيم التطبيق
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

// ويدجت تعرض سطر واحد من المعلومات (أيقونة + مسمى + قيمة)
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon; // الأيقونة
  final String label; // مسمى الحقل (مثلاً: رقم الحساب)
  final String value; // القيمة الحقيقية

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // عرض الأيقونة بحجم صغير
        Icon(icon, size: 16, color: AppColors.textGrey),
        const SizedBox(width: 8),
        // عرض المسمى
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
        ),
        const SizedBox(width: 8),
        // عرض القيمة بشكل عريض وواضح وتأخذ باقي المساحة
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ),
      ],
    );
  }
}
