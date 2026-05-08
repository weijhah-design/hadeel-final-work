

import 'package:cloud_firestore/cloud_firestore.dart';

class RegisteredCompanyModel {
  final String companyId;
  final String companyName;
  final String statusText;
  final String email;
  final String phoneNumber;
  final String commercialRegistrationNumber;

  const RegisteredCompanyModel({
    required this.companyId,
    required this.companyName,
    required this.statusText,
    required this.email,
    required this.phoneNumber,
    required this.commercialRegistrationNumber,
  });

  factory RegisteredCompanyModel.fromFirestore({
    required String companyId,
    required Map<String, dynamic> companyData,
    required Map<String, dynamic> userData,
  }) {
    final String rawStatus =
        (companyData['status'] ?? userData['status'] ?? '').toString();

    return RegisteredCompanyModel(
      companyId: companyId,
      companyName: (companyData['companyName'] ?? '').toString(),
      statusText: _mapStatusToArabic(rawStatus),
      email: (companyData['email'] ?? userData['email'] ?? '').toString(),
      phoneNumber: (companyData['phoneNumber'] ??
              companyData['phone'] ??
              userData['phoneNumber'] ??
              userData['phone'] ??
              '')
          .toString(),
      commercialRegistrationNumber:
          (companyData['commercialRegistrationNumber'] ?? '').toString(),
    );
  }

  static String _mapStatusToArabic(String status) {
  switch (status.toLowerCase()) {
    case 'active':
      return 'نشطة';

    case 'inactive':
      return 'غير نشطة';

    case 'suspended':
      return 'موقوفة';

    default:
      return 'غير معروف';
  }
}

}