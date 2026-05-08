/*
======================================================================
اسم الملف:
forgot_password_page.dart

الغرض:
هذه الصفحة تمثل الخطوة الأولى في استعادة كلمة المرور باستخدام رقم الجوال.

ماذا تفعل؟
1) يأخذ رقم الجوال من المستخدم
2) يتحقق من صحته
3) يرسل OTP باستخدام AuthController
4) ينتقل إلى صفحة إدخال رمز التحقق (OtpPage)

مهم:
- هذه الصفحة الآن تدعم مسار "نسيت كلمة المرور"
- لذلك نمرر isResetPassword = true إلى OtpPage
======================================================================
*/

import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';
import '../controllers/auth_controller.dart';
import 'otp_page.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _phoneController = TextEditingController();
  final AuthController _controller = AuthController();

  bool _isButtonEnabled = false;

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_validateInput);
    _controller.addListener(_onControllerUpdate);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _controller.removeListener(_onControllerUpdate);
    super.dispose();
  }

  /*
  ======================================================================
  التحقق من رقم الجوال
  ======================================================================
  */
  void _validateInput() {
    final phone = _phoneController.text.trim();

    final isDigits = RegExp(r'^[0-9]+$').hasMatch(phone);
    final isLength = phone.length == 9;
    final noLeadingZero = !phone.startsWith('0');

    setState(() {
      _isButtonEnabled = isDigits && isLength && noLeadingZero;
    });
  }

  /*
  ======================================================================
  الاستماع لنتيجة إرسال OTP
  ======================================================================
  */
  void _onControllerUpdate() {
    if (!mounted) return;

    if (_controller.navigationEvent ==
        AuthNavigationEvent.navigateToOtp) {

      final verificationId = _controller.verificationId;

      _controller.consumeNavigationEvent();

      /*
      ================================================================
      الانتقال إلى صفحة OTP
      ================================================================

      مهم جدًا:
      نمرر isResetPassword = true حتى يعرف OtpPage
      أن هذا المسار خاص بنسيان كلمة المرور
      */
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpPage(
            phoneNumber: _phoneController.text.trim(), // ✅ الإصلاح هنا
            verificationId: verificationId!,
            isResetPassword: true, // 🔥 مهم
          ),
        ),
      );
    }

    /*
    ================================================================
    عرض الأخطاء إن وجدت
    ================================================================
    */
    if (_controller.phoneError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_controller.phoneError!),
          backgroundColor: Colors.redAccent,
        ),
      );
    }

    setState(() {});
  }

  /*
  ======================================================================
  إرسال OTP
  ======================================================================
  */
  void _submit() {
    if (!_isButtonEnabled || _controller.isLoading) return;

    _controller.sendPhoneOtp(_phoneController.text.trim());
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
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const SizedBox(height: 20),

                const Text(
                  'نسيت كلمة المرور؟',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  'أدخل رقم جوالك لاستعادة كلمة المرور',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.black.withValues(alpha: 0.55),
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 40),

                // ── رقم الجوال ──
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'رقم الجوال',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.fieldBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      maxLength: 9,
                      buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                      decoration: InputDecoration(
                        hintText: '5xxxxxxxx',
                        prefixIcon: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('🇸🇦'),
                              SizedBox(width: 6),
                              Text('+966'),
                            ],
                          ),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                // ── زر إرسال ──
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isButtonEnabled ? _submit : null,
                    child: _controller.isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('إرسال'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
