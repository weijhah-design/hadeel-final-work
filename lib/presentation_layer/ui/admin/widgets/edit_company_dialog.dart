
import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';

class EditCompanyDialog extends StatefulWidget {
  const EditCompanyDialog({
    super.key,
    required this.companyName,
    required this.email,
    required this.phoneNumber,
    required this.commercialRegistrationNumber,
    required this.onSave,
  });

  final String companyName;
  final String email;
  final String phoneNumber;
  final String commercialRegistrationNumber;
  final Future<void> Function({
    required String companyName,
    required String email,
    required String phoneNumber,
    required String commercialRegistrationNumber,
  }) onSave;

  @override
  State<EditCompanyDialog> createState() => _EditCompanyDialogState();
}

class _EditCompanyDialogState extends State<EditCompanyDialog> {
  late final TextEditingController _companyNameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _commercialRegisterCtrl;

  bool _isLoading = false;
  bool _enabled = false;

  String? _phoneError;
  String? _emailError;

  @override
  void initState() {
    super.initState();

    final rawPhone = widget.phoneNumber;
    final localPhone = rawPhone.startsWith('+966')
        ? rawPhone.substring(4)
        : rawPhone.replaceFirst(RegExp(r'^0'), '');

    _companyNameCtrl = TextEditingController(text: widget.companyName);
    _phoneCtrl = TextEditingController(text: localPhone);
    _emailCtrl = TextEditingController(text: widget.email);
    _commercialRegisterCtrl =
        TextEditingController(text: widget.commercialRegistrationNumber);

    for (final controller in [
      _companyNameCtrl,
      _phoneCtrl,
      _emailCtrl,
      _commercialRegisterCtrl,
    ]) {
      controller.addListener(_validate);
    }

    _validate();
  }

  @override
  void dispose() {
    for (final controller in [
      _companyNameCtrl,
      _phoneCtrl,
      _emailCtrl,
      _commercialRegisterCtrl,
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

      _enabled = _companyNameCtrl.text.trim().length >= 2 &&
          phone.isNotEmpty &&
          _phoneError == null &&
          email.isNotEmpty &&
          _emailError == null &&
          _commercialRegisterCtrl.text.trim().isNotEmpty;
    });
  }

  Future<void> _submit() async {
    if (!_enabled || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      await widget.onSave(
        companyName: _companyNameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phoneNumber: '+966${_phoneCtrl.text.trim()}',
        commercialRegistrationNumber: _commercialRegisterCtrl.text.trim(),
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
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
    String? errorText,
    int? maxLength,
    bool ltr = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'تعديل بيانات الشركة',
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
                'عدلي بيانات الشركة ثم اضغطي حفظ التعديلات',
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
                            'حفظ التعديلات',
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
    );
  }
}