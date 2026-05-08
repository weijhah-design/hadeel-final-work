

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/models/support_message_model.dart';

class DriverSupportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> submitSupportMessage({
    required String driverId,
    required String message,
  }) async {
    final driverDoc =
        await _firestore.collection('drivers').doc(driverId).get();

    if (!driverDoc.exists) {
      throw Exception('تعذر العثور على بيانات السائق');
    }

    final driverData = driverDoc.data()!;

    final String fullName = driverData['fullName'] ?? '';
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

    final complaintRef = _firestore.collection('complaints').doc();

    final supportMessage = SupportMessageModel(
      complaintId: complaintRef.id,
      complaintType: 'SUPPORT',
      description: message,
      driverId: driverId,
      senderId: driverId,
      senderName: fullName,
      senderRole: 'driver',
      companyId: companyId,
      companyName: companyName,
      status: 'UNDER_REVIEW',
      passengerId: null,
      bookingId: null,
      tripId: null,
      resolvedAt: null,
      createdAt: FieldValue.serverTimestamp(),
      submittedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    );

    await complaintRef.set(supportMessage.toMap());
  }
}