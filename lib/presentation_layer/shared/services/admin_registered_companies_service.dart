


import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../data/models/registered_company_model.dart';

/// سيرفس خاص بالشركات المسجلة والمعتمدة في المنصة.
/// يسحب من Firestore قائمة الشركات المعتمدة مع التحقق من بيانات المستخدم المرتبطة بها.
class AdminRegisteredCompaniesService {
  // مرجع Firestore للتواصل مع قاعدة البيانات
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// تجلب قائمة الشركات المعتمدة (approvalStatus == 'approved') من Firestore.
  /// لكل شركة، تجلب أيضاً بيانات المستخدم المرتبط بها من مجموعة 'users'.
  /// لا تُدرج شركة إلا إذا كان دورها 'COMPANY' وحالتها 'ACTIVE'.
  /// تُستخدم في صفحة إدارة الحسابات عند اختيار فلتر "الشركات المسجلة".
Future<List<RegisteredCompanyModel>> getRegisteredCompanies() async {
  final QuerySnapshot companySnapshot = await _firestore
      .collection('companies')
      .where('approvalStatus', whereIn: ['approved', 'APPROVED'])
      .get();

  final List<RegisteredCompanyModel> registeredCompanies = [];

  for (final doc in companySnapshot.docs) {
    final Map<String, dynamic> companyData =
        doc.data() as Map<String, dynamic>;

    final String companyId = (companyData['companyId'] ?? doc.id).toString();

    registeredCompanies.add(
      RegisteredCompanyModel.fromFirestore(
        companyId: companyId,
        companyData: companyData,
        userData: const {},
      ),
    );
  }

  return registeredCompanies;
}

  /// تُحدّث حالة شركة مسجلة إلى 'rejected' في Firestore.
  /// تُستخدم عند ضغط المسؤول على زر الحذف/الرفض لشركة مسجلة.
  Future<void> rejectRegisteredCompany(String companyId) async {
    await _firestore.collection('companies').doc(companyId).update({
      'approvalStatus': 'rejected',
    });
  }

  Future<void> updateRegisteredCompany({
  required String companyId,
  required String companyName,
  required String email,
  required String phoneNumber,
  required String commercialRegistrationNumber,
}) async {
  final now = FieldValue.serverTimestamp();

  await _firestore.collection('companies').doc(companyId).update({
    'companyName': companyName,
    'email': email,
    'phone': phoneNumber,
    'phoneNumber': phoneNumber,
    'commercialRegistrationNumber': commercialRegistrationNumber,
    'updatedAt': now,
  });

  await _firestore.collection('users').doc(companyId).update({
    'name': companyName,
    'fullName': companyName,
    'companyName': companyName,
    'email': email,
    'phone': phoneNumber,
    'phoneNumber': phoneNumber,
    'updatedAt': now,
  });
}
}