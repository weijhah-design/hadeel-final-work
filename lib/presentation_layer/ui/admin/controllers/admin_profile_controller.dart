import 'package:flutter/material.dart';
import '../../../../data/models/admin_profile_model.dart';
import '../../../shared/services/admin_service.dart';
import '../../../../api_gateway/gateway.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';

/// كنترولر صفحة حساب المسؤول.
/// يُدير تحميل بيانات الأدمن، ويعرض نوافذ تعديل البيانات وتغيير كلمة المرور.
class AdminProfileController extends ChangeNotifier {
  // السيرفس المسؤول عن جلب وتحديث بيانات الأدمن من Firestore
  final AdminService _adminService = AdminService();

  // يُشير إلى ما إذا كانت البيانات قيد التحميل حالياً
  bool isLoading = false;
  // يحتوي على رسالة الخطأ عند الفشل، وإلا يكون null
  String? errorMessage;
  // بيانات الأدمن المحملة (تُهيَّأ بنموذج فارغ)
  AdminProfileModel data = AdminProfileModel.empty();

  /// تُحمِّل بيانات حساب الأدمن من Firestore.
  /// تُستخدم عند فتح صفحة الحساب أو الصفحة الرئيسية.
  /// تُطلق notifyListeners مرتين: مرة لإظهار مؤشر التحميل، ومرة لعرض البيانات أو رسالة الخطأ.
  Future<void> loadAdminAccountData() async {
    // منع إعادة تحميل البيانات إذا كانت محملة بالفعل أو يتم تحميلها الآن، لتقليل الاستدعاءات والضغط
    if (isLoading) return;

    try {
      isLoading = true;
      errorMessage = null;
      notifyListeners();

      data = await _adminService.getAdminProfile();
    } catch (e) {
      print('==== ADMIN LOAD ERROR: $e ====');
      errorMessage = 'فشل تحميل بيانات الحساب';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// ويجت مساعد داخلي يعرض نافذة حوار بسيطة لعرض رسائل النجاح/الخطأ للمسؤول.
  /// يُستخدم من قبل باقي الوظائف بعد إتمام أي عملية (تعديل، تغيير كلمة المرور).
  void _showMessageDialog(
    BuildContext context, {
    required String title,
    required String message,
    required IconData icon,
    required Color iconColor,
  }) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (popupContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: iconColor.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        color: iconColor,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  message,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6B7280),
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(popupContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.textDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'حسناً',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// يفتح نافذة الحوار الخاصة بتغيير كلمة المرور.
  /// تُستخدم عند ضغط المسؤول على حقل "كلمة المرور" في صفحة الحساب.
  /// تتحقق من شروط كلمة المرور الجديدة ثم تنفذ التغيير عبر ApiGateway.
  void onChangePassword(BuildContext context) {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (innerContext, setState) {
            final newPassword = newPasswordController.text;

            // متغيرات التحقق من شروط كلمة المرور الجديدة
            final hasMinLength = newPassword.length >= 8;
            final hasUppercase = RegExp(r'[A-Z]').hasMatch(newPassword);
            final hasLowercase = RegExp(r'[a-z]').hasMatch(newPassword);
            final hasSpecialChar =
                RegExp(r'[!@#\$&*~%^()_\-+=<>?/{}[\]|\\.,:;]')
                    .hasMatch(newPassword);

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                'تغيير كلمة المرور',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: AppColors.textDark,
                ),
              ),
              content: SizedBox(
                width: 340,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: currentPasswordController,
                        obscureText: obscureCurrent,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        decoration: InputDecoration(
                          hintText: 'كلمة المرور الحالية',
                          hintTextDirection: TextDirection.rtl,
                          hintStyle: const TextStyle(
                            color: Color(0xFF6B7280),
                          ),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.only(
                            right: 16,
                            left: 48,
                            top: 14,
                            bottom: 14,
                          ),
                          prefixIcon: IconButton(
                            icon: Icon(
                              obscureCurrent
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () {
                              setState(() {
                                obscureCurrent = !obscureCurrent;
                              });
                            },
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
                            borderSide: BorderSide(
                              color: AppColors.btnStart,
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: newPasswordController,
                        obscureText: obscureNew,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        onChanged: (_) {
                          setState(() {});
                        },
                        decoration: InputDecoration(
                          hintText: 'كلمة المرور الجديدة',
                          hintTextDirection: TextDirection.rtl,
                          hintStyle: const TextStyle(
                            color: Color(0xFF6B7280),
                          ),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.only(
                            right: 16,
                            left: 48,
                            top: 14,
                            bottom: 14,
                          ),
                          prefixIcon: IconButton(
                            icon: Icon(
                              obscureNew
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () {
                              setState(() {
                                obscureNew = !obscureNew;
                              });
                            },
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
                            borderSide: BorderSide(
                              color: AppColors.btnStart,
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _PasswordRuleRow(
                        text: '8 أحرف على الأقل',
                        isValid: hasMinLength,
                      ),
                      const SizedBox(height: 6),
                      _PasswordRuleRow(
                        text: 'يحتوي على حرف كبير',
                        isValid: hasUppercase,
                      ),
                      const SizedBox(height: 6),
                      _PasswordRuleRow(
                        text: 'يحتوي على حرف صغير',
                        isValid: hasLowercase,
                      ),
                      const SizedBox(height: 6),
                      _PasswordRuleRow(
                        text: 'يحتوي على رمز خاص',
                        isValid: hasSpecialChar,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: confirmPasswordController,
                        obscureText: obscureConfirm,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        decoration: InputDecoration(
                          hintText: 'تأكيد كلمة المرور الجديدة',
                          hintTextDirection: TextDirection.rtl,
                          hintStyle: const TextStyle(
                            color: Color(0xFF6B7280),
                          ),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.only(
                            right: 16,
                            left: 48,
                            top: 14,
                            bottom: 14,
                          ),
                          prefixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () {
                              setState(() {
                                obscureConfirm = !obscureConfirm;
                              });
                            },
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
                            borderSide: BorderSide(
                              color: AppColors.btnStart,
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.textHint),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text('إلغاء', style: TextStyle(color: AppColors.textDark, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final currentPassword =
                              currentPasswordController.text.trim();
                          final newPassword =
                              newPasswordController.text.trim();
                          final confirmPassword =
                              confirmPasswordController.text.trim();

                          if (currentPassword.isEmpty ||
                              newPassword.isEmpty ||
                              confirmPassword.isEmpty) {
                            _showMessageDialog(
                              dialogContext,
                              title: 'تنبيه',
                              message: 'من فضلك عبّي جميع الحقول',
                              icon: Icons.error_outline_rounded,
                              iconColor: Colors.orange,
                            );
                            return;
                          }

                          if (newPassword != confirmPassword) {
                            _showMessageDialog(
                              dialogContext,
                              title: 'خطأ',
                              message: 'كلمة المرور الجديدة غير متطابقة',
                              icon: Icons.cancel_outlined,
                              iconColor: Colors.red,
                            );
                            return;
                          }

                          if (!hasMinLength ||
                              !hasUppercase ||
                              !hasLowercase ||
                              !hasSpecialChar) {
                            _showMessageDialog(
                              dialogContext,
                              title: 'تنبيه',
                              message:
                                  'كلمة المرور الجديدة لا تحقق الشروط المطلوبة',
                              icon: Icons.info_outline_rounded,
                              iconColor: Colors.orange,
                            );
                            return;
                          }
                          
                          // Show loading indicator
                          showDialog(
                            context: dialogContext,
                            barrierDismissible: false,
                            builder: (BuildContext c) => const Center(
                              child: CircularProgressIndicator(color: Colors.white),
                            ),
                          );

                          try {
                            // 1. Re-authenticate
                           await ApiGateway.instance.changePassword(
  currentPassword: currentPassword,
  newPassword: newPassword,
);

                            // Close loading indicator
                            Navigator.pop(dialogContext);

                            // Close change password dialog
                            Navigator.pop(dialogContext);

                            _showMessageDialog(
                              context,
                              title: 'تم بنجاح',
                              message: 'تم تغيير كلمة المرور بنجاح',
                              icon: Icons.check_circle_rounded,
                              iconColor: Colors.green,
                            );
                          } catch (e) {
                            // Close loading indicator
                            Navigator.pop(dialogContext);
                            
                            String errorMessage = 'حدث خطأ أثناء تغيير كلمة المرور';
                            if (e.toString().contains('wrong-password') || e.toString().contains('INVALID_LOGIN_CREDENTIALS')) {
                              errorMessage = 'كلمة المرور الحالية غير صحيحة';
                            } else if (e.toString().contains('user-mismatch') || e.toString().contains('user-not-found')) {
                              errorMessage = 'لم يتم العثور على حسابك';
                            } else if (e.toString().contains('network-request-failed')) {
                                errorMessage = 'يرجى التحقق من اتصالك بالإنترنت';
                            }
                            
                            _showMessageDialog(
                              dialogContext,
                              title: 'خطأ',
                              message: errorMessage,
                              icon: Icons.error_outline_rounded,
                              iconColor: Colors.red,
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.textDark,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('موافق'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// يفتح نافذة الحوار الخاصة بتعديل بيانات المسؤول (الاسم، الهوية، الجوال، البريد).
  /// تُستخدم عند ضغط المسؤول على "تعديل البيانات" في صفحة الحساب.
  /// بعد التعديل تُطلق notifyListeners لتحديث البيانات في الواجهة فوراً.
  void onEditProfile(BuildContext context) {
    final fullNameController = TextEditingController(text: data.fullName);
    final nationalIDController = TextEditingController(text: data.nationalID);
    final phoneNumberController = TextEditingController(text: data.phoneNumber);
    final emailController = TextEditingController(text: data.email);

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (innerContext, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                'تعديل البيانات',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: AppColors.textDark,
                ),
              ),
              content: SizedBox(
                width: 340,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildEditTextField(
                        controller: fullNameController,
                        hint: 'الاسم الكامل',
                      ),
                      const SizedBox(height: 14),
                      _buildEditTextField(
                        controller: nationalIDController,
                        hint: 'رقم الهوية',
                      ),
                      const SizedBox(height: 14),
                      _buildEditTextField(
                        controller: phoneNumberController,
                        hint: 'رقم الجوال',
                        textInputType: TextInputType.phone,
                      ),
                      const SizedBox(height: 14),
                      _buildEditTextField(
                        controller: emailController,
                        hint: 'البريد الإلكتروني',
                        textInputType: TextInputType.emailAddress,
                      ),
                    ],
                  ),
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.textHint),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text('إلغاء', style: TextStyle(color: AppColors.textDark, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final fullName = fullNameController.text.trim();
                          final nationalID = nationalIDController.text.trim();
                          final phoneNumber = phoneNumberController.text.trim();
                          final email = emailController.text.trim();

                          if (fullName.isEmpty ||
                              nationalID.isEmpty ||
                              phoneNumber.isEmpty ||
                              email.isEmpty) {
                            _showMessageDialog(
                              dialogContext,
                              title: 'تنبيه',
                              message: 'من فضلك عبّي جميع الحقول',
                              icon: Icons.error_outline_rounded,
                              iconColor: Colors.orange,
                            );
                            return;
                          }

                          // Show loading indicator
                          showDialog(
                            context: dialogContext,
                            barrierDismissible: false,
                            useRootNavigator: true,
                            builder: (BuildContext c) => const Center(
                              child: CircularProgressIndicator(color: Colors.white),
                            ),
                          );

                     try {
  await _adminService.updateAdminProfile({
    'fullName': fullName,
    'nationalID': nationalID,
    'phoneNumber': phoneNumber,
    'email': email,
  });

  // اقفل شاشة التحميل أولًا
  Navigator.of(dialogContext, rootNavigator: true).pop();

  // اقفل نافذة التعديل
  Navigator.of(dialogContext).pop();

  // حدث البيانات محليًا بعد إغلاق النوافذ
  data = AdminProfileModel(
    uid: data.uid,
    fullName: fullName,
    email: email,
    nationalID: nationalID,
    phoneNumber: phoneNumber,
    profileImageUrl: data.profileImageUrl,
    role: data.role,
  );

  // أعطِ الواجهة فرصة تهدأ ثم حدّثها
  await Future.delayed(const Duration(milliseconds: 150));
  notifyListeners();

  // ثم أظهر رسالة النجاح
  await Future.delayed(const Duration(milliseconds: 100));
  _showMessageDialog(
    context,
    title: 'تم بنجاح',
    message: 'تم حفظ التغييرات بنجاح',
    icon: Icons.check_circle_rounded,
    iconColor: Colors.green,
  );
} catch (e) {
  Navigator.of(dialogContext, rootNavigator: true).pop();

  _showMessageDialog(
    dialogContext,
    title: 'خطأ',
    message: 'حدث خطأ أثناء حفظ التغييرات',
    icon: Icons.error_outline_rounded,
    iconColor: Colors.red,
  );
}
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.textDark,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('حفظ'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// ويجت مساعد يبني حقل إدخال نصي موحد التصميم لاستخدامه في نافذة تعديل البيانات.
  Widget _buildEditTextField({
    required TextEditingController controller,
    required String hint,
    TextInputType textInputType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          hint,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Color(0xFF6B7280),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          textAlign: TextAlign.right,
          textDirection: TextDirection.rtl,
          keyboardType: textInputType,
          decoration: InputDecoration(
            hintTextDirection: TextDirection.rtl,
            filled: true,
            fillColor: AppColors.fieldBg,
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
              borderSide: BorderSide(
                color: AppColors.btnStart,
                width: 1.2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// ويجت داخلي يعرض سطراً واحداً من شروط صحة كلمة المرور.
/// يعرض أيقونة بلون أخضر عند التحقق، ورمادي عند عدم التحقق.
class _PasswordRuleRow extends StatelessWidget {
  final String text;
  final bool isValid;

  const _PasswordRuleRow({
    required this.text,
    required this.isValid,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      textDirection: TextDirection.rtl,
      children: [
        Icon(
          isValid ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 18,
          color: isValid ? Colors.green : const Color(0xFF9CA3AF),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isValid ? Colors.green : const Color(0xFF6B7280),
            ),
          ),
        ),
      ],
    );
  }
}