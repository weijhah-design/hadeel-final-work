// ╔══════════════════════════════════════════════════════════════════════╗
// ║  صفحة إدخال رقم الهاتف (Phone Entry Page)                          ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذه الصفحة هي نقطة البداية لعملية إنشاء حساب جديد.                ║
// ║  المستخدم يدخل رقم جواله السعودي (9 أرقام بدون الصفر)              ║
// ║  ثم يضغط على زر "إرسال رمز التحقق" ليتم إرسال رسالة SMS          ║
// ║  تحتوي على رمز OTP للتحقق من ملكية الرقم.                         ║
// ║                                                                    ║
// ║  التدفق: PhoneEntryPage → OtpPage → CompleteInfoPage               ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';
import 'otp_page.dart';
import 'login_page.dart';
import '../controllers/auth_controller.dart';

class PhoneEntryPage extends StatefulWidget {
  const PhoneEntryPage({super.key});

  @override
  State<PhoneEntryPage> createState() => _PhoneEntryPageState();
}

class _PhoneEntryPageState extends State<PhoneEntryPage> {
  // ── المتغيرات الأساسية ──
  final AuthController _authController = AuthController(); // المتحكم في عمليات المصادقة
  final _phoneController = TextEditingController(); // للتحكم في حقل إدخال رقم الهاتف
  bool _isButtonEnabled = false; // هل زر الإرسال مفعّل؟ (يتفعل فقط عند إدخال رقم صحيح)

  @override
  void initState() {
    super.initState();
    // ── ربط المستمعين ──
    // كل ما يتغير النص في الحقل → نتحقق من صحة الرقم
    _phoneController.addListener(_validateInput);
    // كل ما يتغير حالة المصادقة (مثلاً: تم إرسال OTP بنجاح) → نتفاعل مع الحدث
    _authController.addListener(_onAuthUpdate);
  }

  /// ── الاستجابة لأحداث المصادقة ──
  /// عندما يتم إرسال الرمز بنجاح، المتحكم يطلق حدث "navigateToOtp"
  /// فنأخذ المستخدم إلى صفحة إدخال الرمز (OtpPage)
  void _onAuthUpdate() {
    if (!mounted) return; // حماية: لا نعدّل الواجهة إذا الصفحة مُغلقة
    if (_authController.navigationEvent == AuthNavigationEvent.navigateToOtp) {
      final vId = _authController.verificationId ?? ''; // معرّف التحقق من Firebase
      _authController.consumeNavigationEvent(); // نستهلك الحدث حتى لا يتكرر
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpPage(
          phoneNumber: _phoneController.text.trim(), // ✅ الإصلاح
          verificationId: vId,                       // ✅ الإصلاح
        ),
        ),
      );
    }
    setState(() {}); // نحدّث الواجهة لعرض حالة التحميل أو الأخطاء
  }

  String? _phoneError; // رسالة خطأ التحقق من الرقم (null = لا يوجد خطأ)

  /// ── التحقق من صحة رقم الهاتف ──
  /// يتم استدعاؤها تلقائياً مع كل حرف يكتبه المستخدم
  /// الشروط المطلوبة:
  ///   1. أن يتكون من أرقام فقط (بدون حروف أو رموز)
  ///   2. أن يكون بالضبط 9 أرقام
  ///   3. أن لا يبدأ بصفر (لأن +966 هي البادئة)
  /// مثال صحيح: 512345678 → سيصبح +966512345678
  void _validateInput() {
    setState(() {
      String phone = _phoneController.text.trim();

      if (phone.isNotEmpty) {
        bool isDigits = RegExp(r'^[0-9]+$').hasMatch(phone); // هل كلها أرقام؟
        bool isLength = phone.length == 9; // هل الطول 9؟
        bool noLeadingZero = !phone.startsWith('0'); // هل لا يبدأ بصفر؟

        if (!isDigits || !isLength || !noLeadingZero) {
          _phoneError = 'رقم الهاتف يجب أن يتكون من 9 أرقام بدون الصفر';
        } else {
          _phoneError = null; // الرقم صحيح
        }
      } else {
        _phoneError = null; // الحقل فارغ، لا نعرض خطأ
      }

      // الزر يتفعل فقط إذا الحقل ليس فارغاً ولا يوجد خطأ
      _isButtonEnabled =
          _phoneController.text.isNotEmpty && _phoneError == null;
    });
  }

  @override
  void dispose() {
    // ── تنظيف الموارد عند إغلاق الصفحة ──
    _authController.removeListener(_onAuthUpdate); // إزالة المستمع لمنع تسريب الذاكرة
    _phoneController.dispose(); // تحرير المتحكم في الحقل النصي
    super.dispose();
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

                  // ── العنوان ──
                  const Text(
                    'إنشاء حساب جديد',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    'أدخل رقم جوالك لتلقي رمز التحقق',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.black.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 40),

                  // ── رقم الجوال (label) ──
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

                  // ── حقل الرقم مع +966 ──
                  Directionality(
                    textDirection:
                        TextDirection.ltr, // Force LTR for this widget
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.fieldBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        textAlign: TextAlign.left,
                        style: const TextStyle(
                          fontSize: 16,
                          color: AppColors.textDark,
                        ),
                        maxLength: 9, // Limit typing to 9
                        buildCounter:
                            (
                              context, {
                              required currentLength,
                              required isFocused,
                              required maxLength,
                            }) => null, // Hide counter
                        decoration: InputDecoration(
                          hintText: '5xxxxxxxx',
                          hintStyle: TextStyle(
                            color: AppColors.textGrey.withValues(alpha: 0.5),
                          ),
                          prefixIcon: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('🇸🇦', style: TextStyle(fontSize: 18)),
                                SizedBox(width: 6),
                                Text(
                                  '+966',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          errorText: _authController.phoneError ?? _phoneError,
                          errorMaxLines: 2,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // ── زر إرسال رمز التحقق ──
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
                        // ── عند الضغط: يرسل الرقم للمتحكم ليبدأ عملية إرسال OTP ──
                        // الزر يعمل فقط إذا: الرقم صحيح + لا يوجد تحميل حالياً
                        onPressed: _isButtonEnabled && !_authController.isLoading
                            ? () {
                                _authController.sendPhoneOtp(_phoneController.text.trim());
                              }
                            : null,
                        child: _authController.isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'إرسال رمز التحقق',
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

                  const SizedBox(height: 24),

                  // ── لديك حساب بالفعل؟ ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'لديك حساب بالفعل؟',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.black.withValues(alpha: 0.55),
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LoginPage(),
                            ),
                          );
                        },
                        child: const Text(
                          'تسجيل دخول',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                    ],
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
