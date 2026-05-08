import 'package:permission_handler/permission_handler.dart';

/// خدمة الأذونات: مسؤولة عن التحقق من صلاحيات الهاتف (الموقع، التنبيهات، الكاميرا...) وطلبها من المستخدم.
class PermissionService {
  /// التحقق من حالة إذن معين
  Future<PermissionStatus> checkPermission(Permission permission) async {
    return await permission.status;
  }

  /// Requests a specific permission.
  /// طلب إذن معين من المستخدم
  Future<PermissionStatus> requestPermission(Permission permission) async {
    return await permission.request();
  }

  /// Opens the app settings.
  /// فتح إعدادات التطبيق في الهاتف (لو رفض المستخدم الإذن بشكل دائم)
  Future<bool> openSettings() async {
    return await openAppSettings();
  }

  // Helper methods for specific permissions

  // ── دوال مساعدة لأذونات محددة ──

  // صلاحيات الموقع الجغرافي
  Future<PermissionStatus> checkLocationPermission() =>
      checkPermission(Permission.location);
  Future<PermissionStatus> requestLocationPermission() =>
      requestPermission(Permission.location);

  // صلاحيات التنبيهات
  Future<PermissionStatus> checkNotificationPermission() =>
      checkPermission(Permission.notification);
  Future<PermissionStatus> requestNotificationPermission() =>
      requestPermission(Permission.notification);

  // صلاحيات الكاميرا
  Future<PermissionStatus> checkCameraPermission() =>
      checkPermission(Permission.camera);
  Future<PermissionStatus> requestCameraPermission() =>
      requestPermission(Permission.camera);

  // صلاحيات معرض الصور
  Future<PermissionStatus> checkPhotosPermission() =>
      checkPermission(Permission.photos);
  Future<PermissionStatus> requestPhotosPermission() =>
      requestPermission(Permission.photos);

  // ── فحوصات سريعة ترجع نعم أو لا (Boolean) ──

  // هل تم منح إذن الموقع؟
  Future<bool> get isLocationGranted async {
    final status = await checkLocationPermission();
    return status == PermissionStatus.granted || status == PermissionStatus.limited;
  }

  // هل تم منح إذن التنبيهات؟
  Future<bool> get isNotificationGranted async {
    final status = await checkNotificationPermission();
    return status == PermissionStatus.granted;
  }
}
