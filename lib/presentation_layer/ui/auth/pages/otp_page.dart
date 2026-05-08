 //عند النشر فقط غيري هذا الى رقم 6 
 // static const int _otpLength = 4;
//-----------------------------------------------------------

// ╔══════════════════════════════════════════════════════════════════════╗
// ║  صفحة رمز التحقق (OTP Page)                                        ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذه الصفحة تستقبل المستخدم بعد إدخال رقم الجوال وإرسال رمز OTP.  ║
// ║                                                                    ║
// ║  الغرض من الصفحة:                                                  ║
// ║    1) السماح للمستخدم بإدخال رمز التحقق                           ║
// ║    2) التحقق من الرمز عبر AuthController                          ║
// ║    3) توجيه المستخدم إلى الصفحة المناسبة بعد نجاح التحقق         ║
// ║                                                                    ║
// ║  في وضع النشر الحقيقي Deployment Mode:                            ║
// ║    - Firebase يرسل SMS حقيقية                                      ║
// ║    - رمز OTP يتكون غالبًا من 6 أرقام                              ║
// ║    - يتم التحقق باستخدام verificationId القادم من Firebase        ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../shared/theme/app_theme.dart';
import '../controllers/auth_controller.dart';
import 'complete_info_page.dart';
import 'new_password_page.dart';

class OtpPage extends StatefulWidget {
  const OtpPage({
    super.key,
    required this.phoneNumber,
    required this.verificationId,
    this.isResetPassword = false,
  });

  final String phoneNumber;
  final String verificationId;
  final bool isResetPassword;

  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  final AuthController _authController = AuthController();

  /*
  ============================================================
  Deployment Mode:
  Firebase Phone Auth يستخدم OTP من 6 أرقام.
  وضعنا الرقم كثابت حتى لو احتجنا نغيره لاحقًا يكون التعديل من مكان واحد.
  ============================================================
  */

  //عند النشر فقط غيري هذا الى رقم 6 
  static const int _otpLength = 4;

  final List<TextEditingController> _controllers = List.generate(
    _otpLength,
    (_) => TextEditingController(),
  );

  final List<FocusNode> _focusNodes = List.generate(
    _otpLength,
    (_) => FocusNode(),
  );

  bool _isButtonEnabled = false;
  int _secondsRemaining = 60;
  bool _canResend = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    /*
    ربط verificationId القادم من صفحة إدخال الجوال.
    هذا المعرّف ضروري للتحقق الحقيقي من Firebase OTP.
    */
    _authController.setVerificationId(widget.verificationId);

    _startTimer();

    for (final c in _controllers) {
      c.addListener(_checkOtp);
    }

    _authController.addListener(_onAuthUpdate);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _authController.removeListener(_onAuthUpdate);

    for (final c in _controllers) {
      c.dispose();
    }

    for (final f in _focusNodes) {
      f.dispose();
    }

    super.dispose();
  }

  void _onAuthUpdate() {
    if (!mounted) return;

    if (_authController.navigationEvent ==
        AuthNavigationEvent.navigateToCompleteInfo) {
      _authController.consumeNavigationEvent();

      if (widget.isResetPassword) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => NewPasswordPage(
              phoneNumber: widget.phoneNumber,
            ),
          ),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CompleteInfoPage(
              phoneNumber: widget.phoneNumber,
            ),
          ),
        );
      }
    }

    setState(() {});
  }

  void _startTimer() {
    _timer?.cancel();

    _secondsRemaining = 60;
    _canResend = false;

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;

      if (_secondsRemaining > 0) {
        setState(() {
          _secondsRemaining--;
        });
      } else {
        setState(() {
          _canResend = true;
        });
        timer.cancel();
      }
    });
  }

  void _checkOtp() {
    final otp = _controllers.map((e) => e.text).join();

    setState(() {
      _isButtonEnabled = otp.length == _otpLength;
    });
  }

  void _onChanged(String value, int index) {
    if (value.length == 1 && index < _otpLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    _checkOtp();
  }

  void _submitOtp() {
    if (!_isButtonEnabled || _authController.isLoading) return;

    final otp = _controllers.map((e) => e.text).join();

    /*
    في Deployment Mode:
    لا يوجد كود ثابت مثل 1234.
    الرمز المدخل يُرسل إلى Firebase للتحقق الحقيقي.
    */
    _authController.verifyPhoneOtp(otp);
  }

  Future<void> _resendOtp() async {
    if (!_canResend || _authController.isLoading) return;

    /*
    مهم:
    عند إعادة الإرسال، Firebase يعطي verificationId جديد.
    لذلك AuthController.sendPhoneOtp هو المسؤول عن تحديث verificationId داخله
    من خلال onCodeSent.
    */
debugPrint("OTP SENT TO: ${widget.phoneNumber}");
await _authController.sendPhoneOtp(widget.phoneNumber);
    for (final c in _controllers) {
      c.clear();
    }

    _focusNodes.first.requestFocus();
    _isButtonEnabled = false;

    _startTimer();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم إعادة إرسال الرمز'),
        backgroundColor: AppColors.green,
      ),
    );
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
                    'تحقق من رقم الجوال',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    'أدخل رمز التحقق المكوّن من 6 أرقام الذي أرسلناه إلى جوالك',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.black.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 40),

                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_otpLength, (i) {
                        return Container(
                          width: 46,
                          height: 58,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          child: TextField(
                            controller: _controllers[i],
                            focusNode: _focusNodes[i],
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            maxLength: 1,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              counterText: '',
                              filled: true,
                              fillColor: AppColors.fieldBg,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.btnStart,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            onChanged: (val) => _onChanged(val, i),
                          ),
                        );
                      }),
                    ),
                  ),

                  const SizedBox(height: 32),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient:
                            _isButtonEnabled ? AppGradients.primaryButton : null,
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
                        onPressed:
                            _isButtonEnabled && !_authController.isLoading
                                ? _submitOtp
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
                                'تأكيد',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: _isButtonEnabled
                                      ? Colors.white
                                      : AppColors.textGrey.withValues(
                                          alpha: 0.5,
                                        ),
                                ),
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  GestureDetector(
                    onTap: _canResend && !_authController.isLoading
                        ? _resendOtp
                        : null,
                    child: Text(
                      _canResend
                          ? 'إعادة إرسال الرمز'
                          : 'إعادة إرسال الرمز خلال $_secondsRemaining ثانية',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _canResend
                            ? AppColors.textDark
                            : Colors.black.withValues(alpha: 0.3),
                      ),
                    ),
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