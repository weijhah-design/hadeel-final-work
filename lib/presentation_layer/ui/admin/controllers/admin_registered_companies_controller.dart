


import 'package:flutter/material.dart';

import '../../../shared/services/admin_registered_companies_service.dart';
import '../../../../data/models/registered_company_model.dart';

/// كنترولر الشركات المسجلة والمعتمدة في المنصة.
/// يُدير قائمة الشركات النشطة ويُتيح للمسؤول رفضها/حذفها.
class AdminRegisteredCompaniesController extends ChangeNotifier {
  // السيرفس المسؤول عن التواصل مع Firestore
  final AdminRegisteredCompaniesService _service =
      AdminRegisteredCompaniesService();

  // قائمة الشركات المسجلة والنشطة الحالية
  List<RegisteredCompanyModel> companies = [];

  // يُشير إلى ما إذا كانت البيانات قيد التحميل حالياً
  bool isLoading = false;
  // يحتوي على رسالة الخطأ عند الفشل، وإلا يكون null
  String? errorMessage;

  /// تُحمِّل قائمة الشركات المعتمدة والنشطة من Firestore.
  /// تُستخدم عند تحديد فلتر "الشركات المسجلة" في صفحة إدارة الحسابات.
  /// تُطلق notifyListeners مرتين: مرة لإظهار مؤشر التحميل، ومرة لعرض النتائج.
  Future<void> loadRegisteredCompanies() async {
    try {
      isLoading = true;
      errorMessage = null;
      notifyListeners();

      companies = await _service.getRegisteredCompanies();
    } catch (e) {
      errorMessage = e.toString();
      debugPrint('ADMIN REGISTERED COMPANIES CONTROLLER ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// تُنفِّذ رفض/حذف شركة مسجلة عن طريق تغيير حالتها إلى 'rejected' في Firestore.
  /// بعد الرفض تُعيد تحميل قائمة الشركات لتحديث الواجهة.
  /// تُطلق notifyListeners في حالة الخطأ لعرض رسالة الخطأ في الواجهة.
  Future<void> rejectRegisteredCompany(String companyId) async {
    try {
      await _service.rejectRegisteredCompany(companyId);
      await loadRegisteredCompanies();
    } catch (e) {
      errorMessage = e.toString();
      debugPrint('ADMIN REGISTERED COMPANIES REJECT ERROR: $e');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateRegisteredCompany({
  required String companyId,
  required String companyName,
  required String email,
  required String phoneNumber,
  required String commercialRegistrationNumber,
}) async {
  try {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    await _service.updateRegisteredCompany(
      companyId: companyId,
      companyName: companyName,
      email: email,
      phoneNumber: phoneNumber,
      commercialRegistrationNumber: commercialRegistrationNumber,
    );

    await loadRegisteredCompanies();
  } catch (e) {
    errorMessage = 'تعذر تحديث بيانات الشركة';
    notifyListeners();
  } finally {
    isLoading = false;
    notifyListeners();
  }
}

}