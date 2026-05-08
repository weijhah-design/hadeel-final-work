// استيراد المكتبات اللازمة للواجهات وجلسة المستخدم وخدمة الشكاوى والثيم والويدجت وصفحة الطلبات
import 'package:flutter/material.dart';
import '../../../microservices/auth_service/data/user_session.dart';
import '../../../microservices/feedback_complaints_service/complaint_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';

import 'my_support_requests_page.dart';

// صفحة الدعم والمساعدة لتقديم الشكاوى والاقتراحات
class SupportPage extends StatefulWidget {
  const SupportPage({super.key, this.hideFaq = false});

  final bool hideFaq; // خيار لإخفاء قسم الأسئلة الشائعة لو رغبنا

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  // متحكمات حقول النص للموضوع والرسالة
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  bool _isLoading = false; // حالة الإرسال

  @override
  void dispose() {
    // تنظيف الذاكرة
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  // دالة إرسال الشكوى أو الطلب
  Future<void> _submitComplaint() async {
    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();

    // التحقق من أن الحقول ليست فارغة
    if (subject.isEmpty || message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرجاء إدخال الموضوع والرسالة')),
      );
      return;
    }

    // جلب معرف المستخدم الحالي
    final userId = UserSession.instance.uid;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يجب تسجيل الدخول لإرسال شكوى'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true; // بدء التحميل
    });

    try {
      // إخفاء لوحة المفاتيح
      FocusScope.of(context).unfocus();

      // استدعاء خدمة إرسال الشكاوى
      await ComplaintService().submitComplaint(
        userId: userId,
        message: message,
        subject: subject,
      );

      if (!mounted) return;

      // إظهار رسالة نجاح مخصصة
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم ارسال استفسارك بنجاح')));

      // تفريغ الحقول حتى يتمكن المستخدم من إرسال رسالة أخرى إن أراد
      _subjectController.clear();
      _messageController.clear();
    } catch (e) {
      if (!mounted) return;
      // إظهار رسالة خطأ لو فشل الإرسال
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('حدث خطأ أثناء الإرسال: ${e.toString().replaceAll('Exception: ', '')}')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false; // انتهاء التحميل
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'الدعم والمساعدة',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            // زر في الأعلى يفتح صفحة "طلباتي" السابقة
            IconButton(
              icon: const Icon(
                Icons.receipt_long_rounded,
                color: AppColors.textDark,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MySupportRequestsPage()),
                );
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'كيف يمكننا مساعدتك؟',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 16),
            // حقل إدخال موضوع الطلب
            AppTextField(
              label: 'الموضوع',
              hint: 'أدخل عنوان الموضوع',
              controller: _subjectController,
            ),
            const SizedBox(height: 16),
            // حقل إدخال تفاصيل الرسالة
            AppTextField(
              label: 'الرسالة',
              hint: 'اكتب تفاصيل مشكلتك هنا...',
              controller: _messageController,
            ),
            const SizedBox(height: 32),
            // زر الإرسال مع مؤشر تحميل
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : AppPrimaryButton(text: 'إرسال', onPressed: _submitComplaint),
            // عرض الأسئلة الشائعة لو لم تكن مخفية
            if (!widget.hideFaq) ...[
              const SizedBox(height: 40),
              const Text(
                'الأسئلة الشائعة',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 16),
              // أمثلة على الأسئلة الشائعة
              _buildFaqItem(
                'كيف أحجز رحلة؟',
                'يمكنك حجز رحلة بسهولة من خلال الانتقال إلى قسم "رحلاتي" في الشريط السفلي.',
              ),
              _buildFaqItem('طريقة الدفع؟', 'نقبل التحويل البنكي حالياً...'),
            ],
          ],
        ),
      ),
    );
  }

  // ويدجت لبناء عنصر واحد من الأسئلة الشائعة قابل للتمدد
  Widget _buildFaqItem(String question, String answer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ExpansionTile(
        collapsedBackgroundColor: AppColors.fieldBg,
        backgroundColor: AppColors.fieldBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        title: Text(
          question,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              answer,
              style: const TextStyle(color: AppColors.textGrey),
            ),
          ),
        ],
      ),
    );
  }
}
