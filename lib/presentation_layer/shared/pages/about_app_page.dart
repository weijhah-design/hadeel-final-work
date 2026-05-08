// هنا أستورد مكتبة فلاتر الأساسية
import 'package:flutter/material.dart';
// هنا أستورد الثيم عشان أستخدم الألوان
import '../theme/app_theme.dart';

// هنا أنشئ صفحة "عن التطبيق" وهي صفحة ما تتغير (Stateless)
class AboutAppPage extends StatelessWidget {
  // هنا المُنشئ تبع الصفحة
  const AboutAppPage({super.key});

  // هنا أبدأ أبني واجهة الصفحة
  @override
  Widget build(BuildContext context) {
    // هنا أخلي اتجاه النصوص من اليمين لليسار (عربي)
    return Directionality(
      textDirection: TextDirection.rtl,
      // هنا أحط الصفحة الأساسية (Scaffold)
      child: Scaffold(
        // هنا أحدد لون خلفية الصفحة أبيض
        backgroundColor: Colors.white,
        // هنا أبني الشريط العلوي (AppBar)
        appBar: AppBar(
          // هنا أخلي لون الشريط أبيض
          backgroundColor: Colors.white,
          // هنا أشيل الظل تبع الشريط
          elevation: 0,
          // هنا أخلي العنوان في النص
          centerTitle: true,
          // هنا أكتب عنوان الصفحة "عن التطبيق"
          title: const Text(
            'عن التطبيق',
            // هنا أنسق النص (لون وحجم وخط عريض)
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          // هنا أحط زر الرجوع في بداية الشريط
          leading: IconButton(
            // هنا أختار أيقونة سهم الرجوع
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark,
            ),
            // هنا لما أضغط الزر، أرجع للصفحة اللي قبلها
            onPressed: () => Navigator.pop(context),
          ),
        ),
        // هنا أبني محتوى الصفحة في النص
        body: Center(
          // هنا أرتب العناصر تحت بعض (عامودياً)
          child: Column(
            // هنا أوسط العناصر في العامود
            mainAxisAlignment: MainAxisAlignment.center,
            // هنا لستة العناصر اللي داخل العامود
            children: [
              // هنا أحط مربع يحتوي على الأيقونة
              Container(
                width: 120, // عرض المربع
                height: 120, // طول المربع
                // هنا أنسق المربع (لون الخلفية وحواف دائرية)
                decoration: BoxDecoration(
                  color: AppColors.fieldBg,
                  borderRadius: BorderRadius.circular(30),
                ),
                // هنا أحط أيقونة باص داخل المربع
                child: const Icon(
                  Icons.directions_bus_rounded,
                  size: 60, // حجم الأيقونة
                  color: AppColors.btnStart, // لون الأيقونة
                ),
              ),
              // هنا أحط مسافة فاضية بين المربع والنص
              const SizedBox(height: 24),
              // هنا أكتب اسم التطبيق "وجهة"
              const Text(
                'وجهة',
                // هنا أنسق اسم التطبيق
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              // هنا أحط مسافة صغيرة
              const SizedBox(height: 8),
              // هنا أكتب رقم الإصدار
              const Text(
                'الإصدار 1.0.0',
                style: TextStyle(fontSize: 16, color: AppColors.textGrey),
              ),
              // هنا أحط مسافة أكبر قبل وصف التطبيق
              const SizedBox(height: 40),
              // هنا أحط هوامش (Padding) يمين ويسار للنص
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                // هنا أكتب وصف التطبيق
                child: Text(
                  'تطبيق وجهة هو الحل الأمثل لتنقلاتك اليومية. نوفر لك رحلات آمنة ومريحة بأسعار تنافسية.',
                  textAlign: TextAlign.center, // هنا أوسط النص
                  // هنا أنسق نص الوصف
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.6, // مسافة بين السطور
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
