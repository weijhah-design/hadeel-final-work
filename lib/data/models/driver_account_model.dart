

class DriverAccountModel {
  final String fullName;
  final String phoneNumber;
  final String email;
  final String status;
  final String companyName;

  const DriverAccountModel({
    required this.fullName,
    required this.phoneNumber,
    required this.email,
    required this.status,
    required this.companyName,
  });

  factory DriverAccountModel.empty() {
    return const DriverAccountModel(
      fullName: '',
      phoneNumber: '',
      email: '',
      status: '',
      companyName: '',
    );
  }
}