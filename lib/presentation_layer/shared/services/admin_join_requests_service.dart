

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../data/models/join_request_model.dart';
import '../../../../data/models/company_join_details_model.dart';

/// سيرفس خاص بطلبات انضمام الشركات للمنصة.
/// يتعامل مع Firestore لجلب الطلبات المعلقة، تحديث حالتها، وجلب تفاصيل الشركة.
class AdminJoinRequestsService {
  // مرجع Firestore للتواصل مع قاعدة البيانات
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// تجلب قائمة الشركات التي حالتها 'pending' (في انتظار موافقة المسؤول).
  /// مرتبة من الأحدث إلى الأقدم بناءً على تاريخ الإنشاء.
  /// تُستخدم في صفحة إدارة الحسابات وفي كارد طلبات الانضمام بالصفحة الرئيسية.
  Future<List<JoinRequestModel>> getPendingJoinRequests() async {
    try {
      final snapshot = await _firestore
          .collection('companies')
          .where('approvalStatus', whereIn: ['pending', 'PENDING'])
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();

        return JoinRequestModel(
          id: doc.id,
          companyName: data['companyName'] ?? '',
          requestedAt: data['createdAt'],
          status: data['approvalStatus'] ?? '',
          companyId: data['companyId'] ?? doc.id,
          userId: data['userId'] ?? '',
        );
      }).toList();
    } on FirebaseException catch (e) {
      print('ADMIN JOIN REQUESTS FIREBASE ERROR: ${e.code} - ${e.message}');
      throw Exception('فشل جلب طلبات الانضمام: ${e.message}');
    } catch (e) {
      print('ADMIN JOIN REQUESTS GENERAL ERROR: $e');
      throw Exception('فشل جلب طلبات الانضمام: $e');
    }
  }

  /// تحدّث حالة طلب الانضمام في Firestore.
  /// تُستخدم عند قبول أو رفض طلب شركة من قِبل المسؤول.
  /// تُحدّث حقلَي approvalStatus و isActive معاً في وثيقة الشركة.
  Future<void> updateJoinRequestStatus({
    required String requestId,
    required String companyId,
    required String newStatus,
  }) async {
    try {
      // مرجع وثيقة الشركة في Firestore بناءً على companyId
      final companyRef = _firestore.collection('companies').doc(companyId);

      await companyRef.update({
        'approvalStatus': newStatus,
        'isActive': newStatus == 'approved',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      print('UPDATE JOIN REQUEST FIREBASE ERROR: ${e.code} - ${e.message}');
      throw Exception('فشل تحديث الطلب: ${e.message}');
    } catch (e) {
      print('UPDATE JOIN REQUEST GENERAL ERROR: $e');
      throw Exception('فشل تحديث الطلب: $e');
    }
  }

  /// تجلب التفاصيل الكاملة لشركة معينة من Firestore بناءً على companyId.
  /// تُستخدم عند ضغط المسؤول على "عرض التفاصيل" في كارد طلب الانضمام.
  /// تُعيد نموذج فارغ إذا لم تكن الوثيقة موجودة.
  Future<CompanyJoinDetailsModel> getCompanyDetails(String companyId) async {
    try {
      final companyDoc =
          await _firestore.collection('companies').doc(companyId).get();

      if (!companyDoc.exists || companyDoc.data() == null) {
        return CompanyJoinDetailsModel.empty();
      }

      return CompanyJoinDetailsModel.fromJson(companyDoc.data()!);
    } on FirebaseException catch (e) {
      print('GET COMPANY DETAILS FIREBASE ERROR: ${e.code} - ${e.message}');
      throw Exception('فشل جلب بيانات الشركة: ${e.message}');
    } catch (e) {
      print('GET COMPANY DETAILS GENERAL ERROR: $e');
      throw Exception('فشل جلب بيانات الشركة: $e');
    }
  }
}