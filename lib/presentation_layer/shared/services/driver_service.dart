import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../data/models/driver_account_model.dart';

class DriverService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // الميثود القديمة (لا نلمسها)
  Future<Map<String, dynamic>?> getDriverById(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();

    if (!doc.exists) return null;

    return doc.data();
  }

  // الميثود الجديدة الخاصة بصفحة الحساب
  Future<DriverAccountModel> getDriverAccountData() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw Exception('No authenticated driver found');
    }

    final userDoc = await _firestore.collection('users').doc(uid).get();
    final driverDoc = await _firestore.collection('drivers').doc(uid).get();

    if (!userDoc.exists || !driverDoc.exists) {
      throw Exception('Driver data not found');
    }

    final userData = userDoc.data()!;
    final driverData = driverDoc.data()!;

    final String companyId = driverData['companyId'] ?? '';

    String companyName = '';

    if (companyId.isNotEmpty) {
      final companyDoc =
          await _firestore.collection('companies').doc(companyId).get();

      if (companyDoc.exists) {
        final companyData = companyDoc.data()!;
        companyName = companyData['companyName'] ?? '';
      }
    }

    return DriverAccountModel(
      fullName: userData['fullName'] ?? '',
      phoneNumber: userData['phoneNumber'] ?? '',
      email: userData['email'] ?? '',
      status: userData['status'] ?? '',
      companyName: companyName,
    );
  }
}