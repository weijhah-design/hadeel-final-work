// ╔══════════════════════════════════════════════════════════════════════╗
// ║  واجهة خدمة المصادقة (IAuthService - Interface)                     ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذا الملف يُعرّف "العقد" (Contract) الذي يجب أن تلتزم به         ║
// ║  أي خدمة مصادقة في التطبيق.                                        ║
// ║                                                                    ║
// ║  الفكرة: بدلاً من ربط الكود مباشرةً بـ Firebase، نربطه بهذه       ║
// ║  الواجهة. هكذا إذا أردنا تغيير Firebase بخدمة أخرى مستقبلاً       ║
// ║  (مثل Supabase أو Twilio)، نغيّر التنفيذ فقط بدون المساس          ║
// ║  بأي جزء آخر من التطبيق.                                           ║
// ║                                                                    ║
// ║  التنفيذ الحالي: FirebaseAuthService                               ║
// ║  الموقع: lib/microservices/auth_service/data/firebase_auth_service.dart ║
// ╚══════════════════════════════════════════════════════════════════════╝

import '../models/auth_user.dart';

/// "العقد" الأساسي لخدمة المصادقة.
/// كل خدمة مصادقة يجب أن تنفّذ (implements) هذه الدوال.
abstract class IAuthService {

  /// ── مراقبة حالة تسجيل الدخول ──
  /// Stream يُطلق قيمة جديدة كلما تغيرت حالة المستخدم:
  ///   - AuthUser  → المستخدم مسجّل دخوله
  ///   - null      → المستخدم غير مسجّل (خرج أو لم يدخل بعد)
  Stream<AuthUser?> get onAuthStateChanged;

  /// ── المستخدم الحالي المسجّل دخوله ──
  /// يرجع null إذا لم يكن هناك أحد مسجلاً دخوله
  AuthUser? get currentUser;

  /// ── تسجيل الدخول بالبريد الإلكتروني وكلمة المرور ──
  /// في تطبيقنا البريد يُولَّد تلقائياً: +966XXXXXXXXX@weijhah.com
  /// يرجع AuthUser عند النجاح، أو يرمي Exception عند الفشل
  Future<AuthUser?> signIn({required String email, required String password});

  /// ── إنشاء حساب جديد في Firebase Auth ──
  /// يُستدعى أثناء التسجيل (register) لإنشاء حساب في Firebase Auth
  /// ثم يُحفظ الملف الشخصي في Firestore بشكل منفصل
  Future<AuthUser?> register({required String email, required String password});

  /// ── إرسال رمز التحقق OTP عبر SMS ──
  /// [phone]      : رقم الهاتف بالصيغة الدولية (مثال: +966512345678)
  /// [onCodeSent] : يُستدعى عند نجاح الإرسال، ويمرّر verificationId
  ///                (يُستخدم لاحقاً للتحقق من الرمز)
  /// [onError]    : يُستدعى عند فشل الإرسال، ويمرّر رسالة الخطأ
  ///
  /// ⚠️ في وضع التطوير (devMode=true): لا يُرسل SMS حقيقي
  ///    الرمز الصحيح للاختبار هو: 1234
  Future<void> sendPhoneOtp({
    required String phone,
    required Function(String) onCodeSent,
    required Function(String) onError,
  });

  /// ── التحقق من رمز OTP المُدخل ──
  /// [verificationId] : المعرّف الذي حصلنا عليه من sendPhoneOtp
  /// [smsCode]        : الرمز الذي أدخله المستخدم
  ///
  /// يرجع AuthUser إذا كان الرمز صحيحاً
  /// يرمي FirebaseAuthException إذا كان الرمز خاطئاً
  ///
  /// ⚠️ في وضع التطوير: الرمز الصحيح هو "1234"
  Future<AuthUser?> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  });

  /// ── تسجيل الخروج ──
  /// يُنهي الجلسة الحالية في Firebase Auth
  Future<void> signOut();

  /// ── تغيير كلمة المرور ──
  /// [currentPassword] : كلمة المرور الحالية (للتحقق من الهوية)
  /// [newPassword]     : كلمة المرور الجديدة
  /// [emailFallback]   : بريد احتياطي (إذا لم يكن مسجلاً حالياً)
  ///
  /// في devMode: يتخطى Firebase Auth ويعتمد على Firestore (devPasswordHash)
  /// في Production: يُعيد التحقق من الهوية أولاً ثم يحدّث كلمة المرور
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    String? emailFallback,
  });
}
