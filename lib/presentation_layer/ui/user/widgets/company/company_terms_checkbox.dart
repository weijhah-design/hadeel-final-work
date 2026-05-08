// استيراد مكتبة فلاتر والثيم والويدجتات العامة
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/app_widgets.dart';

// ويدجت مربع الاختيار (Checkbox) للموافقة على الشروط والأحكام
class CompanyTermsCheckbox extends StatelessWidget {
  const CompanyTermsCheckbox({
    super.key,
    required this.agreed,
    required this.onChanged,
    this.termsAndConditions,
  });

  // حالة الموافقة (صح أو خطأ)
  final bool agreed;
  // دالة تُنفذ عند تغيير الحالة
  final ValueChanged<bool> onChanged;
  // نص الشروط والأحكام الخاص بالشركة
  final String? termsAndConditions;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // المربع نفسه
        SizedBox(
          height: 24,
          width: 24,
          child: Checkbox(
            value: agreed,
            onChanged: (v) => onChanged(v!),
            activeColor: AppColors.btnStart,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text('أوافق على ', style: TextStyle(fontSize: 14)),
        // نص "الشروط والأحكام" قابل للضغط لفتح التفاصيل
        GestureDetector(
          onTap: () => _showTermsModal(context),
          child: const Text(
            'الشروط والأحكام',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.btnStart,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }

  // دالة تظهر نافذة سفلية فيها نص الشروط بالكامل
  void _showTermsModal(BuildContext context) {
    final String policyText = (termsAndConditions != null && termsAndConditions!.isNotEmpty)
        ? termsAndConditions!
        : 'لا توجد شروط والتزامات مسجلة لهذه الشركة.';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            const Text(
              'الشروط والأحكام',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 16),
            // عرض النص بشكل قابل للتمرير
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  policyText,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: AppColors.textGrey,
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ),
            const SizedBox(height: 12),
            // زر موافق لإغلاق النافذة
            AppPrimaryButton(
              text: 'موافق',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
