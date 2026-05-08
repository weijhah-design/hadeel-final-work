

import 'package:flutter/material.dart';
import '../../../shared/services/driver_home_service.dart';

class DriverHomeController extends ChangeNotifier {
  final DriverHomeService _service = DriverHomeService();

  int totalTrips = 0;
  int completedTrips = 0;
  int remainingTrips = 0;

  bool isLoading = false;
  String? errorMessage;

  Future<void> loadStats() async {
    try {
      isLoading = true;
      errorMessage = null;
      notifyListeners();

      final data = await _service.getDriverStats();

      totalTrips = data["totalTrips"] ?? 0;
      completedTrips = data["completedTrips"] ?? 0;
      remainingTrips = data["remainingTrips"] ?? 0;
    } catch (e) {
      errorMessage = 'Home error: $e';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}