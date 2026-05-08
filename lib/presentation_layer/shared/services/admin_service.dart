import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../data/models/admin_profile_model.dart';
import '../../../../microservices/auth_service/data/user_session.dart';

/// سيرفس خاص ببيانات حساب المسؤول (Admin Profile).
/// يتعامل مع Firestore لجلب بيانات الأدمن المسجل حالياً وتحديثها.
class AdminService {
  // مرجع Firestore للتواصل مع قاعدة البيانات
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// تجلب بيانات الأدمن المسجل حالياً من مجموعة 'users' في Firestore.
  /// تعتمد على uid المأخوذ من UserSession للتعرف على الأدمن.
  /// تُستخدم عند فتح صفحة الحساب أو الصفحة الرئيسية لعرض بيانات المسؤول.
  Future<AdminProfileModel> getAdminProfile() async {
    try {
      // نحصل على معرف الأدمن من الجلسة الحالية
      final adminId = UserSession.instance.uid;
      
      if (adminId == null) {
        throw Exception('No logged-in admin user found');
      }

      print('Trying to load admin doc: $adminId');

      final doc = await _firestore.collection('users').doc(adminId).get();

      print('Doc exists: ${doc.exists}');
      print('Doc data: ${doc.data()}');

      if (doc.exists && doc.data() != null) {
        return AdminProfileModel.fromJson(doc.data()!, doc.id);
      } else {
        throw Exception('مستند الأدمن غير موجود');
      }
    } on FirebaseException catch (e) {
      print('FIREBASE CODE: ${e.code}');
      print('FIREBASE MESSAGE: ${e.message}');
      throw Exception('FirebaseException: ${e.code} - ${e.message}');
    } catch (e) {
      print('GENERAL ERROR: $e');
      throw Exception('فشل جلب بيانات الأدمن: $e');
    }
  }

  /// تُحدّث بيانات الأدمن في Firestore بناءً على المعرف في الجلسة الحالية.
  /// تُستخدم عند تأكيد المسؤول لتعديل بياناته من نافذة "تعديل البيانات".
  Future<void> updateAdminProfile(Map<String, dynamic> updatedData) async {
    try {
      // نحصل على معرف الأدمن من الجلسة الحالية
      final adminId = UserSession.instance.uid;
      
      if (adminId == null) {
        throw Exception('No logged-in admin user found');
      }
      
      await _firestore.collection('users').doc(adminId).update(updatedData);
    } catch (e) {
      print('UPDATE ERROR: $e');
      throw Exception('فشل تحديث بيانات الأدمن: $e');
    }
  }
}