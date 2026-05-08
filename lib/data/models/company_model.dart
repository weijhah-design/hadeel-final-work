/// Model representing a transport company stored in Firestore
/// under the `companies` collection.
///
/// Actual Firestore field names used:
///   companyName, city, isActive, companyId, description, price,
///   university, district, bankName, accountNumber, beneficiaryName,
///   companyDescription, workingHours, termsAndConditions
class CompanyModel {
  final String id;
  final String name;
  final String description;
  final String price;
  final String city;
  final String university;
  final String district;
  final bool isActive;
  final String? bankName;
  final String? accountNumber;
  final String? beneficiaryName;
  final String? companyPolicy;
  final String? approvalStatus;
  final String? companyDescription;
  final String? workingHours;
  final String? termsAndConditions;
  final List<dynamic>? coverageAreas;

  const CompanyModel({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.city,
    required this.university,
    required this.district,
    required this.isActive,
    this.bankName,
    this.accountNumber,
    this.beneficiaryName,
    this.companyPolicy,
    this.approvalStatus,
    this.companyDescription,
    this.workingHours,
    this.termsAndConditions,
    this.coverageAreas,
  });

  /// Parse a Firestore document into a CompanyModel.
  /// Handles both old snake_case fields AND the actual Firestore fields.
  factory CompanyModel.fromFirestore(String docId, Map<String, dynamic> data) {
    return CompanyModel(
      id: docId,
      // Try actual Firestore field first, then fallbacks
      name: (data['companyName'] ?? data['name'] ?? '').toString(),
      description: (data['description'] ?? data['desc'] ?? '').toString(),
      price: (data['price'] ?? data['subscriptionPrice'] ?? '0').toString(),
      city: (data['city'] ?? '').toString(),
      // Some docs use 'university', some might not have it
      university: (data['university'] ?? data['city'] ?? '').toString(),
      district: (data['district'] ?? '').toString(),
      isActive: data['isActive'] as bool? ?? true,
      bankName: data['bankName'] as String?,
      accountNumber: data['accountNumber'] as String?,
      beneficiaryName: data['beneficiaryName'] as String?,
      companyPolicy: data['companyPolicy'] as String?,
      approvalStatus: data['approvalStatus'] as String?,
      companyDescription: data['companyDescription'] as String?,
      workingHours: data['workingHours'] as String?,
      termsAndConditions: data['termsAndConditions'] as String?,
      coverageAreas: data['coverageAreas'] as List<dynamic>?,
    );
  }
}
