// استيراد مكتبة فلاتر وثيم التطبيق
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

// ويدجت شريط العنوان (Header) المخصص لصفحة تفاصيل الشركة
class CompanyPageHeader extends StatelessWidget {
  const CompanyPageHeader({
    super.key,
    required this.companyName,
    required this.onBack,
  });

  // اسم الشركة لعرضه في المنتصف
  final String companyName;
  // دالة الرجوع للخلف
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      // تحديد الهوامش مع مراعاة مساحة "النوتش" فوق في الجوال
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        bottom: 16,
        left: 20,
        right: 20,
      ),
      decoration: const BoxDecoration(
        color: AppColors.fieldBg,
        // تدوير الحواف السفلية فقط
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: Row(
        children: [
          // زر الرجوع (أيقونة سهم)
          GestureDetector(
            onTap: onBack,
            child: const Icon(
              Icons.arrow_forward_ios_rounded,
              color: AppColors.textDark,
              size: 24,
            ),
          ),
          const Spacer(), // مساحة مرنة لتركيز النص في النص
          // عرض اسم الشركة
          Text(
            companyName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(), // مساحة مرنة للتوازن
          const SizedBox(width: 24), // مساحة تعادل حجم الأيقونة اللي في الجهة الثانية
        ],
      ),
    );
  }
}
