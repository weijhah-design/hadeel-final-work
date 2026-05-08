/*
======================================================================
اسم الملف:
complete_info_page.dart

المسار:
lib/presentation_layer/ui/auth/pages/complete_info_page.dart

الطبقة:
Presentation Layer / Authentication / Pages

الغرض من الصفحة:
هذه الصفحة تمثل مرحلة "إكمال البيانات" بعد نجاح التحقق من رقم الجوال
عبر OTP.

متى يصل المستخدم لهذه الصفحة؟
- بعد أن يدخل رقم جواله
- ثم يستقبل رمز التحقق OTP
- ثم ينجح التحقق من الرمز
- بعدها يتم توجيهه إلى هذه الصفحة لإكمال بيانات التسجيل

ماذا تفعل هذه الصفحة؟
1) تعرض نموذج تسجيل ديناميكي حسب نوع الحساب
   - راكب
   - شركة نقل

2) تجمع البيانات الأساسية المطلوبة لإنشاء الحساب

3) تنفذ تحققًا محليًا (Validation) على المدخلات مثل:
   - البريد الإلكتروني
   - رقم الهوية
   - كلمة المرور
   - تطابق تأكيد كلمة المرور
   - الحقول المطلوبة حسب نوع الحساب

4) تربط الواجهة فعليًا مع AuthController

5) عند الضغط على "إنشاء حساب":
   - إذا كان الحساب "راكب":
       يتم استدعاء register(...)
   - إذا كان الحساب "شركة نقل":
       يتم استدعاء registerCompany(...)
       لكن فقط بالبيانات الأساسية المطلوبة في هذه المرحلة

6) عند نجاح التسجيل:
   - يتم الانتقال إلى صفحة تسجيل الدخول

ملاحظات معمارية مهمة:
- هذه الصفحة لا تقوم بإنشاء الحساب بنفسها مباشرة
  بل تعتمد على AuthController ليقوم بمنطق التسجيل وربط Firebase/Firestore
- الصفحة مسؤولة عن UI + Validation + تمرير البيانات فقط
- البيانات الثانوية الخاصة بالشركة لا تظهر هنا
  بل يمكن إكمالها لاحقًا في صفحة منفصلة مثل "إكمال ملف الشركة"
======================================================================
*/

import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../controllers/auth_controller.dart';
import 'login_page.dart';

class CompleteInfoPage extends StatefulWidget {
  const CompleteInfoPage({super.key, required this.phoneNumber});

  /// رقم الجوال القادم من صفحة OTP بعد نجاح التحقق
  final String phoneNumber;

  @override
  State<CompleteInfoPage> createState() => _CompleteInfoPageState();
}

class _CompleteInfoPageState extends State<CompleteInfoPage> {
  /*
  ======================================================================
  المتحكم المسؤول عن تنفيذ منطق التسجيل الفعلي
  ======================================================================
  */
  final AuthController _controller = AuthController();

  /*
  ======================================================================
  متحكمات النصوص الخاصة بالبيانات المشتركة
  ======================================================================
  */
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  /*
  ======================================================================
  متحكمات النصوص الخاصة بالشركة
  ======================================================================
  هذه الحقول تظهر فقط إذا كان نوع الحساب "شركة نقل"
  */
  final _companyNameController = TextEditingController();
  final _commercialRegController = TextEditingController();
  final _licenseController = TextEditingController();

  /*
  ======================================================================
  القيم المختارة من القوائم المنسدلة
  ======================================================================
  */
  String? _accountType;
  String? _city;
  String? _district;

  /*
  ======================================================================
  متغيرات عرض/إخفاء كلمة المرور
  ======================================================================
  */
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  /*
  ======================================================================
  هل زر "إنشاء حساب" مفعّل؟
  ======================================================================
  يتم تفعيله فقط عندما تكون البيانات الأساسية صحيحة ومكتملة
  */
  bool _isButtonEnabled = false;

  /*
  ======================================================================
  القوائم المستخدمة في الواجهة
  ======================================================================
  */
  final List<String> _accountTypes = ['راكب', 'شركة نقل'];
  final List<String> _cities = ['الرياض', 'جدة', 'مكة', 'المدينة', 'الدمام'];
  final List<String> _districts = ['حي الرياض', 'حي الحمدانية', 'حي طيبة'];

  /*
  ======================================================================
  رسائل الأخطاء المحلية الخاصة بالواجهة
  ======================================================================
  */
  String? _emailError;
  String? _idError;
  String? _passError;
  String? _confirmPassError;
  String? _companyNameError;
  String? _commercialRegError;
  String? _licenseError;

  @override
  void initState() {
    super.initState();

    /*
    ====================================================================
    ربط المستمعين
    ====================================================================
    أي تغيير في الحقول يعيد تنفيذ التحقق المحلي للنموذج
    */
    _nameController.addListener(_validateForm);
    _emailController.addListener(_validateForm);
    _idController.addListener(_validateForm);
    _passwordController.addListener(_validateForm);
    _confirmPasswordController.addListener(_validateForm);

    _companyNameController.addListener(_validateForm);
    _commercialRegController.addListener(_validateForm);
    _licenseController.addListener(_validateForm);

    /*
    ====================================================================
    الاستماع لتغيرات الكنترولر
    ====================================================================
    نستخدمه لمعرفة:
    - هل انتهى التسجيل بنجاح؟
    - هل يوجد خطأ يجب عرضه؟
    - هل هناك انتقال لصفحة أخرى؟
    */
    _controller.addListener(_onControllerUpdate);
  }

  @override
  void dispose() {
    /*
    ====================================================================
    تنظيف الموارد عند إغلاق الصفحة
    ====================================================================
    */
    _controller.removeListener(_onControllerUpdate);

    _nameController.dispose();
    _emailController.dispose();
    _idController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    _companyNameController.dispose();
    _commercialRegController.dispose();
    _licenseController.dispose();

    super.dispose();
  }

  /*
  ======================================================================
  _onControllerUpdate
  ======================================================================

  الغرض:
  متابعة أي تغيّر قادم من AuthController والتفاعل معه داخل الواجهة.

  ماذا تعالج هذه الدالة؟
  1) نجاح التسجيل:
     - إذا أطلق الكنترولر حدث navigateToLogin
       نعرض رسالة نجاح
       ثم ننتقل إلى صفحة تسجيل الدخول

  2) الأخطاء:
     - إذا أعاد الكنترولر رسالة خطأ
       نعرضها للمستخدم داخل SnackBar

  3) تحديث الواجهة:
     - نعيد بناء الصفحة لإظهار loader أو تعطيل الأزرار أثناء التنفيذ
  */
  void _onControllerUpdate() {
    if (!mounted) return;

    if (_controller.navigationEvent == AuthNavigationEvent.navigateToLogin) {
      _controller.consumeNavigationEvent();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إنشاء الحساب بنجاح، يمكنك الآن تسجيل الدخول'),
          backgroundColor: AppColors.green,
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
      return;
    }

    if (_controller.passError != null && _controller.passError!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_controller.passError!),
            backgroundColor: Colors.redAccent,
          ),
        );
      });
    }

    setState(() {});
  }

  /*
  ======================================================================
  _validateForm
  ======================================================================

  الغرض:
  تنفيذ التحقق المحلي على جميع المدخلات قبل السماح بإنشاء الحساب.

  ماذا تتحقق هذه الدالة؟
  - صحة البريد الإلكتروني
  - صحة رقم الهوية
  - قوة كلمة المرور
  - تطابق تأكيد كلمة المرور
  - اكتمال الحقول المشتركة
  - اكتمال الحقول الأساسية للشركة إذا كان نوع الحساب "شركة نقل"

  المخرجات:
  - تعبئة رسائل الخطأ المناسبة لكل حقل
  - تفعيل أو تعطيل زر "إنشاء حساب"
  */
  void _validateForm() {
    setState(() {
      final email = _emailController.text.trim();
      final id = _idController.text.trim();
      final pass = _passwordController.text;
      final confirm = _confirmPasswordController.text;
      final fullName = _nameController.text.trim();

      /*
      ==================================================================
      التحقق من البريد الإلكتروني
      ==================================================================
      */
      if (email.isNotEmpty) {
        final isValidEmail = RegExp(
          r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+\-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+",
        ).hasMatch(email);

        _emailError = isValidEmail ? null : 'يرجى إدخال بريد إلكتروني صالح';
      } else {
        _emailError = null;
      }

      /*
      ==================================================================
      التحقق من رقم الهوية الوطنية
      ==================================================================
      */
      if (id.isNotEmpty) {
        final isDigits = RegExp(r'^[0-9]+$').hasMatch(id);
        final isLength = id.length == 10;

        if (!isDigits || !isLength) {
          _idError = 'رقم الهوية يجب أن يتكون من 10 أرقام';
        } else {
          _idError = null;
        }
      } else {
        _idError = null;
      }

      /*
      ==================================================================
      التحقق من كلمة المرور
      ==================================================================
      الشروط الحالية:
      - 8 أحرف على الأقل
      - تحتوي على حرف
      - تحتوي على رقم
      */
      if (pass.isNotEmpty) {
        final hasMinLength = pass.length >= 8;
        final hasLetter = RegExp(r'[a-zA-Z]').hasMatch(pass);
        final hasNumber = RegExp(r'[0-9]').hasMatch(pass);

        if (!hasMinLength || !hasLetter || !hasNumber) {
          _passError =
              'كلمة المرور يجب أن تحتوي على 8 أحرف على الأقل وتتضمن رقمًا';
        } else {
          _passError = null;
        }
      } else {
        _passError = null;
      }

      /*
      ==================================================================
      التحقق من تطابق تأكيد كلمة المرور
      ==================================================================
      */
      if (confirm.isNotEmpty) {
        _confirmPassError =
            confirm != pass ? 'كلمة المرور غير متطابقة' : null;
      } else {
        _confirmPassError = null;
      }

      /*
      ==================================================================
      التحقق من الحقول الأساسية للشركة
      ==================================================================
      تظهر فقط إذا كان نوع الحساب "شركة نقل"
      */
      if (_accountType == 'شركة نقل') {
        final companyName = _companyNameController.text.trim();
        final commercialReg = _commercialRegController.text.trim();
        final license = _licenseController.text.trim();

        _companyNameError =
            companyName.isEmpty ? 'اسم الشركة مطلوب' : null;

        _commercialRegError =
            commercialReg.isEmpty ? 'رقم السجل التجاري مطلوب' : null;

        _licenseError =
            license.isEmpty ? 'رقم رخصة النقل مطلوب' : null;
      } else {
        _companyNameError = null;
        _commercialRegError = null;
        _licenseError = null;
      }

      /*
      ==================================================================
      التحقق العام من الحقول المشتركة
      ==================================================================
      */
      final validAccount = _accountType != null;
      final validCity = _city != null;
      final validDistrict = _district != null;
      final validName = fullName.length >= 3;

      /*
      ==================================================================
      هل نوع الحساب شركة؟
      ==================================================================
      */
      final isCompany = _accountType == 'شركة نقل';

      /*
      ==================================================================
      التحقق النهائي لحقول الشركة الأساسية
      ==================================================================
      */
      final validCompanyFields = !isCompany ||
          (_companyNameController.text.trim().isNotEmpty &&
              _commercialRegController.text.trim().isNotEmpty &&
              _licenseController.text.trim().isNotEmpty &&
              _companyNameError == null &&
              _commercialRegError == null &&
              _licenseError == null);

      /*
      ==================================================================
      تفعيل الزر فقط إذا اكتمل كل شيء بشكل صحيح
      ==================================================================
      */
      _isButtonEnabled =
          validAccount &&
          validCity &&
          validDistrict &&
          validName &&
          email.isNotEmpty &&
          _emailError == null &&
          id.isNotEmpty &&
          _idError == null &&
          pass.isNotEmpty &&
          _passError == null &&
          confirm.isNotEmpty &&
          _confirmPassError == null &&
          validCompanyFields;
    });
  }

  /*
  ======================================================================
  _submit
  ======================================================================

  الغرض:
  تنفيذ عملية التسجيل الفعلية عند الضغط على زر "إنشاء حساب".

  كيف تعمل؟
  1) تحدد نوع الحساب المختار من الواجهة
  2) إذا كان راكب:
     تستدعي register(...)
  3) إذا كان شركة:
     تستدعي registerCompany(...)
     لكن فقط بالبيانات الأساسية المطلوبة في هذه المرحلة

  لماذا coverageAreas / bankName / accountNumber / price أرسلت بقيم افتراضية؟
  - لأننا اتفقنا أن هذه الصفحة مخصصة للبيانات الأساسية فقط
  - أما البيانات الثانوية فيمكن إكمالها لاحقًا في صفحة مخصصة
  */
  Future<void> _submit() async {
    if (!_isButtonEnabled || _controller.isLoading) return;

    final selectedRole = _accountType == 'راكب' ? 'PASSENGER' : 'COMPANY';

    if (selectedRole == 'PASSENGER') {
      await _controller.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        id: _idController.text.trim(),
        role: selectedRole,
        city: _city!,
        district: _district!,
        phone: widget.phoneNumber.trim(),
      );
    } else {
      await _controller.registerCompany(
        representativeName: _nameController.text.trim(),
        nationalId: _idController.text.trim(),
        phone: widget.phoneNumber.trim(),
        password: _passwordController.text,
        companyName: _companyNameController.text.trim(),
        commercialRegNumber: _commercialRegController.text.trim(),
        transportLicenseNumber: _licenseController.text.trim(),
        email: _emailController.text.trim(),
        city: _city!,
        coverageAreas: const [],
        bankName: '',
        accountNumber: '',
        price: '0',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    /*
    ====================================================================
    هل المستخدم اختار شركة؟
    ====================================================================
    نستخدم هذا المتغير لتحديد هل نظهر حقول الشركة الأساسية أم لا
    */
    final isCompany = _accountType == 'شركة نقل';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: AppColors.textDark,
            ),
            onPressed: _controller.isLoading ? null : () => Navigator.pop(context),
          ),
          title: const Text(
            'أكمل معلوماتك',
            style: TextStyle(
              color: AppColors.textDark,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Text(
                  'املأ البيانات المطلوبة لإنشاء حسابك',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textGrey.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 32),

                /*
                ==========================================================
                نوع الحساب
                ==========================================================
                عند تغييره نعيد التحقق من النموذج ونبدّل الحقول الظاهرة
                */
                AppDropdownField(
                  label: 'نوع الحساب',
                  hint: 'اختر نوع الحساب',
                  value: _accountType,
                  items: _accountTypes,
                  onChanged: (v) {
  if (v == null) return;
  setState(() => _accountType = v);
  _validateForm();
},
                ),

                const SizedBox(height: 18),

                /*
                ==========================================================
                الاسم الكامل / اسم المندوب
                ==========================================================
                هذا الحقل مشترك:
                - للراكب: الاسم الكامل
                - للشركة: اسم الممثل / المندوب
                */
                AppTextField(
                  label: isCompany ? 'اسم  المسؤول' : 'الاسم الكامل',
                  hint: isCompany
                      ? 'أدخل اسم  المسؤول'
                      : 'أدخل اسمك الكامل',
                  controller: _nameController,
                ),

                /*
                ==========================================================
                حقول الشركة الأساسية
                ==========================================================
                تظهر فقط إذا كان الحساب "شركة نقل"
                */
                if (isCompany) ...[
                  const SizedBox(height: 18),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'اسم الشركة',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _companyNameController,
                        enabled: !_controller.isLoading,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textDark,
                        ),
                        decoration: InputDecoration(
                          hintText: 'أدخل اسم الشركة',
                          hintStyle: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textHint,
                          ),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          errorText: _companyNameError,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'رقم السجل التجاري',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _commercialRegController,
                        enabled: !_controller.isLoading,
                        keyboardType: TextInputType.text,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textDark,
                        ),
                        decoration: InputDecoration(
                          hintText: 'أدخل رقم السجل التجاري',
                          hintStyle: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textHint,
                          ),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          errorText: _commercialRegError,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'رقم رخصة النقل',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _licenseController,
                        enabled: !_controller.isLoading,
                        keyboardType: TextInputType.text,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textDark,
                        ),
                        decoration: InputDecoration(
                          hintText: 'أدخل رقم رخصة النقل',
                          hintStyle: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textHint,
                          ),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          errorText: _licenseError,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 18),

                /*
                ==========================================================
                المدينة
                ==========================================================
                */
                AppDropdownField(
                  label: 'اختر المدينة',
                  hint: 'اختر المدينة',
                  value: _city,
                  items: _cities,
                  onChanged: (v) {
  if (v == null) return;
  setState(() => _city = v);
  _validateForm();
},
                ),

                const SizedBox(height: 18),

                /*
                ==========================================================
                الحي
                ==========================================================
                يبقى موجودًا الآن للحسابين للحفاظ على التصميم الحالي
                ويمكن لاحقًا استبداله للشركة بمناطق التغطية إن أردتِ
                */
                AppDropdownField(
                  label: isCompany ? 'الحي الرئيسي' : 'اختر الحي',
                  hint: isCompany ? 'اختر الحي الرئيسي' : 'اختر الحي',
                  value: _district,
                  items: _districts,
                  onChanged: (v) {
  if (v == null) return;
                          setState(() => _district = v);
                          _validateForm();
                        },
                ),

                const SizedBox(height: 18),

                /*
                ==========================================================
                البريد الإلكتروني
                ==========================================================
                */
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'البريد الإلكتروني',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      enabled: !_controller.isLoading,
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.textDark,
                      ),
                      decoration: InputDecoration(
                        hintText: 'example@email.com',
                        hintStyle: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textHint,
                        ),
                        filled: true,
                        fillColor: AppColors.fieldBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        errorText: _emailError,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                /*
                ==========================================================
                رقم الهوية الوطنية
                ==========================================================
                */
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCompany ? 'رقم هوية المسؤول' : 'رقم الهوية الوطنية',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _idController,
                      keyboardType: TextInputType.number,
                      enabled: !_controller.isLoading,
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.textDark,
                      ),
                      maxLength: 10,
                      buildCounter: (
                        context, {
                        required currentLength,
                        required isFocused,
                        required maxLength,
                      }) =>
                          null,
                      decoration: InputDecoration(
                        hintText: isCompany
                            ? 'أدخل رقم هوية المسؤول'
                            : 'ادخل رقم هويتك الوطنية',
                        hintStyle: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textHint,
                        ),
                        filled: true,
                        fillColor: AppColors.fieldBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        errorText: _idError,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                /*
                ==========================================================
                كلمة المرور
                ==========================================================
                */
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'كلمة المرور',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      enabled: !_controller.isLoading,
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
                          onPressed: _controller.isLoading
                              ? null
                              : () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        errorText: _passError,
                        errorMaxLines: 2,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                /*
                ==========================================================
                تأكيد كلمة المرور
                ==========================================================
                */
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'تأكيد كلمة المرور',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirm,
                      enabled: !_controller.isLoading,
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
                          onPressed: _controller.isLoading
                              ? null
                              : () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        errorText: _confirmPassError,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                /*
                ==========================================================
                زر إنشاء الحساب
                ==========================================================
                - يظهر Loader أثناء التنفيذ
                - يتعطل إذا كانت البيانات غير مكتملة
                - يستدعي _submit لتنفيذ التسجيل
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
                      onPressed: _isButtonEnabled && !_controller.isLoading
                          ? _submit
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
                              'إنشاء حساب',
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
