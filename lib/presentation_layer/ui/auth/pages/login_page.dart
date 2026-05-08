

/*
======================================================================
اسم الملف:
login_page.dart

الغرض:
هذه الصفحة مسؤولة عن:
1) إدخال رقم الجوال وكلمة المرور
2) التحقق من صحة المدخلات (Validation)
3) استدعاء login من AuthController
4) الاستماع لأحداث التنقل وتوجيه المستخدم حسب نوع حسابه

ملاحظات:
- الصفحة لا تحتوي منطق المصادقة الحقيقي
- تعتمد بالكامل على AuthController
======================================================================
*/

import 'package:flutter/material.dart';
import '../../../routes/app_routes.dart';
import '../../../shared/theme/app_theme.dart';
import '../controllers/auth_controller.dart';
import 'phone_entry_page.dart';
import 'forgot_password_page.dart';
import '../../user/pages/user_home_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final AuthController _controller = AuthController();

  final _phoneController = TextEditingController();
  final _passController = TextEditingController();

  bool _obscure = true;

  @override
  void initState() {
    super.initState();

    // الاستماع لتغيرات الحقول لتفعيل/تعطيل الزر
    _phoneController.addListener(_onInputChanged);
    _passController.addListener(_onInputChanged);

    // الاستماع لتغيرات الكنترولر (مثل navigation)
    _controller.addListener(_onControllerUpdate);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passController.dispose();
    _controller.removeListener(_onControllerUpdate);
    super.dispose();
  }

  /*
  ======================================================================
  _onInputChanged
  ======================================================================

  الغرض:
  استدعاء التحقق من الحقول عند أي تغيير
  */
  void _onInputChanged() {
    _controller.validateLoginFields(
      _phoneController.text.trim(),
      _passController.text,
    );
  }

  /*
  ======================================================================
  _onControllerUpdate
  ======================================================================

  الغرض:
  الاستماع لأحداث التنقل القادمة من AuthController
  وتوجيه المستخدم للصفحة المناسبة حسب نوع الحساب
  */
  void _onControllerUpdate() {
    if (!mounted) return;

    // ───── الراكب ─────
    if (_controller.navigationEvent ==
        AuthNavigationEvent.navigateToUserHome) {
      _controller.consumeNavigationEvent();

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const UserHomePage()),
        (route) => false,
      );
    }

    // ───── الشركة ─────
    else if (_controller.navigationEvent ==
        AuthNavigationEvent.navigateToCompanyHome) {
      _controller.consumeNavigationEvent();

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.companyHome,
        (route) => false,
      );
    }

    // ───── السائق ─────
    else if (_controller.navigationEvent ==
        AuthNavigationEvent.navigateToDriverHome) {
      _controller.consumeNavigationEvent();

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.driverHome,
        (route) => false,
      );
    }

    // ───── الأدمن ─────
    else if (_controller.navigationEvent ==
        AuthNavigationEvent.navigateToAdminHome) {
      _controller.consumeNavigationEvent();

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.adminShell,
        (route) => false,
      );
    }

    // ───── نسيت كلمة المرور ─────
    else if (_controller.navigationEvent ==
        AuthNavigationEvent.navigateToForgotPassword) {
      _controller.consumeNavigationEvent();

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ForgotPasswordPage()),
      );
    }

    // ───── إنشاء حساب ─────
    else if (_controller.navigationEvent ==
        AuthNavigationEvent.navigateToRegister) {
      _controller.consumeNavigationEvent();

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PhoneEntryPage()),
      );
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const SizedBox(height: 60),

                  const Text(
                    'تسجيل الدخول',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),

                  const SizedBox(height: 36),

                  // ───── رقم الجوال ─────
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
                        buildCounter: (
                          _,
                          {
                          required int currentLength,
                          required bool isFocused,
                          required int? maxLength,
                        }) =>
                            null,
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
                          errorText: _controller.phoneError,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ───── كلمة المرور ─────
                  TextField(
                    controller: _passController,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      hintText: '********',
                      errorText: _controller.passError,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () =>
                            setState(() => _obscure = !_obscure),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // ───── زر تسجيل الدخول ─────
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: _controller.isButtonEnabled
                            ? AppGradients.primaryButton
                            : null,
                        color: _controller.isButtonEnabled
                            ? null
                            : AppColors.fieldBg,
                        boxShadow: _controller.isButtonEnabled
                            ? [
                                BoxShadow(
                                  color: AppColors.btnStart.withValues(
                                    alpha: 0.3,
                                  ),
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
                        onPressed: _controller.isButtonEnabled
                            ? () => _controller.login(
                                  _phoneController.text.trim(),
                                  _passController.text,
                                )
                            : null,
                        child: _controller.isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'تسجيل الدخول',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: _controller.isButtonEnabled
                                      ? Colors.white
                                      : AppColors.textGrey.withValues(
                                          alpha: 0.5,
                                        ),
                                ),
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  GestureDetector(
                    onTap: _controller.onForgotPasswordPressed,
                    child: const Text('نسيت كلمة المرور؟'),
                  ),

                  const SizedBox(height: 12),

                  GestureDetector(
                    onTap: _controller.onCreateAccountPressed,
                    child: const Text('إنشاء حساب جديد'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}