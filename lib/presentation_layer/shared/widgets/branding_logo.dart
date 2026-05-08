// استيراد مكتبة فلاتر الأساسية
import 'package:flutter/material.dart';

// ويدجت عرض شعار التطبيق (وجهة) بشكل احترافي ومتناسق
class WeijhahLogo extends StatelessWidget {
  final bool isLight; // هل الشعار للوضع الفاتح أم الداكن (معد مستقبلاً)

  // نسبة عرض الشعار مقارنة بعرض الشاشة (افتراضياً 50%)
  final double widthFactor;

  const WeijhahLogo({
    super.key,
    this.isLight = false,
    this.widthFactor = 0.50,
  });

  @override
  Widget build(BuildContext context) {
    // استخدام LayoutBuilder لمعرفة المساحة المتاحة للشعار
    return LayoutBuilder(
      builder: (context, constraints) {
        double baseWidth = constraints.maxWidth;
        // لو كانت المساحة غير محدودة (داخل لستة مثلاً)، نستخدم عرض الشاشة الكامل
        if (baseWidth == double.infinity) {
          baseWidth = MediaQuery.of(context).size.width;
        }

        // حساب العرض المطلوب بناءً على النسبة المحددة
        final targetWidth = baseWidth * widthFactor;

        return Center(
          child: SizedBox(
            width: targetWidth,
            // تحميل صورة الشعار من ملفات المشروع
            child: Image.asset(
              'assets/images/logo.png',
              fit: BoxFit.contain, // المحافظة على تناسب الأبعاد بدون قص
              // التعامل مع خطأ تحميل الصورة لو لم تكن موجودة
              errorBuilder: (context, error, stackTrace) {
                return const Icon(
                  Icons.broken_image,
                  size: 60,
                  color: Colors.red,
                );
              },
            ),
          ),
        );
      },
    );
  }
}
