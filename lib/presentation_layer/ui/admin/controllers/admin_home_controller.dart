

import 'package:flutter/material.dart';
import '../../../shared/services/admin_home_service.dart';
import '../../../../data/models/admin_home_stats_model.dart';

/// كنترولر الصفحة الرئيسية للمسؤول.
/// يُدير إحصائيات لوحة التحكم (عدد الشركات، الطلبات المعلقة، رسائل الدعم).
/// يعمل بنمط Singleton لضمان وجود نسخة واحدة فقط طوال دورة حياة التطبيق.
class AdminHomeController extends ChangeNotifier {
  // النسخة الوحيدة من الكنترولر (Singleton)
  static final AdminHomeController _instance = AdminHomeController._internal();

  // يُعيد النسخة الوحيدة عند كل استدعاء لـ AdminHomeController()
  factory AdminHomeController() {
    return _instance;
  }

  // الكونستراكتور الداخلي لمنع إنشاء نسخ متعددة
  AdminHomeController._internal();

  // السيرفس المسؤول عن جلب البيانات من Firestore
  final AdminHomeService _homeService = AdminHomeService();

  // الإحصائيات المعروضة في الصفحة الرئيسية (تُهيَّأ بنموذج فارغ)
  AdminHomeStatsModel stats = AdminHomeStatsModel.empty();

  // يُشير إلى ما إذا كانت البيانات قيد التحميل حالياً
  bool isLoading = false;
  // يحتوي على رسالة الخطأ عند الفشل، وإلا يكون null
  String? errorMessage;

  /// تُحمِّل إحصائيات الصفحة الرئيسية من Firestore.
  /// تُستخدم عند فتح الصفحة أو عند الحاجة لتحديث الأرقام (مثل بعد قبول/رفض طلب).
  /// تُطلق notifyListeners مرتين: مرة عند بدء التحميل (لإظهار مؤشر التحميل)
  /// ومرة عند الانتهاء (لعرض البيانات أو رسالة الخطأ).
  Future<void> loadHomeStats() async {
    try {
      isLoading = true;
      errorMessage = null;
      notifyListeners();

      stats = await _homeService.getHomeStats();
    } catch (e) {
      errorMessage = e.toString();
      print('ADMIN HOME CONTROLLER ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}