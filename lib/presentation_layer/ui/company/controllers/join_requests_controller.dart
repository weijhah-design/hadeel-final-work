// استيراد المكتبات وسيرفس الشركة
import 'package:flutter/material.dart';
import '../../../../microservices/company_service/company_service.dart';

// متحكم طلبات الانضمام يربط بين الواجهة وسيرفس الشركة
class JoinRequestsController extends ChangeNotifier {
  // الحصول على نسخة من سيرفس الشركة للتعامل مع قاعدة البيانات
  final CompanyService _service = CompanyService.instance;

  // جلب بث مباشر للطلبات بناءً على معرف الشركة وحالة الطلب (معلق/مقبول/مرفوض)
  Stream<List<Map<String, dynamic>>> streamRequests(String companyId, String status) {
    return _service.streamCompanyJoinRequests(companyId, status);
  }

  // جلب تفاصيل إضافية عن الطلب والمستخدم (مثل الاسم وصورة الإيصال)
  Future<Map<String, String?>> getDetails(String userId, String requestId) {
    return _service.getJoinRequestDetails(userId, requestId);
  }

  // دالة لقبول طلب الانضمام وتحديث الواجهة
  Future<void> approve(String requestId) async {
    await _service.approveJoinRequest(requestId);
    notifyListeners(); // تنبيه الواجهة بالتغيير
  }

  // دالة لرفض طلب الانضمام وتحديث الواجهة
  Future<void> reject(String requestId) async {
    await _service.rejectJoinRequest(requestId);
    notifyListeners(); // تنبيه الواجهة بالتغيير
  }
}
