// استيراد مكتبة فلاتر والويدجتات العامة
import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_widgets.dart';

// ويدجت زر "تأكيد الطلب" أو "الانضمام" اللي يظهر أسفل صفحة تفاصيل الشركة
class CompanyFooterButton extends StatelessWidget {
  const CompanyFooterButton({
    super.key,
    required this.agreedToTerms,
    required this.isSending,
    required this.price,
    required this.onJoin,
    this.isRenewal = false,
  });

  // هل اليوزر وافق على الشروط؟
  final bool agreedToTerms;
  // هل قاعد يرسل الطلب حالياً؟ (حالة التحميل)
  final bool isSending;
  // سعر الاشتراك الشهري للشركة
  final String price;
  // هل العملية تجديد؟
  final bool isRenewal;
  // الدالة اللي تتنفذ عند الضغط على الزر
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    String buttonText = agreedToTerms
        ? (isRenewal ? 'تأكيد تجديد الاشتراك' : 'تأكيد طلب الانضمام')
        : (isRenewal ? 'جدد الآن ($price ريال)' : 'انضم ($price ريال/شهر)');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      // نستخدم الزر الرئيسي الموحد للتطبيق
      child: AppPrimaryButton(
        isLoading: isSending, // إظهار مؤشر تحميل لو قاعد يرسل
        text: buttonText,
        // لو مو قاعد يرسل حالياً، نفذ دالة الانضمام
        onPressed: !isSending ? onJoin : null,
      ),
    );
  }
}
