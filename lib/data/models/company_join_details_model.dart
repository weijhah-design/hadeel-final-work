

class CompanyJoinDetailsModel {
  final String companyName;
  final String commercialRegistrationNumber;

  const CompanyJoinDetailsModel({
    required this.companyName,
    required this.commercialRegistrationNumber,
  });

  factory CompanyJoinDetailsModel.fromJson(Map<String, dynamic> json) {
    return CompanyJoinDetailsModel(
      companyName: json['companyName'] ?? '',
      commercialRegistrationNumber:
          json['commercialRegistrationNumber'] ?? '',
    );
  }

  factory CompanyJoinDetailsModel.empty() {
    return const CompanyJoinDetailsModel(
      companyName: '',
      commercialRegistrationNumber: '',
    );
  }
}