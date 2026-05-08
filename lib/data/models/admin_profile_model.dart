
class AdminProfileModel {
  final String uid;
  final String fullName;
  final String email;
  final String nationalID;
  final String phoneNumber;
  final String profileImageUrl;
  final String role;

  const AdminProfileModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.nationalID,
    required this.phoneNumber,
    required this.profileImageUrl,
    required this.role,
  });

  factory AdminProfileModel.empty() {
    return const AdminProfileModel(
      uid: '',
      fullName: '',
      email: '',
      nationalID: '',
      phoneNumber: '',
      profileImageUrl: '',
      role: '',
    );
  }

  factory AdminProfileModel.fromJson(Map<String, dynamic> json, String uid) {
    return AdminProfileModel(
      uid: uid,
      fullName: json['fullName'] ?? '',
      email: json['email'] ?? '',
      nationalID: json['nationalID'] ?? '',
      phoneNumber: json['phoneNumber'] ?? '',
      profileImageUrl: json['profileImageUrl'] ?? '',
      role: json['role'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'email': email,
      'nationalID': nationalID,
      'phoneNumber': phoneNumber,
      'profileImageUrl': profileImageUrl,
      'role': role,
    };
  }
}