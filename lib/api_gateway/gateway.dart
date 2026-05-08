// ╔══════════════════════════════════════════════════════════════════════╗
// ║  بوابة البيانات (API Gateway)                                       ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذا الملف هو "الوسيط" بين المتحكمات (Controllers)              ║
// ║  وخدمات Firebase الفعلية.                                        ║
// ║                                                                    ║
// ║  الفائدة: إذا احتجت مستقبلاً تغيير Firebase بخدمة أخرى            ║
// ║  (مثل Twilio أو Supabase)، ستعدلين هنا فقط                         ║
// ║  بدون المساس بأي واجهة أو متحكم.                                ║
// ║                                                                    ║
// ║  يستخدم نمط Singleton (نسخة واحدة في كل التطبيق)              ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'dart:convert';
import 'package:crypto/crypto.dart';

import '../microservices/auth_service/domain/i_auth_service.dart';
import '../microservices/auth_service/domain/i_user_repository.dart';
import '../microservices/auth_service/data/firebase_auth_service.dart';
import '../microservices/auth_service/data/firebase_user_repository.dart';
import '../microservices/auth_service/models/auth_user.dart';
import '../microservices/auth_service/data/user_session.dart';

class ApiGateway {
  ApiGateway._privateConstructor(); // منشئ خاص: لا يمكن إنشاء نسخة من الخارج
  static final ApiGateway instance = ApiGateway._privateConstructor(); // النسخة الوحيدة (Singleton)

  // ── الخدمات المُستخدمة ──
  // إذا أردتِ تغيير Firebase بخدمة أخرى، غيّري هذه السطور فقط
  final IAuthService _authService = FirebaseAuthService(); // خدمة المصادقة
  final IUserRepository _userRepository = FirebaseUserRepository(); // مستودع بيانات المستخدمين

  // ═════════════════ المصادقة (AUTH) ═════════════════

  /// مراقبة حالة تسجيل الدخول (هل المستخدم مسجل دخوله أم لا)
  Stream<AuthUser?> authStateChanges() {
    return _authService.onAuthStateChanged;
  }

  /// المستخدم الحالي (null إذا لم يكن مسجل دخوله)
  AuthUser? get currentUser => _authService.currentUser;

  /// تسجيل الخروج
  Future<void> signOut() async {
    await _authService.signOut();
  }

  /// تسجيل الدخول بالبريد وكلمة المرور
  Future<AuthUser?> signIn({
    required String email,
    required String password,
  }) async {
    return await _authService.signIn(email: email, password: password);
  }

  /// تغيير كلمة المرور
  /// يتحقق من كلمة المرور الحالية أولاً ثم يحدّثها في Firebase Auth وFirestore
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    String? emailFallback;
    final uid = _authService.currentUser?.uid ?? UserSession.instance.uid;

    if (uid != null) {
      final profile = await getUserData(uid);
      emailFallback = profile?['email'];
      
      // في وضع التطوير: نتحقق من كلمة المرور عبر الهاش المحفوظ في Firestore
      if (FirebaseAuthService.devMode) {
        final expectedHash = profile?['devPasswordHash'];
        if (expectedHash != null) {
          final currentHash = sha256.convert(utf8.encode(currentPassword)).toString();
          if (currentHash != expectedHash) {
             throw Exception('wrong-password');
          }
        }
      }
    }

    // 1. تحديث كلمة المرور في Firebase Auth (المصدر الرئيسي)
    await _authService.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      emailFallback: emailFallback,
    );

    // 2. مزامنة هاش كلمة المرور في Firestore (لوضع التطوير فقط)
    if (FirebaseAuthService.devMode && uid != null) {
      final hash = sha256.convert(utf8.encode(newPassword)).toString();
      await updateUserProfile(uid, {'devPasswordHash': hash});
    }
  }

  /// تسجيل حساب جديد في Firebase Auth
  Future<AuthUser?> register({
    required String email,
    required String password,
  }) async {
    return await _authService.register(email: email, password: password);
  }

  /// ── إرسال رمز التحقق (OTP) عبر SMS ──
  /// يمرر الطلب مباشرةً إلى FirebaseAuthService
  /// onCodeSent: يُستدعى عند نجاح الإرسال (يمرر verificationId)
  /// onError: يُستدعى عند فشل الإرسال (يمرر رسالة الخطأ)
  Future<void> sendPhoneOtp({
    required String phone,
    required Function(String) onCodeSent,
    required Function(String) onError,
  }) async {
    await _authService.sendPhoneOtp(
      phone: phone,
      onCodeSent: onCodeSent,
      onError: onError,
    );
  }

  /// ── التحقق من رمز OTP المُدخل ──
  /// يرسل الرمز + معرّف التحقق إلى Firebase للمطابقة
  /// يرجع AuthUser إذا كان الرمز صحيحاً، أو null إذا كان خاطئاً
  Future<AuthUser?> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    return await _authService.verifyPhoneOtp(
      verificationId: verificationId,
      smsCode: smsCode,
    );
  }

  // ═════════════════ المستخدمين (USER) ═════════════════

  /// إنشاء ملف شخصي جديد في Firestore
  Future<void> createUserProfile({
    required String uid,
    required String name,
    required String email,
    required String role,
    required String phone,
    required String nationalId,
    required String city,
    required String district,
    double? latitude,
    double? longitude,
    String? devPasswordHash,
  }) async {
    await _userRepository.createUserProfile(
      uid: uid,
      name: name,
      email: email,
      role: role,
      phone: phone,
      nationalId: nationalId,
      city: city,
      district: district,
      latitude: latitude,
      longitude: longitude,
      devPasswordHash: devPasswordHash,
    );
  }

  /// جلب دور المستخدم (PASSENGER, DRIVER, COMPANY, ADMIN)
  Future<String?> getUserRole(String uid) async {
    return await _userRepository.getUserRole(uid);
  }

  /// جلب كامل بيانات المستخدم من Firestore
  Future<Map<String, dynamic>?> getUserData(String uid) async {
    return await _userRepository.getUserData(uid);
  }

  /// تحديث بيانات المستخدم في Firestore
  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) async {
    await _userRepository.updateUserProfile(uid, data);
  }

  /// التحقق من وجود مستخدم بهذا الرقم (لمنع تكرار التسجيل)
  Future<bool> checkUserExistsByPhone(String phone) async {
    return await _userRepository.checkUserExistsByPhone(phone);
  }

  /// جلب UID المستخدم بالرقم + هاش كلمة المرور (للتسجيل في وضع التطوير)
  Future<String?> getUidByPhoneAndPassword(String phone, String passwordHash) async {
    return await _userRepository.getUidByPhoneAndPassword(phone, passwordHash);
  }

  /// جلب UID المستخدم برقم الهاتف فقط
  Future<String?> getUidByPhone(String phone) async {
    return await _userRepository.getUidByPhone(phone);
  }
}
