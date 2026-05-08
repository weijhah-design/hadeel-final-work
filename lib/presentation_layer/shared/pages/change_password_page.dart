// استيراد المكتبات الأساسية وإدارة الحالة والثيم والويدجت والمتحكم
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../controllers/change_password_controller.dart';

// صفحة تغيير كلمة المرور
class ChangePasswordPage extends StatelessWidget {
  const ChangePasswordPage({super.key});

  @override
  Widget build(BuildContext context) {
    // ربط الصفحة بمتحكم تغيير كلمة المرور
    return ChangeNotifierProvider(
      create: (_) => ChangePasswordController(),
      child: const _ChangePasswordView(),
    );
  }
}

// الواجهة الخاصة بتغيير كلمة المرور
class _ChangePasswordView extends StatelessWidget {
  const _ChangePasswordView();

  @override
  Widget build(BuildContext context) {
    // مراقبة المتحكم لجلب البيانات وحالة التحميل
    final controller = context.watch<ChangePasswordController>();

    // تنفيذ عمليات بعد بناء الواجهة (مثل إظهار رسائل النجاح أو الخطأ)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // لو فيه رسالة خطأ، أظهرها في سنك بار أحمر
      if (controller.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(controller.errorMessage!),
            backgroundColor: Colors.red,
          ),
        );
        context.read<ChangePasswordController>().clearMessages();
      }
      // لو تم التغيير بنجاح، أظهر رسالة نجاح واقفل الصفحة
      if (controller.successMessage != null) {
        final message = controller.successMessage!;
        context.read<ChangePasswordController>().clearMessages();
        
        showDialog(
          context: context,
          barrierDismissible: false, // يجب الضغط على الزر للإغلاق
          builder: (ctx) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: AppColors.green, size: 28),
                  SizedBox(width: 10),
                  Text('تم التغيير بنجاح', style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx); // إغلاق الديالوج
                    Navigator.pop(context); // الرجوع لصفحة حسابي
                  },
                  child: const Text('موافق', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.btnStart)),
                ),
              ],
            ),
          ),
        );
      }
    });

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'تغيير كلمة المرور',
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
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // حقل إدخال كلمة المرور الحالية
              AppTextField(
                label: 'كلمة المرور الحالية',
                hint: '********',
                obscure: controller.obscureCurrent, // إخفاء أو إظهار النص
                controller: controller.currentPasswordController,
                suffixIcon: IconButton(
                  icon: Icon(
                    controller.obscureCurrent ? Icons.visibility_off : Icons.visibility,
                    color: AppColors.textGrey,
                  ),
                  onPressed: controller.toggleObscureCurrent, // تبديل حالة الإخفاء
                ),
              ),
              const SizedBox(height: 16),
              // حقل إدخال كلمة المرور الجديدة
              AppTextField(
                label: 'كلمة المرور الجديدة',
                hint: '********',
                obscure: controller.obscureNew,
                controller: controller.newPasswordController,
                suffixIcon: IconButton(
                  icon: Icon(
                    controller.obscureNew ? Icons.visibility_off : Icons.visibility,
                    color: AppColors.textGrey,
                  ),
                  onPressed: controller.toggleObscureNew,
                ),
              ),
              const SizedBox(height: 16),
              // حقل تأكيد كلمة المرور الجديدة
              AppTextField(
                label: 'تأكيد كلمة المرور الجديدة',
                hint: '********',
                obscure: controller.obscureConfirm,
                controller: controller.confirmPasswordController,
                suffixIcon: IconButton(
                  icon: Icon(
                    controller.obscureConfirm ? Icons.visibility_off : Icons.visibility,
                    color: AppColors.textGrey,
                  ),
                  onPressed: controller.toggleObscureConfirm,
                ),
              ),
              const SizedBox(height: 32),
              // زر تنفيذ عملية التغيير
              AppPrimaryButton(
                text: 'تغيير كلمة المرور',
                isLoading: controller.isLoading, // عرض مؤشر تحميل لو العملية جارية
                onPressed: controller.isLoading ? null : () {
                  FocusScope.of(context).unfocus(); // إغلاق الكيبورد
                  controller.changePassword(); // استدعاء دالة التغيير من المتحكم
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
