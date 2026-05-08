import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../data/models/driver_account_model.dart';
import '../../../shared/services/driver_service.dart';
import '../../../../api_gateway/gateway.dart';

class DriverAccountController extends ChangeNotifier {
  final DriverService _driverService = DriverService();

  DriverAccountModel data = DriverAccountModel.empty();

  bool isLoading = false;
  String? errorMessage;

  Future<void> loadDriverAccountData() async {
    if (isLoading || data.fullName.isNotEmpty) return;

    try {
      isLoading = true;
      errorMessage = null;
      notifyListeners();

      data = await _driverService.getDriverAccountData();
    } catch (e) {
      errorMessage = 'فشل تحميل بيانات الحساب';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> onChangePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await ApiGateway.instance.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> onLogout() async {
    await FirebaseAuth.instance.signOut();
  }
}