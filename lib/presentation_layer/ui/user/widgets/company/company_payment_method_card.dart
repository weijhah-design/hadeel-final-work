// استيراد مكتبة فلاتر وثيم التطبيق
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

// ويدجت بسيطة تعرض سطر "طريقة الدفع" المتاحة
class CompanyPaymentMethodCard extends StatelessWidget {
  const CompanyPaymentMethodCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.fieldBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // نص "طريقة الدفع"
          Text(
            'طريقة الدفع:',
            style: TextStyle(fontSize: 14, color: AppColors.textGrey),
          ),
          SizedBox(width: 8),
          // أيقونة بنك/حساب
          Icon(Icons.account_balance_rounded,
              size: 18, color: AppColors.textDark),
          SizedBox(width: 8),
          // القيمة (تحويل بنكي)
          Text(
            'تحويل بنكي',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
