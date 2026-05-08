

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────
//  خلفية متدرجة داكنة - تستخدم في صفحات الترحيب والبداية
// ─────────────────────────────────────────────
class DarkGradientBackground extends StatelessWidget {
  const DarkGradientBackground({super.key, required this.child});
  final Widget child; // المحتوى الداخلي

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppGradients.darkBackground), // تطبيق التدرج الكحلي
      child: child,
    );
  }
}

// ─────────────────────────────────────────────
//  بطاقة بيضاء بظل - تستخدم كحاوية للعناصر فوق الخلفية الداكنة
// ─────────────────────────────────────────────
class WhiteCard extends StatelessWidget {
  const WhiteCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding; // هوامش داخلية اختيارية

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.fromLTRB(24, 28, 24, 22), // الهوامش الافتراضية
      decoration: BoxDecoration(
        color: AppColors.cardBg, // لون أبيض
        borderRadius: BorderRadius.circular(28), // حواف دائرية كبيرة
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25), // ظل ناعم
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────
//  زر أساسي بتدرج لوني - الزر الرئيسي في أغلب الصفحات
// ─────────────────────────────────────────────
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false, // حالة التحميل (لعرض مؤشر الدوران)
  });

  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    // التحقق لو الزر معطل
    final bool isDisabled = onPressed == null;

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          // تلوين الزر رمادي لو معطل، وإلا نستخدم التدرج البرتقالي
          gradient: isDisabled ? null : AppGradients.primaryButton,
          color: isDisabled ? Colors.grey[300] : null,
          boxShadow: isDisabled
              ? []
              : [
                  BoxShadow(
                    color: AppColors.btnStart.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent, // الخلفية تأتي من DecoratedBox
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: isLoading ? null : onPressed,
          child: isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Text(
                  text,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: isDisabled ? Colors.grey[500] : Colors.white,
                  ),
                ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  زر ثانوي بحدود - يستخدم للخيارات الأقل أهمية
// ─────────────────────────────────────────────
class AppOutlinedButton extends StatelessWidget {
  const AppOutlinedButton({
    super.key,
    required this.text,
    required this.onPressed,
  });

  final String text;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppColors.textDark.withValues(alpha: 0.25)), // حدود باهتة
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onPressed,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  حقل إدخال مخصص - يستخدم في كل النماذج
// ─────────────────────────────────────────────
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.hint, // نص تلميحي
    this.label, // عنوان فوق الحقل
    this.controller,
    this.obscure = false, // إخفاء النص (كلمة مرور)
    this.keyboardType,
    this.prefixIcon,
    this.suffixIcon,
    this.textDirection,
    this.textAlign,
    this.forceLTR = false, // إجبار الاتجاه من اليسار لليمين (مثل أرقام الجوال)
    this.maxLines = 1,
    this.inputFormatters,
    this.errorText, // نص الخطأ
  });

  final String hint;
  final String? label;
  final TextEditingController? controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextDirection? textDirection;
  final TextAlign? textAlign;
  final bool forceLTR;
  final int? maxLines;
  final List<TextInputFormatter>? inputFormatters;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    // بناء حقل النص الأساسي
    Widget field = TextField(
      controller: controller,
      maxLines: maxLines,
      obscureText: obscure,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textDirection: forceLTR ? TextDirection.ltr : textDirection,
      textAlign: textAlign ?? (forceLTR ? TextAlign.left : TextAlign.start),
      style: const TextStyle(fontSize: 15, color: AppColors.textDark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
        filled: true,
        fillColor: AppColors.fieldBg, // لون خلفية رمادي فاتح
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        errorText: errorText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.btnStart, width: 1.5), // حدود برتقالية عند الضغط
        ),
      ),
    );

    // لو أجبرناه يكون يسار لليمين
    if (forceLTR) {
      field = Directionality(textDirection: TextDirection.ltr, child: field);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          // عرض العنوان لو كان موجوداً
          Text(
            label!,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
        ],
        field,
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  حقل اختيار (Dropdown) مخصص
// ─────────────────────────────────────────────
class AppDropdownField extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.hint,
    this.label,
    this.value,
    required this.items,
    required this.onChanged,
  });

  final String hint;
  final String? label;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.fieldBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true, // يأخذ كامل العرض
              value: value,
              hint: Text(
                hint,
                style: const TextStyle(fontSize: 14, color: AppColors.textHint),
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.textGrey,
              ),
              // تحويل القائمة لنصوص قابلة للاختيار
              items: items
                  .map(
                    (e) => DropdownMenuItem(
                      value: e,
                      child: Text(
                        e,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  قالب جاهز لصفحات الأذونات (Permissions)
// ─────────────────────────────────────────────
class PermissionPageTemplate extends StatelessWidget {
  const PermissionPageTemplate({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.primaryText,
    required this.secondaryText,
    required this.onPrimary,
    required this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String description;
  final String primaryText;
  final String secondaryText;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl, // عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // عرض الأيقونة في دائرة مزخرفة
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.fieldBg,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.textDark.withValues(alpha: 0.05),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Icon(icon, size: 56, color: AppColors.textDark),
                    ),
                    const SizedBox(height: 40),

                    // عنوان الإذن
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // شرح الإذن
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 48),

                    // زر الفعل الأساسي
                    AppPrimaryButton(text: primaryText, onPressed: onPrimary),

                    const SizedBox(height: 16),

                    // زر الفعل الثانوي (تخطي)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: TextButton(
                        onPressed: onSecondary,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textGrey,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          secondaryText,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  عنصر التنقل السفلي المشترك
// ─────────────────────────────────────────────
class AppNavItem extends StatelessWidget {
  const AppNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.isActive, // هل هو التبويب النشط حالياً؟
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // الأيقونة تكون أفتح لو التبويب مو نشط
            Icon(
              icon,
              size: 26,
              color: isActive
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 4),
            // نص التبويب
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  عنصر قائمة الحساب المشترك - يظهر في صفحة الملف الشخصي
// ─────────────────────────────────────────────
class AppProfileMenuItem extends StatelessWidget {
  const AppProfileMenuItem({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.fieldBg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                // أيقونة بخلفية ملونة
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: AppGradients.primaryButton,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: Colors.white),
                ),
                const SizedBox(width: 14),
                // نص الخيار
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                // سهم صغير في النهاية
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: AppColors.textGrey,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  شارة حالة الاشتراك - تعرض (فعال، مرفوض، قيد المراجعة)
// ─────────────────────────────────────────────
class AppMembershipBadge extends StatelessWidget {
  const AppMembershipBadge({super.key, required this.status});

  final String status; // القيمة القادمة من قاعدة البيانات

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    String text;
    // تحديد اللون والنص بناءً على الحالة
    switch (status.toLowerCase().trim()) {
      case 'approved':
        bgColor = Colors.green;
        text = 'فعال';
        break;
      case 'rejected':
        bgColor = Colors.red;
        text = 'مرفوض';
        break;
      default:
        bgColor = Colors.orange;
        text = 'قيد المراجعة';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  بانر حالة طلب الانضمام - يظهر كصفحة كاملة للحالات المعلقة أو المرفوضة
// ─────────────────────────────────────────────
class AppStatusBanner extends StatelessWidget {
  const AppStatusBanner({
    super.key,
    required this.status, // الحالات: none, pending, rejected
    this.onAction, // فعل إضافي (مثلاً زر تقديم طلب)
    this.actionLabel,
  });

  final String status;
  final VoidCallback? onAction;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color iconBg;
    final Color iconColor;
    final String title;
    final String subtitle;

    // تجهيز الواجهة بناءً على حالة المستخدم
    switch (status.toLowerCase().trim()) {
      case 'pending':
        icon = Icons.hourglass_empty_rounded;
        iconBg = Colors.orange.withValues(alpha: 0.1);
        iconColor = Colors.orange;
        title = 'طلبك قيد المراجعة';
        subtitle =
            'يرجى الانتظار حتى تقوم شركة النقل بالموافقة على طلب انضمامك.';
        break;
      case 'rejected':
        icon = Icons.cancel_outlined;
        iconBg = Colors.red.withValues(alpha: 0.1);
        iconColor = Colors.red;
        title = 'تم رفض طلبك';
        subtitle =
            'للأسف، تم رفض طلب انضمامك. يمكنك تقديم طلب عبر شركة أخرى.';
        break;
      default:
        icon = Icons.directions_bus_rounded;
        iconBg = AppColors.fieldBg;
        iconColor = AppColors.textGrey;
        title = 'يجب الانضمام لشركة نقل أولاً';
        subtitle = 'لا يمكنك المتابعة قبل الاشتراك في شركة نقل.';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // أيقونة الحالة في دائرة كبيرة
            Container(
              width: 90,
              height: 90,
              decoration:
                  BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, size: 46, color: iconColor),
            ),
            const SizedBox(height: 24),
            // عنوان الحالة
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 12),
            // وصف الحالة بالتفصيل
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textGrey,
                height: 1.5,
              ),
            ),
            // لو فيه زر فعل إضافي
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: 32),
              AppPrimaryButton(text: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }

}






/*
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────
//  خلفية متدرجة داكنة - تستخدم في صفحات الترحيب والبداية
// ─────────────────────────────────────────────
class DarkGradientBackground extends StatelessWidget {
  const DarkGradientBackground({super.key, required this.child});
  final Widget child; // المحتوى الداخلي

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppGradients.darkBackground), // تطبيق التدرج الكحلي
      child: child,
    );
  }
}

// ─────────────────────────────────────────────
//  بطاقة بيضاء بظل - تستخدم كحاوية للعناصر فوق الخلفية الداكنة
// ─────────────────────────────────────────────
class WhiteCard extends StatelessWidget {
  const WhiteCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding; // هوامش داخلية اختيارية

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.fromLTRB(24, 28, 24, 22), // الهوامش الافتراضية
      decoration: BoxDecoration(
        color: AppColors.cardBg, // لون أبيض
        borderRadius: BorderRadius.circular(28), // حواف دائرية كبيرة
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25), // ظل ناعم
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────
//  زر أساسي بتدرج لوني - الزر الرئيسي في أغلب الصفحات
// ─────────────────────────────────────────────
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false, // حالة التحميل (لعرض مؤشر الدوران)
  });

  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    // التحقق لو الزر معطل
    final bool isDisabled = onPressed == null;

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          // تلوين الزر رمادي لو معطل، وإلا نستخدم التدرج البرتقالي
          gradient: isDisabled ? null : AppGradients.primaryButton,
          color: isDisabled ? Colors.grey[300] : null,
          boxShadow: isDisabled
              ? []
              : [
                  BoxShadow(
                    color: AppColors.btnStart.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent, // الخلفية تأتي من DecoratedBox
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: isLoading ? null : onPressed,
          child: isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Text(
                  text,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: isDisabled ? Colors.grey[500] : Colors.white,
                  ),
                ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  زر ثانوي بحدود - يستخدم للخيارات الأقل أهمية
// ─────────────────────────────────────────────
class AppOutlinedButton extends StatelessWidget {
  const AppOutlinedButton({
    super.key,
    required this.text,
    required this.onPressed,
  });

  final String text;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppColors.textDark.withOpacity(0.25)), // حدود باهتة
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onPressed,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  حقل إدخال مخصص - يستخدم في كل النماذج
// ─────────────────────────────────────────────
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.hint, // نص تلميحي
    this.label, // عنوان فوق الحقل
    this.controller,
    this.obscure = false, // إخفاء النص (كلمة مرور)
    this.keyboardType,
    this.prefixIcon,
    this.suffixIcon,
    this.textDirection,
    this.textAlign,
    this.forceLTR = false, // إجبار الاتجاه من اليسار لليمين (مثل أرقام الجوال)
    this.maxLines = 1,
    this.inputFormatters,
    this.errorText, // نص الخطأ
  });

  final String hint;
  final String? label;
  final TextEditingController? controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextDirection? textDirection;
  final TextAlign? textAlign;
  final bool forceLTR;
  final int? maxLines;
  final List<TextInputFormatter>? inputFormatters;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    // بناء حقل النص الأساسي
    Widget field = TextField(
      controller: controller,
      maxLines: maxLines,
      obscureText: obscure,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textDirection: forceLTR ? TextDirection.ltr : textDirection,
      textAlign: textAlign ?? (forceLTR ? TextAlign.left : TextAlign.start),
      style: const TextStyle(fontSize: 15, color: AppColors.textDark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
        filled: true,
        fillColor: AppColors.fieldBg, // لون خلفية رمادي فاتح
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        errorText: errorText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.btnStart, width: 1.5), // حدود برتقالية عند الضغط
        ),
      ),
    );

    // لو أجبرناه يكون يسار لليمين
    if (forceLTR) {
      field = Directionality(textDirection: TextDirection.ltr, child: field);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          // عرض العنوان لو كان موجوداً
          Text(
            label!,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
        ],
        field,
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  حقل اختيار (Dropdown) مخصص
// ─────────────────────────────────────────────
class AppDropdownField extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.hint,
    this.label,
    this.value,
    required this.items,
    required this.onChanged,
  });

  final String hint;
  final String? label;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.fieldBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true, // يأخذ كامل العرض
              value: value,
              hint: Text(
                hint,
                style: const TextStyle(fontSize: 14, color: AppColors.textHint),
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.textGrey,
              ),
              // تحويل القائمة لنصوص قابلة للاختيار
              items: items
                  .map(
                    (e) => DropdownMenuItem(
                      value: e,
                      child: Text(
                        e,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
//  قالب جاهز لصفحات الأذونات (Permissions)
// ─────────────────────────────────────────────
class PermissionPageTemplate extends StatelessWidget {
  const PermissionPageTemplate({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.primaryText,
    required this.secondaryText,
    required this.onPrimary,
    required this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String description;
  final String primaryText;
  final String secondaryText;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl, // عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // عرض الأيقونة في دائرة مزخرفة
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.fieldBg,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.textDark.withOpacity(0.05),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Icon(icon, size: 56, color: AppColors.textDark),
                    ),
                    const SizedBox(height: 40),

                    // عنوان الإذن
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // شرح الإذن
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 48),

                    // زر الفعل الأساسي
                    AppPrimaryButton(text: primaryText, onPressed: onPrimary),

                    const SizedBox(height: 16),

                    // زر الفعل الثانوي (تخطي)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: TextButton(
                        onPressed: onSecondary,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textGrey,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          secondaryText,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  عنصر التنقل السفلي المشترك
// ─────────────────────────────────────────────
class AppNavItem extends StatelessWidget {
  const AppNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.isActive, // هل هو التبويب النشط حالياً؟
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // الأيقونة تكون أفتح لو التبويب مو نشط
            Icon(
              icon,
              size: 26,
              color: isActive
                  ? Colors.white
                  : Colors.white.withOpacity(0.45),
            ),
            const SizedBox(height: 4),
            // نص التبويب
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? Colors.white
                    : Colors.white.withOpacity(0.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  عنصر قائمة الحساب المشترك - يظهر في صفحة الملف الشخصي
// ─────────────────────────────────────────────
class AppProfileMenuItem extends StatelessWidget {
  const AppProfileMenuItem({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.fieldBg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                // أيقونة بخلفية ملونة
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: AppGradients.primaryButton,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: Colors.white),
                ),
                const SizedBox(width: 14),
                // نص الخيار
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                // سهم صغير في النهاية
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: AppColors.textGrey,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  شارة حالة الاشتراك - تعرض (فعال، مرفوض، قيد المراجعة)
// ─────────────────────────────────────────────
class AppMembershipBadge extends StatelessWidget {
  const AppMembershipBadge({super.key, required this.status});

  final String status; // القيمة القادمة من قاعدة البيانات

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    String text;
    // تحديد اللون والنص بناءً على الحالة
    switch (status.toLowerCase().trim()) {
      case 'approved':
        bgColor = Colors.green;
        text = 'فعال';
        break;
      case 'rejected':
        bgColor = Colors.red;
        text = 'مرفوض';
        break;
      default:
        bgColor = Colors.orange;
        text = 'قيد المراجعة';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  بانر حالة طلب الانضمام - يظهر كصفحة كاملة للحالات المعلقة أو المرفوضة
// ─────────────────────────────────────────────
class AppStatusBanner extends StatelessWidget {
  const AppStatusBanner({
    super.key,
    required this.status, // الحالات: none, pending, rejected
    this.onAction, // فعل إضافي (مثلاً زر تقديم طلب)
    this.actionLabel,
  });

  final String status;
  final VoidCallback? onAction;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color iconBg;
    final Color iconColor;
    final String title;
    final String subtitle;

    // تجهيز الواجهة بناءً على حالة المستخدم
    switch (status.toLowerCase().trim()) {
      case 'pending':
        icon = Icons.hourglass_empty_rounded;
        iconBg = Colors.orange.withOpacity(0.1);
        iconColor = Colors.orange;
        title = 'طلبك قيد المراجعة';
        subtitle =
            'يرجى الانتظار حتى تقوم شركة النقل بالموافقة على طلب انضمامك.';
        break;
      case 'rejected':
        icon = Icons.cancel_outlined;
        iconBg = Colors.red.withOpacity(0.1);
        iconColor = Colors.red;
        title = 'تم رفض طلبك';
        subtitle =
            'للأسف، تم رفض طلب انضمامك. يمكنك تقديم طلب عبر شركة أخرى.';
        break;
      default:
        icon = Icons.directions_bus_rounded;
        iconBg = AppColors.fieldBg;
        iconColor = AppColors.textGrey;
        title = 'يجب الانضمام لشركة نقل أولاً';
        subtitle = 'لا يمكنك المتابعة قبل الاشتراك في شركة نقل.';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // أيقونة الحالة في دائرة كبيرة
            Container(
              width: 90,
              height: 90,
              decoration:
                  BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, size: 46, color: iconColor),
            ),
            const SizedBox(height: 24),
            // عنوان الحالة
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 12),
            // وصف الحالة بالتفصيل
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textGrey,
                height: 1.5,
              ),
            ),
            // لو فيه زر فعل إضافي
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: 32),
              AppPrimaryButton(text: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
} */