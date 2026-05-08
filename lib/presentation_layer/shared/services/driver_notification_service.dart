
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../data/models/driver_notification_model.dart';

class DriverNotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<DriverNotificationModel>> watchDriverNotifications() {
    final driverId = FirebaseAuth.instance.currentUser?.uid;
    if (driverId == null) {
      throw Exception('No authenticated driver found');
    }

    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: driverId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((querySnapshot) {
      return querySnapshot.docs.map((doc) {
        return DriverNotificationModel.fromFirestore(doc.data(), doc.id);
      }).toList();
    });
  }

  Future<void> markAllNotificationsAsRead() async {
    final driverId = FirebaseAuth.instance.currentUser?.uid;
    if (driverId == null) {
      throw Exception('No authenticated driver found');
    }

    final querySnapshot = await _firestore
        .collection('notifications')
        .where('userId', isEqualTo: driverId)
        .where('isRead', isEqualTo: false)
        .get();

    if (querySnapshot.docs.isEmpty) return;

    final batch = _firestore.batch();

    for (final doc in querySnapshot.docs) {
      batch.update(doc.reference, {
        'isRead': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }
}