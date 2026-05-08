import 'package:flutter/material.dart';
import '../../../../data/models/driver_account_model.dart';
import '../../../shared/theme/app_theme.dart';

class AccountProfileCard extends StatelessWidget {
  final DriverAccountModel data;

  // ✅ بدل VoidCallback
  final Future<void> Function(String currentPassword, String newPassword) onChangePassword;

  const AccountProfileCard({
    super.key,
    required this.data,
    required this.onChangePassword,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          onTap: () {},
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: AppColors.fieldBg,
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    )
                  ],
                ),
                child: const Icon(
                  Icons.person_rounded,
                  size: 48,
                  color: AppColors.textHint,
                ),
              ),
              Positioned(
                bottom: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: AppColors.btnStart,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          data.fullName.isNotEmpty ? data.fullName : '-',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          data.phoneNumber.isNotEmpty ? data.phoneNumber : '-',
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textGrey,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFDFF5E6),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            data.status,
            style: const TextStyle(
              color: Color(0xFF1B7A3A),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 32),

        Row(
          children: [
            Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(
                gradient: AppGradients.primaryButton,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'المعلومات الشخصية',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        _InfoRow(icon: Icons.badge_outlined, label: "الاسم", value: data.fullName),
        _InfoRow(icon: Icons.phone_outlined, label: "رقم الجوال", value: data.phoneNumber),
        _InfoRow(icon: Icons.business_outlined, label: "اسم الشركة", value: data.companyName),
        _InfoRow(icon: Icons.email_outlined, label: "الإيميل", value: data.email),
        _InfoRow(
          icon: Icons.lock_outline_rounded,
          label: "كلمة المرور",
          value: "************",
          suffix: IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.btnStart),
            onPressed: () => _showChangePasswordDialog(context),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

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
                        style: const TextStyle(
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

  // 🔥 هنا نفتح البوب أب
  void _showChangePasswordDialog(BuildContext context) {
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
              title: const Text(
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
                            borderSide: const BorderSide(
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
                            borderSide: const BorderSide(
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
                            borderSide: const BorderSide(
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
                          side: const BorderSide(color: AppColors.textHint),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('إلغاء', style: TextStyle(color: AppColors.textDark, fontWeight: FontWeight.bold)),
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
                            await onChangePassword(
                              currentPassword,
                              newPassword,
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
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.suffix,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.fieldBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.textDark),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ],
              ),
            ),
            if (suffix != null) suffix!,
          ],
        ),
      ),
    );
  }
}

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