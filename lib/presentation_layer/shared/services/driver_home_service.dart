import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DriverHomeService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Map<String, int>> getDriverStats() async {
    final driverId = FirebaseAuth.instance.currentUser?.uid;
    if (driverId == null) {
      throw Exception('No authenticated driver found');
    }

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final tripsQuery = await _firestore
        .collection('trips')
        .where('driverId', isEqualTo: driverId)
        .get();

    final trips = tripsQuery.docs;

    int totalTrips = 0;
    int completedTrips = 0;
    int remainingTrips = 0;

    for (final doc in trips) {
      final data = doc.data();

      final startedAt = data['startedAt'];
      if (startedAt == null || startedAt is! Timestamp) {
        continue;
      }

      final tripDate = startedAt.toDate();

      final isToday = tripDate.isAfter(
            startOfDay.subtract(const Duration(seconds: 1)),
          ) &&
          tripDate.isBefore(
            endOfDay.add(const Duration(seconds: 1)),
          );

      if (!isToday) continue;

      totalTrips++;

      final status = (data['status'] ?? '').toString().toUpperCase();

      if (status == 'COMPLETED') {
        completedTrips++;
      } else {
        remainingTrips++;
      }
    }

    return {
      'totalTrips': totalTrips,
      'completedTrips': completedTrips,
      'remainingTrips': remainingTrips,
    };
  }
}
