

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../data/models/admin_home_stats_model.dart';

/// سيرفس خاص بالصفحة الرئيسية للمسؤول (Admin Home).
/// مسؤول عن جلب إحصائيات لوحة التحكم مباشرةً من Firestore.
class AdminHomeService {
  // مرجع Firestore للتواصل مع قاعدة البيانات
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// تجلب إحصائيات الصفحة الرئيسية دفعةً واحدة باستخدام Future.wait.
  /// تُستخدم عند فتح الصفحة الرئيسية للمسؤول لعرض:
  /// - عدد الشركات المعتمدة
  /// - عدد طلبات الانضمام المعلقة
  /// - عدد رسائل الدعم الفني غير المحلولة
  Future<AdminHomeStatsModel> getHomeStats() async {
    try {
      // استعلام لحساب عدد الشركات ذات حالة 'approved'
      final approvedCompaniesFuture = _firestore
          .collection('companies')
          .where('approvalStatus', whereIn: ['approved', 'APPROVED'])
          .count()
          .get();

      // استعلام لحساب عدد الشركات ذات حالة 'pending' (في انتظار المراجعة)
      final pendingCompaniesFuture = _firestore
    .collection('companies')
    .where('approvalStatus', whereIn: ['pending', 'PENDING'])
    .count()
    .get();

      // استعلام لحساب رسائل الدعم الفني التي لم يتم حلها بعد
      final supportMessagesFuture = _firestore
          .collection('complaints')
          .where('complaintType', isEqualTo: 'SUPPORT')
          .where('status', isNotEqualTo: 'RESOLVED')
          .count()
          .get();

     // تشغيل الاستعلامات الثلاثة بشكل متوازٍ لتسريع عملية الجلب
     final results = await Future.wait([
  approvedCompaniesFuture,
  pendingCompaniesFuture,
  supportMessagesFuture,
]);

      final approvedCompaniesCount = results[0].count ?? 0;
      final pendingCompaniesCount = results[1].count ?? 0;
      final supportMessagesCount = results[2].count ?? 0;

      return AdminHomeStatsModel(
        totalCompanies: approvedCompaniesCount,
        pendingJoinRequests: pendingCompaniesCount,
        supportMessages: supportMessagesCount,
      );
    } on FirebaseException catch (e) {
      print('ADMIN HOME STATS FIREBASE ERROR: ${e.code} - ${e.message}');
      throw Exception('فشل جلب إحصائيات الصفحة الرئيسية: ${e.message}');
    } catch (e) {
      print('ADMIN HOME STATS GENERAL ERROR: $e');
      throw Exception('فشل جلب إحصائيات الصفحة الرئيسية: $e');
    }
  }
}