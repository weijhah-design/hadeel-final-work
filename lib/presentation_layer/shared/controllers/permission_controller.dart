// استيراد مكتبة فلاتر ومكتبة إدارة الصلاحيات والخدمة الخاصة بها
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../microservices/permission_service/permission_service.dart';

// متحكم إدارة الصلاحيات (الموقع، التنبيهات، الكاميرا...)
class PermissionController with ChangeNotifier {
  final PermissionService _service = PermissionService(); // خدمة الصلاحيات الأساسية

  // خريطة لتخزين حالة كل صلاحية
  final Map<Permission, PermissionStatus> _statuses = {};
  Map<Permission, PermissionStatus> get statuses => _statuses;

  // دالة لجلب حالة صلاحية معينة من الذاكرة المحلية (الافتراضي: مرفوضة)
  PermissionStatus getStatus(Permission permission) =>
      _statuses[permission] ?? PermissionStatus.denied;

  // دالة تهيئة لفحص حالة جميع الصلاحيات الهامة عند تشغيل التطبيق
  Future<void> init() async {
    final permissions = [
      Permission.location, // الموقع
      Permission.notification, // التنبيهات
      Permission.camera, // الكاميرا
      Permission.photos, // الصور
    ];

    // المرور على كل صلاحية وفحص حالتها الحالية
    for (var p in permissions) {
      _statuses[p] = await _service.checkPermission(p);
    }
    notifyListeners(); // تحديث الواجهات
  }

  // دالة لطلب صلاحية معينة وتحديث الحالة في الذاكرة
  Future<PermissionStatus> requestPermission(Permission permission) async {
    final status = await _service.requestPermission(permission);
    _statuses[permission] = status;
    notifyListeners();
    return status;
  }

  // دالة مساعدة لطلب صلاحية الموقع مع إظهار تنبيه لو كانت مرفوضة نهائياً
  Future<bool> handleLocationPermission(BuildContext context) async {
    final status = await requestPermission(Permission.location);
    if (status.isPermanentlyDenied) {
      _showSettingsDialog(context, 'الموقع'); // إظهار نافذة التوجيه للإعدادات
      return false;
    }
    return status.isGranted; // هل تم المنح؟
  }

  // دالة لإظهار نافذة تنبيه تطلب من المستخدم فتح الإعدادات لتفعيل الصلاحية يدوياً
  void _showSettingsDialog(BuildContext context, String permissionName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الإذن مطلوب'),
        content: Text('يرجى تفعيل إذن $permissionName من إعدادات التطبيق.'),
        actions: [
          // زر للإلغاء
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          // زر لفتح إعدادات التطبيق في الجوال
          TextButton(
            onPressed: () {
              _service.openSettings();
              Navigator.pop(context);
            },
            child: const Text('الإعدادات'),
          ),
        ],
      ),
    );
  }
}
