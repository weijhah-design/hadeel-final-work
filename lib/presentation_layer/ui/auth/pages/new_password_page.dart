/*
======================================================================
اسم الملف:
new_password_page.dart

المسار المقترح:
lib/presentation_layer/ui/auth/pages/new_password_page.dart

الطبقة:
Presentation Layer / Authentication / Pages

الغرض من الصفحة:
هذه الصفحة تمثل الخطوة الأخيرة في مسار "نسيت كلمة المرور".

متى يصل المستخدم لهذه الصفحة؟
- بعد إدخال رقم الجوال في ForgotPasswordPage
- ثم إرسال OTP
- ثم نجاح التحقق من رمز OTP
- بعدها يصل المستخدم هنا لإدخال كلمة مرور جديدة

ماذا تفعل هذه الصفحة؟
1) تعرض حقل كلمة المرور الجديدة
2) تعرض حقل تأكيد كلمة المرور
3) تنفذ تحققًا محليًا على كلمة المرور:
   - 8 أحرف على الأقل
   - تحتوي على حرف
   - تحتوي على رقم
4) تتحقق من تطابق التأكيد
5) عند الضغط على "تأكيد":
   - تستدعي changePassword من خدمة المصادقة
   - ثم تعرض رسالة نجاح
   - ثم تعيد المستخدم إلى صفحة تسجيل الدخول

ملاحظة مهمة:
- في وضع devMode داخل FirebaseAuthService:
  يتم تجاوز تحديث Firebase Auth الحقيقي، والاعتماد يكون على منطق
  قاعدة البيانات/التحديث المخصص لاحقًا إن وجد.
- هذه الصفحة تحافظ على نفس أسلوب التصميم المستخدم في بقية صفحات المصادقة.
======================================================================
*/

import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';
import 'package:flutter_weijhah_app/microservices/auth_service/data/firebase_auth_service.dart';
import 'login_page.dart';

class NewPasswordPage extends StatefulWidget {
  const NewPasswordPage({
    super.key,
    required this.phoneNumber,
  });

  /// رقم الجوال الذي تم التحقق منه مسبقًا عبر OTP
  final String phoneNumber;

  @override
  State<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends State<NewPasswordPage> {
  /*
  ======================================================================
  متحكمات النصوص
  ======================================================================
  */
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  /*
  ======================================================================
  خدمة المصادقة
  ======================================================================
  نستخدمها لتحديث كلمة المرور بعد نجاح OTP
  */
  final FirebaseAuthService _authService = FirebaseAuthService();

  /*
  ======================================================================
  متغيرات التحكم بالواجهة
  ======================================================================
  */
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isButtonEnabled = false;
  bool _isLoading = false;

  /*
  ======================================================================
  رسائل الأخطاء
  ======================================================================
  */
  String? _passwordError;
  String? _confirmPasswordError;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_validateForm);
    _confirmPasswordController.addListener(_validateForm);
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /*
  ======================================================================
  _validateForm
  ======================================================================

  الغرض:
  تنفيذ التحقق المحلي على:
  - كلمة المرور الجديدة
  - تأكيد كلمة المرور

  الشروط:
  - 8 أحرف على الأقل
  - تحتوي على حرف
  - تحتوي على رقم
  - تأكيد كلمة المرور يطابق الكلمة الأصلية

  الناتج:
  - تعبئة رسائل الأخطاء
  - تفعيل/تعطيل زر التأكيد
  */
  void _validateForm() {
    setState(() {
      final password = _passwordController.text;
      final confirm = _confirmPasswordController.text;

      // التحقق من كلمة المرور الجديدة
      if (password.isNotEmpty) {
        final hasMinLength = password.length >= 8;
        final hasLetter = RegExp(r'[a-zA-Z]').hasMatch(password);
        final hasNumber = RegExp(r'[0-9]').hasMatch(password);

        if (!hasMinLength || !hasLetter || !hasNumber) {
          _passwordError =
              'كلمة المرور يجب أن تحتوي على 8 أحرف على الأقل وتتضمن حرفًا ورقمًا';
        } else {
          _passwordError = null;
        }
      } else {
        _passwordError = null;
      }

      // التحقق من تأكيد كلمة المرور
      if (confirm.isNotEmpty) {
        _confirmPasswordError =
            confirm != password ? 'كلمة المرور غير متطابقة' : null;
      } else {
        _confirmPasswordError = null;
      }

      // تفعيل الزر فقط إذا كانت الحقول صحيحة
      _isButtonEnabled =
          password.isNotEmpty &&
          confirm.isNotEmpty &&
          _passwordError == null &&
          _confirmPasswordError == null;
    });
  }

  /*
  ======================================================================
  _submit
  ======================================================================

  الغرض:
  تنفيذ تغيير كلمة المرور بعد نجاح التحقق من OTP.

  ماذا تفعل؟
  1) تفعّل حالة التحميل
  2) تستدعي changePassword
  3) تعرض رسالة نجاح
  4) تعيد المستخدم إلى صفحة تسجيل الدخول

  ملاحظة:
  لأن المستخدم دخل من مسار "نسيت كلمة المرور"، فنحن نمرر بريدًا احتياطيًا
  مولدًا من رقم الجوال حسب نفس منطق المشروع.
  */
  Future<void> _submit() async {
    if (!_isButtonEnabled || _isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final formattedPhone = '+966${widget.phoneNumber.trim()}';
      final generatedEmail = '$formattedPhone@weijhah.com';

      await _authService.changePassword(
        currentPassword: '', 
        // في بعض الحالات production تحتاج إعادة توثيق حقيقية بكلمة قديمة
        // لكن بما أن هذا المسار "نسيت كلمة المرور"، فالمعالجة الفعلية
        // قد تحتاج لاحقًا توسعة في الخدمة إذا أردت دعمًا كاملًا لهذا السيناريو.
        newPassword: _passwordController.text.trim(),
        emailFallback: generatedEmail,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحديث كلمة المرور بنجاح'),
          backgroundColor: AppColors.green,
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تحديث كلمة المرور: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark,
            ),
            onPressed: _isLoading ? null : () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const SizedBox(height: 20),

                /*
                ==========================================================
                العنوان الرئيسي
                ==========================================================
                */
                const Text(
                  'كلمة مرور جديدة',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  'أدخل كلمة المرور الجديدة ثم أكدها',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.black.withValues(alpha: 0.55),
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 40),

                /*
                ==========================================================
                حقل كلمة المرور الجديدة
                ==========================================================
                */
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'كلمة المرور الجديدة',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  enabled: !_isLoading,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.textDark,
                  ),
                  decoration: InputDecoration(
                    hintText: '********',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textHint,
                    ),
                    filled: true,
                    fillColor: AppColors.fieldBg,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: AppColors.textGrey,
                        size: 20,
                      ),
                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    errorText: _passwordError,
                    errorMaxLines: 2,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                /*
                ==========================================================
                حقل تأكيد كلمة المرور
                ==========================================================
                */
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'تأكيد كلمة المرور',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                TextField(
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirm,
                  enabled: !_isLoading,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.textDark,
                  ),
                  decoration: InputDecoration(
                    hintText: '********',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textHint,
                    ),
                    filled: true,
                    fillColor: AppColors.fieldBg,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: AppColors.textGrey,
                        size: 20,
                      ),
                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _obscureConfirm = !_obscureConfirm;
                              });
                            },
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    errorText: _confirmPasswordError,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                /*
                ==========================================================
                زر تأكيد تغيير كلمة المرور
                ==========================================================
                */
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: _isButtonEnabled
                          ? AppGradients.primaryButton
                          : null,
                      color: _isButtonEnabled ? null : AppColors.fieldBg,
                      boxShadow: _isButtonEnabled
                          ? [
                              BoxShadow(
                                color: AppColors.btnStart.withValues(alpha: 0.3),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ]
                          : [],
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _isButtonEnabled && !_isLoading ? _submit : null,
                      child: _isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              'تأكيد',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: _isButtonEnabled
                                    ? Colors.white
                                    : AppColors.textGrey.withValues(alpha: 0.5),
                              ),
                            ),
                    ),
                  ),
                ),

                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}