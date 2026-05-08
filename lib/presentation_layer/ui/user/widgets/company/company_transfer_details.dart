// استيراد مكتبة فلاتر والثيم وويدجت السطر الموحد
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import 'detail_row.dart';

// ويدجت تعرض تفاصيل التحويل البنكي للشركة (اسم البنك، رقم الحساب، الخ)
class CompanyTransferDetails extends StatelessWidget {
  const CompanyTransferDetails({
    super.key,
    required this.bankName,
    required this.accountNumber,
    required this.beneficiaryName,
    required this.price,
  });

  // البيانات المطلوبة للعرض
  final String bankName;
  final String accountNumber;
  final String beneficiaryName;
  final String price;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'تفاصيل التحويل', // عنوان القسم
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 14),
        // سطر اسم البنك
        DetailRow(
          icon: Icons.account_balance_rounded,
          label: 'اسم البنك:',
          value: bankName,
        ),
        const SizedBox(height: 10),
        // سطر رقم الحساب
        DetailRow(
          icon: Icons.credit_card_rounded,
          label: 'رقم الحساب:',
          value: accountNumber,
        ),
        const SizedBox(height: 10),
        // سطر اسم المستفيد
        DetailRow(
          icon: Icons.person_rounded,
          label: 'اسم المستفيد:',
          value: beneficiaryName,
        ),
        const SizedBox(height: 10),
        // سطر سعر الاشتراك
        DetailRow(
          icon: Icons.attach_money_rounded,
          label: 'سعر الاشتراك:',
          value: '$price ريال / شهرياً',
        ),
      ],
    );
  }
}
