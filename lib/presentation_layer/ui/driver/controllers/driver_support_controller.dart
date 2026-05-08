

import '../../../../presentation_layer/shared/services/driver_support_service.dart';

class DriverSupportController {
  final DriverSupportService _supportService = DriverSupportService();

  Future<String?> submitMessage({
    required String driverId,
    required String message,
  }) async {
    final trimmedMessage = message.trim();

    if (trimmedMessage.isEmpty) {
      return 'من فضلك اكتبي الاستفسار أولًا قبل الإرسال.';
    }

    try {
      await _supportService.submitSupportMessage(
        driverId: driverId,
        message: trimmedMessage,
      );

      return null;
    } catch (e) {
      return 'صار خطأ أثناء إرسال الرسالة، حاولي مرة ثانية.';
    }
  }
}