

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../../../../api_gateway/gateway.dart';
import '../../../../microservices/auth_service/data/firebase_auth_service.dart';
import '../../../shared/theme/app_theme.dart';

class AddCompanyDialog extends StatefulWidget {
  const AddCompanyDialog({super.key, this.onSuccess});

  final VoidCallback? onSuccess;

  @override
  State<AddCompanyDialog> createState() => _AddCompanyDialogState();
}

class _AddCompanyDialogState extends State<AddCompanyDialog> {
  final _companyNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _commercialRegisterCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _enabled = false;
  bool _isLoading = false;

  String? _phoneError;
  String? _emailError;
  String? _passError;
  String? _confirmError;

  @override
  void initState() {
    super.initState();

    for (final controller in [
      _companyNameCtrl,
      _phoneCtrl,
      _emailCtrl,
      _commercialRegisterCtrl,
      _passCtrl,
      _confirmCtrl,
    ]) {
      controller.addListener(_validate);
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _companyNameCtrl,
      _phoneCtrl,
      _emailCtrl,
      _commercialRegisterCtrl,
      _passCtrl,
      _confirmCtrl,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  void _validate() {
    setState(() {
      final phone = _phoneCtrl.text.trim();
      _phoneError = phone.isNotEmpty &&
              (!RegExp(r'^[0-9]{9}$').hasMatch(phone) || phone.startsWith('0'))
          ? 'رقم الهاتف يجب أن يتكون من 9 أرقام بدون الصفر'
          : null;

      final email = _emailCtrl.text.trim();
      _emailError = email.isNotEmpty &&
              !RegExp(
                r"^[a-zA-Z0-9.!#$%&'*+\-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+",
              ).hasMatch(email)
          ? 'يرجى إدخال بريد إلكتروني صالح'
          : null;

      final pass = _passCtrl.text;
      _passError = pass.isNotEmpty &&
              (pass.length < 8 ||
                  !RegExp(r'[a-zA-Z]').hasMatch(pass) ||
                  !RegExp(r'[0-9]').hasMatch(pass))
          ? 'كلمة المرور يجب أن تحتوي على 8 أحرف على الأقل وتتضمن رقمًا'
          : null;

      final confirm = _confirmCtrl.text;
      _confirmError = confirm.isNotEmpty && confirm != pass
          ? 'كلمة المرور غير متطابقة'
          : null;

      _enabled = _companyNameCtrl.text.trim().length >= 2 &&
          phone.isNotEmpty &&
          _phoneError == null &&
          email.isNotEmpty &&
          _emailError == null &&
          _commercialRegisterCtrl.text.trim().isNotEmpty &&
          pass.isNotEmpty &&
          _passError == null &&
          confirm.isNotEmpty &&
          _confirmError == null;
    });
  }

  Future<void> _submit() async {
    setState(() => _isLoading = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      final companyName = _companyNameCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final commercialRegistrationNumber =
          _commercialRegisterCtrl.text.trim();
      final password = _passCtrl.text;
      final formattedPhone = '+966${_phoneCtrl.text.trim()}';

      final generatedEmail = '$formattedPhone@weijhah.com';

final user = await ApiGateway.instance.register(
  email: generatedEmail,
  password: password,
);

      if (user == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('فشل إنشاء حساب الشركة'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final uid = user.uid;
      final now = FieldValue.serverTimestamp();

      final passwordHash = FirebaseAuthService.devMode
          ? sha256.convert(utf8.encode(password)).toString()
          : null;

      final userDoc = <String, dynamic>{
        'uid': uid,
        'companyId': uid,
        'name': companyName,
        'fullName': companyName,
        'companyName': companyName,
        'email': email,
        'phone': formattedPhone,
        'phoneNumber': formattedPhone,
        'role': 'COMPANY',
        'status': 'active',
        'approvalStatus': 'approved',
        'canLogin': true,
        'profileImageUrl': '',
        'createdAt': now,
        'updatedAt': now,
        if (passwordHash != null) 'devPasswordHash': passwordHash,
      };

      final companyDoc = <String, dynamic>{
        'uid': uid,
        'companyId': uid,
        'companyName': companyName,
        'commercialRegistrationNumber': commercialRegistrationNumber,
        'email': email,
        'phone': formattedPhone,
        'phoneNumber': formattedPhone,
        'role': 'COMPANY',
        'status': 'active',
        'approvalStatus': 'approved',
        'isActive': true,
        'canLogin': true,
        'rejectionReason': null,
        'profileImageUrl': '',
        'createdAt': now,
        'updatedAt': now,
        'approvedAt': now,
      };

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set(userDoc, SetOptions(merge: true));

      await FirebaseFirestore.instance
          .collection('companies')
          .doc(uid)
          .set(companyDoc, SetOptions(merge: true));

      if (!mounted) return;

      messenger.showSnackBar(
        const SnackBar(
          content: Text('تم إضافة الشركة بنجاح'),
          backgroundColor: AppColors.green,
        ),
      );

      widget.onSuccess?.call();
      Navigator.of(context).pop();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('حدث خطأ: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    bool obscure = false,
    VoidCallback? onToggleObscure,
    String? errorText,
    int? maxLength,
    bool ltr = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      maxLength: maxLength,
      textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
      textAlign: ltr ? TextAlign.left : TextAlign.right,
      buildCounter: maxLength != null
          ? (
              _,
              {
                required currentLength,
                required isFocused,
                required maxLength,
              }
            ) =>
              null
          : null,
      style: const TextStyle(fontSize: 15, color: AppColors.textDark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
        filled: true,
        fillColor: AppColors.fieldBg,
        errorText: errorText,
        errorMaxLines: 2,
        suffixIcon: onToggleObscure != null
            ? IconButton(
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.textGrey,
                  size: 20,
                ),
                onPressed: onToggleObscure,
              )
            : null,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 650),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'إضافة شركة جديدة',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed:
                          _isLoading ? null : () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'سيتم إنشاء حساب للشركة وحفظها كشركة مقبولة مباشرة',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textGrey.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 24),

                _buildLabel('اسم الشركة'),
                _buildInput(
                  controller: _companyNameCtrl,
                  hint: 'اسم الشركة',
                ),
                const SizedBox(height: 16),

                _buildLabel('رقم الجوال (بدون 0)'),
                _buildInput(
                  controller: _phoneCtrl,
                  hint: '5XXXXXXXX',
                  keyboardType: TextInputType.phone,
                  maxLength: 9,
                  errorText: _phoneError,
                  ltr: true,
                ),
                const SizedBox(height: 16),

                _buildLabel('البريد الإلكتروني'),
                _buildInput(
                  controller: _emailCtrl,
                  hint: 'example@email.com',
                  keyboardType: TextInputType.emailAddress,
                  errorText: _emailError,
                  ltr: true,
                ),
                const SizedBox(height: 16),

                _buildLabel('رقم السجل التجاري'),
                _buildInput(
                  controller: _commercialRegisterCtrl,
                  hint: 'رقم السجل التجاري',
                  keyboardType: TextInputType.number,
                  ltr: true,
                ),
                const SizedBox(height: 16),

                _buildLabel('كلمة المرور'),
                _buildInput(
                  controller: _passCtrl,
                  hint: '********',
                  obscure: _obscurePass,
                  onToggleObscure: () {
                    setState(() {
                      _obscurePass = !_obscurePass;
                    });
                  },
                  errorText: _passError,
                ),
                const SizedBox(height: 16),

                _buildLabel('تأكيد كلمة المرور'),
                _buildInput(
                  controller: _confirmCtrl,
                  hint: '********',
                  obscure: _obscureConfirm,
                  onToggleObscure: () {
                    setState(() {
                      _obscureConfirm = !_obscureConfirm;
                    });
                  },
                  errorText: _confirmError,
                ),
                const SizedBox(height: 28),

                SizedBox(
                  height: 52,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient:
                          _enabled && !_isLoading ? AppGradients.primaryButton : null,
                      color: _enabled && !_isLoading ? null : AppColors.fieldBg,
                      boxShadow: _enabled && !_isLoading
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
                      onPressed: _enabled && !_isLoading ? _submit : null,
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
                              'إضافة شركة',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: _enabled
                                    ? Colors.white
                                    : AppColors.textGrey.withValues(alpha: 0.5),
                              ),
                            ),
                    ),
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