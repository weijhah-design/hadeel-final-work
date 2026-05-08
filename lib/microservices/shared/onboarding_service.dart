import 'package:shared_preferences/shared_preferences.dart';

/// خدمة التهيئة (Onboarding): مسؤولة عن حفظ حالة المستخدم المحلية (مثل هل رأى شاشة الترحيب أم لا).
class OnboardingService {
  // مفاتيح الحفظ في ذاكرة الهاتف (SharedPreferences)
  static const String _keyHasSeenWelcome = 'has_seen_welcome';
  static const String _keyHasHandledLocation = 'has_handled_location';
  static const String _keyHasHandledNotifications = 'has_handled_notifications';

  final SharedPreferences _prefs;

  OnboardingService(this._prefs);

  /// حفظ أن المستخدم قد شاهد شاشة الترحيب
  Future<void> setHasSeenWelcome() async {
    await _prefs.setBool(_keyHasSeenWelcome, true);
  }

  /// التأكد هل شاهد المستخدم شاشة الترحيب سابقاً؟
  bool get hasSeenWelcome => _prefs.getBool(_keyHasSeenWelcome) ?? false;

  /// حفظ أن المستخدم قد تعامل مع إذن الموقع (وافق أو رفض)
  Future<void> setHasHandledLocation() async {
    await _prefs.setBool(_keyHasHandledLocation, true);
  }

  /// التأكد هل تم التعامل مع إذن الموقع؟
  bool get hasHandledLocation => _prefs.getBool(_keyHasHandledLocation) ?? false;

  /// حفظ أن المستخدم قد تعامل مع إذن التنبيهات
  Future<void> setHasHandledNotifications() async {
    await _prefs.setBool(_keyHasHandledNotifications, true);
  }

  /// التأكد هل تم التعامل مع إذن التنبيهات؟
  bool get hasHandledNotifications => _prefs.getBool(_keyHasHandledNotifications) ?? false;

  /// تصفير جميع القيم (تستخدم غالباً عند تسجيل الخروج أو الاختبار)
  Future<void> resetAll() async {
    await _prefs.remove(_keyHasSeenWelcome);
    await _prefs.remove(_keyHasHandledLocation);
    await _prefs.remove(_keyHasHandledNotifications);
  }
}
