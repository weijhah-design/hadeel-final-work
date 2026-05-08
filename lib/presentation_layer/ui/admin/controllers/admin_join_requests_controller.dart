

import 'package:flutter/material.dart';

import '../../../shared/services/admin_join_requests_service.dart';
import '../../../../data/models/join_request_model.dart';
import '../../../../data/models/company_join_details_model.dart';

/// كنترولر طلبات انضمام الشركات.
/// يُدير قائمة الطلبات المعلقة، ويُتيح للمسؤول قبولها أو رفضها.
/// يعمل بنمط Singleton لضمان وجود نسخة واحدة فقط طوال دورة حياة التطبيق.
class AdminJoinRequestsController extends ChangeNotifier {
  // النسخة الوحيدة من الكنترولر (Singleton)
  static final AdminJoinRequestsController instance =
      AdminJoinRequestsController._internal();

  // يُعيد النسخة الوحيدة عند كل استدعاء
  factory AdminJoinRequestsController() {
    return instance;
  }

  // الكونستراكتور الداخلي لمنع إنشاء نسخ متعددة
  AdminJoinRequestsController._internal();

  // السيرفس المسؤول عن التواصل مع Firestore
  final AdminJoinRequestsService _service = AdminJoinRequestsService();

  // قائمة طلبات الانضمام المعلقة الحالية
  List<JoinRequestModel> requests = [];

  // يُشير إلى ما إذا كانت البيانات قيد التحميل حالياً
  bool isLoading = false;
  // يحتوي على رسالة الخطأ عند الفشل، وإلا يكون null
  String? errorMessage;

  /// تُحمِّل قائمة طلبات الانضمام المعلقة من Firestore.
  /// تُستخدم عند فتح صفحة إدارة الحسابات أو كارد الطلبات في الصفحة الرئيسية.
  /// تُطلق notifyListeners مرتين: مرة لإظهار مؤشر التحميل، ومرة لعرض النتائج.
  Future<void> loadPendingJoinRequests() async {
    try {
      isLoading = true;
      errorMessage = null;
      notifyListeners();

      requests = await _service.getPendingJoinRequests();
    } catch (e) {
      errorMessage = e.toString();
      print('ADMIN JOIN REQUESTS CONTROLLER ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// تُنفِّذ إجراء المسؤول على طلب انضمام (قبول أو رفض).
  /// تُحدِّث الحالة في Firestore، ثم تزيل الطلب من القائمة المحلية.
  /// تُطلق notifyListeners مباشرةً بعد إزالة الطلب لتحديث الواجهة فوراً.
  Future<void> handleJoinRequestAction({
    required String requestId,
    required String companyId,
    required String newStatus,
  }) async {
    try {
      await _service.updateJoinRequestStatus(
        requestId: requestId,
        companyId: companyId,
        newStatus: newStatus,
      );

      // نُزيل الطلب من القائمة المحلية فور تنفيذ الإجراء
      requests.removeWhere((item) => item.id == requestId);
      // نُطلق notifyListeners لتحديث الواجهة بعد حذف الطلب من القائمة
      notifyListeners();
    } catch (e) {
      print('HANDLE JOIN REQUEST ACTION ERROR: $e');
      throw Exception('فشل تنفيذ الإجراء');
    }
  }

  /// تُحمِّل التفاصيل الكاملة لشركة معينة من Firestore.
  /// تُستخدم عند ضغط المسؤول على "عرض التفاصيل" في كارد الطلب.
  Future<CompanyJoinDetailsModel> loadCompanyDetails(String companyId) async {
    try {
      return await _service.getCompanyDetails(companyId);
    } catch (e) {
      print('LOAD COMPANY DETAILS ERROR: $e');
      throw Exception('فشل تحميل تفاصيل الشركة');
    }
  }
}