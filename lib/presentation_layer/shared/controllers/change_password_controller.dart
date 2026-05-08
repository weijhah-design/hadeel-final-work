// استيراد مكتبة فلاتر والربط مع بوابة الخدمات (ApiGateway)
import 'package:flutter/material.dart';
import '../../../api_gateway/gateway.dart';

// متحكم لتغيير كلمة المرور يستخدم نمط ChangeNotifier لتحديث الواجهة
class ChangePasswordController with ChangeNotifier {
  final ApiGateway _api = ApiGateway.instance; // بوابة الخدمات للتعامل مع قاعدة البيانات

  // متحكمات حقول النص لإدخال كلمات المرور
  final TextEditingController currentPasswordController = TextEditingController();
  final TextEditingController newPasswordController = TextEditingController();
  final TextEditingController confirmPasswordController = TextEditingController();

  bool _isLoading = false; // هل العملية جارية حالياً؟
  bool get isLoading => _isLoading;

  String? _errorMessage; // تخزين رسائل الخطأ
  String? get errorMessage => _errorMessage;

  String? _successMessage; // تخزين رسائل النجاح
  String? get successMessage => _successMessage;

  // حالات إخفاء أو إظهار كلمات المرور (رموز نجوم أو نص عادي)
  bool _obscureCurrent = true;
  bool get obscureCurrent => _obscureCurrent;

  bool _obscureNew = true;
  bool get obscureNew => _obscureNew;

  bool _obscureConfirm = true;
  bool get obscureConfirm => _obscureConfirm;

  // دوال لتبديل حالة الإخفاء/الإظهار للحقول الثلاثة
  void toggleObscureCurrent() {
    _obscureCurrent = !_obscureCurrent;
    notifyListeners();
  }

  void toggleObscureNew() {
    _obscureNew = !_obscureNew;
    notifyListeners();
  }

  void toggleObscureConfirm() {
    _obscureConfirm = !_obscureConfirm;
    notifyListeners();
  }

  // مسح رسائل الخطأ والنجاح من الذاكرة
  void clearMessages() {
    if (_errorMessage != null || _successMessage != null) {
      _errorMessage = null;
      _successMessage = null;
      notifyListeners();
    }
  }

  // الدالة الأساسية لتنفيذ عملية تغيير كلمة المرور
  Future<bool> changePassword() async {
    final currentPass = currentPasswordController.text;
    final newPass = newPasswordController.text;
    final confirmPass = confirmPasswordController.text;

    // 1) التحقق من تعبئة جميع الحقول
    if (currentPass.isEmpty || newPass.isEmpty || confirmPass.isEmpty) {
      _errorMessage = 'يرجى تعبئة جميع الحقول';
      notifyListeners();
      return false;
    }

    // 2) التحقق من طول كلمة المرور الجديدة
    if (newPass.length < 8) {
      _errorMessage = 'كلمة المرور الجديدة يجب أن تكون 8 أحرف على الأقل';
      notifyListeners();
      return false;
    }

    // 3) التحقق من وجود حروف وأرقام
    bool hasLetter = RegExp(r'[a-zA-Z]').hasMatch(newPass);
    bool hasNumber = RegExp(r'[0-9]').hasMatch(newPass);

    if (!hasLetter || !hasNumber) {
      _errorMessage = 'كلمة المرور يجب أن تحتوي على حرف واحد ورقم واحد على الأقل';
      notifyListeners();
      return false;
    }

    // 4) التأكد أن الكلمة الجديدة لا تشبه القديمة
    if (newPass == currentPass) {
      _errorMessage = 'كلمة المرور الجديدة يجب أن تكون مختلفة عن الحالية';
      notifyListeners();
      return false;
    }

    // 5) التأكد من تطابق كلمة المرور وتأكيدها
    if (newPass != confirmPass) {
      _errorMessage = 'كلمة المرور الجديدة وتأكيدها غير متطابقين';
      notifyListeners();
      return false;
    }

    _isLoading = true; // بدء التحميل
    _errorMessage = null;
    notifyListeners();

    try {
      // استدعاء دالة تغيير كلمة المرور من بوابة الخدمات
      await _api.changePassword(
        currentPassword: currentPass,
        newPassword: newPass,
      );
      _isLoading = false;
      _successMessage = 'تم تغيير كلمة المرور بنجاح';
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      final errorStr = e.toString().toLowerCase();
      // معالجة الأخطاء الشائعة من نظام التوثيق (Firebase)
      if (errorStr.contains('wrong-password') || errorStr.contains('invalid-credential')) {
        _errorMessage = 'كلمة المرور الحالية المدخلة غير صحيحة';
      } else if (errorStr.contains('requires-recent-login')) {
         _errorMessage = 'يجب تسجيل الدخول مرة أخرى لتغيير كلمة المرور';
      } else if (errorStr.contains('network')) {
         _errorMessage = 'تأكد من اتصالك بالإنترنت';
      } else if (errorStr.contains('user-not-found')) {
         _errorMessage = 'لا يوجد حساب مسجل في أنظمة التوثيق. يرجى إعادة تسجيل الدخول.';
      } else if (errorStr.contains('weak-password')) {
         _errorMessage = 'كلمة المرور المستخدمة ضعيفة جداً.';
      } else if (errorStr.contains('too-many-requests')) {
         _errorMessage = 'محاولات خاطئة كثيرة، يرجى المحاولة لاحقاً.';
      } else {
        _errorMessage = 'خطأ غير متوقع: $e';
      }
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    // تنظيف المتحكمات عند إغلاق الصفحة
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}
