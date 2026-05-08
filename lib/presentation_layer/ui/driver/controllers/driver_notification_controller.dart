

import '../../../../data/models/driver_notification_model.dart';
import '../../../shared/services/driver_notification_service.dart';

class DriverNotificationController {
  final DriverNotificationService _service = DriverNotificationService();

  Stream<List<DriverNotificationModel>> watchNotifications() {
    return _service.watchDriverNotifications();
  }

  Future<void> markAllAsRead() {
    return _service.markAllNotificationsAsRead();
  }
}