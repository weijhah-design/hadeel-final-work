// ╔══════════════════════════════════════════════════════════════════════╗
// ║  خدمة Firebase للمصادقة (Firebase Auth Service)                     ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذا الملف هو التنفيذ الفعلي لعمليات المصادقة.                    ║
// ║  يتواصل مباشرةً مع خوادم Firebase لـ:                              ║
// ║    - إرسال رمز OTP عبر SMS                                        ║
// ║    - التحقق من الرمز                                               ║
// ║    - تسجيل الدخول وإنشاء الحسابات                                ║
// ║    - تغيير كلمة المرور                                            ║
// ║                                                                    ║
// ║  ⚠️  وضع التطوير (devMode):                                        ║
// ║     عندما devMode = true:‏                                         ║
// ║     - لا تُرسل رسائل SMS حقيقية                                    ║
// ║     - الرمز الصحيح للتجربة هو: 1234                               ║
// ║     - يتم إنشاء UID ثابت لكل رقم (مثل: dev_966512345678)         ║
// ║                                                                    ║
// ║     عندما devMode = false (الوضع الحقيقي):                        ║
// ║     - تُرسل رسائل SMS حقيقية بـ 6 أرقام                           ║
// ║     - يجب تفعيل Phone Auth في Firebase Console                    ║
// ║     - يجب إضافة SHA-1 وSHA-256 في إعدادات المشروع               ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import '../models/auth_user.dart';
import '../domain/i_auth_service.dart';
import 'user_session.dart';
class FirebaseAuthService implements IAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance; // نسخة Firebase Auth

  // ═════════════════════════════════════════════════════════════
  // ⚠️  مفتاح وضع التطوير (devMode)
  // ─────────────────────────────────────────────────────────────
  //   true  = تخطي الإرسال الحقيقي، الرمز = 1234
  //   false = إرسال SMS حقيقي عبر Firebase
  // غيّرها إلى false عند النشر (Production)
  // ═════════════════════════════════════════════════════════════
  static const bool devMode = true;

 

  /// يشفّر كلمة المرور بـ SHA-256 لحفظها بأمان في Firestore
  static String hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

  /// يحوّل كائن Firebase User إلى كائن AuthUser الخاص بالتطبيق
  AuthUser? _mapFirebaseUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      phoneNumber: user.phoneNumber,
    );
  }

  /// مراقبة حالة تسجيل الدخول (Stream يبعث تحديثات كلما تغيرت الحالة)
  /// ملاحظة: عند إنشاء حسابات فرعية (سائق/راكب)، نتجاهل التغييرات المؤقتة
  /// ونُعيد بيانات المستخدم الأصلي (الشركة) من UserSession
  @override
  Stream<AuthUser?> get onAuthStateChanged {
    return _auth.authStateChanges().map((firebaseUser) {
      // إذا كنا في وضع إنشاء حساب فرعي، أرجع UID الشركة المحفوظ
      if (UserSession.instance.isCreatingSubAccount) {
        final savedUid = UserSession.instance.uid;
        if (savedUid != null) {
          debugPrint('[AuthStream] Sub-account creation in progress. Keeping company UID: $savedUid');
          return AuthUser(uid: savedUid, email: null, displayName: null, phoneNumber: null);
        }
      }
      return _mapFirebaseUser(firebaseUser);
    });
  }

  /// المستخدم الحالي المسجل دخوله
  @override
  AuthUser? get currentUser => _mapFirebaseUser(_auth.currentUser);

  @override
  Future<AuthUser?> signIn({
    required String email,
    required String password,
  }) async {
    // In devMode signIn is handled in AuthController via Firestore lookup.
    // This path is only reached for non-dev production flow.
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _mapFirebaseUser(credential.user);
  }

  @override
  Future<AuthUser?> register({
    required String email,
    required String password,
  }) async {
    // ================================================================
    // الحل النهائي: Secondary Firebase App + App Check
    //
    // ننشئ تطبيق Firebase ثانوي مؤقت مع تفعيل App Check عليه.
    // هذا يضمن:
    // 1. جلسة الشركة (FirebaseAuth.instance) لا تتغير
    // 2. App Check token صحيح للتطبيق الثانوي
    // 3. البيانات الموجودة لا تختفي
    // ================================================================
    FirebaseApp? secondaryApp;
    try {
      // 1. تهيئة تطبيق Firebase ثانوي (باستخدام اسم ثابت SubAccountApp)
      // هذا يضمن بقاء الـ debug secret ثابتاً في أغلب الحالات ولا يتغير مع كل عملية.
      try {
        secondaryApp = Firebase.app('SubAccountApp');
      } catch (_) {
        secondaryApp = await Firebase.initializeApp(
          name: 'SubAccountApp',
          options: Firebase.app().options,
        );
      }

      // 2. تفعيل App Check للتطبيق الثانوي
      // ملاحظة: تفعيل App Check هنا يتطلب تفعيل Firebase Installations API في Google Cloud Console
      try {
        await FirebaseAppCheck.instanceFor(app: secondaryApp).activate(
          androidProvider: kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
          appleProvider: kDebugMode ? AppleProvider.debug : AppleProvider.appAttest,
        );
        debugPrint('--- [register] App Check activated for SubAccountApp (Mode: ${kDebugMode ? "DEBUG" : "PROD"}) ---');
      } catch (appCheckErr) {
        debugPrint('--- [register] App Check activation error: $appCheckErr ---');
        // إذا حدث خطأ هنا (مثل API_KEY_SERVICE_BLOCKED)، فالمشكلة في إعدادات Google Cloud Console
      }

      // 3. نسخة مصادقة خاصة بالتطبيق الثانوي - لا تمس FirebaseAuth.instance
      final FirebaseAuth auth2 = FirebaseAuth.instanceFor(app: secondaryApp);
      String? newUid;
      try {
        final cred = await auth2.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        newUid = cred.user?.uid;
        debugPrint('--- [register] Secondary App: New UID: $newUid ---');
      } catch (createErr) {
        debugPrint('--- [register] Secondary App: Account exists, signing in ---');
        final cred = await auth2.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        newUid = cred.user?.uid;
        debugPrint('--- [register] Secondary App: Existing UID: $newUid ---');
      }

      return AuthUser(uid: newUid ?? '', email: email, displayName: null, phoneNumber: null);

    } catch (e) {
      debugPrint('--- [register] Error: $e ---');
      rethrow;
    } finally {
      // 4. حذف التطبيق الثانوي دائماً بعد الانتهاء
      if (secondaryApp != null) {
        try { await secondaryApp.delete(); } catch (_) {}
      }
    }
  }






  // ═════════════════════════════════════════════════════════════
  // إرسال رمز التحقق (OTP) عبر SMS
  // ═════════════════════════════════════════════════════════════
  @override
  Future<void> sendPhoneOtp({
    required String phone,
    required Function(String) onCodeSent,
    required Function(String) onError,
  }) async {
    // ── وضع التطوير: تخطي الإرسال الحقيقي ──
    // ينتظر 600ms لمحاكاة الإرسال ثم يستدعي onCodeSent مباشرة
    if (devMode) {
      debugPrint(
        '--- [FirebaseAuthService - DEV] Bypassing OTP for $phone ---',
      );
      await Future.delayed(const Duration(milliseconds: 600));
      // نمرر الرقم كمعرّف تحقق حتى نستخدمه لاحقاً لاستخراج UID
      onCodeSent('dev_otp_token|$phone');
      return;
    }

    // ── الوضع الحقيقي: إرسال SMS حقيقي عبر Firebase ──
    await _auth.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (PhoneAuthCredential _) {},  // تحقق تلقائي (أندرويد فقط)
      verificationFailed: (FirebaseAuthException e) {
        onError(e.message ?? 'فشل إرسال الرمز'); // خطأ في الإرسال
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId); // ✅ تم إرسال الرمز بنجاح
      },
      codeAutoRetrievalTimeout: (String verificationId) {}, // انتهى وقت الاسترجاع التلقائي
    );
  }

  // ═════════════════════════════════════════════════════════════
  // التحقق من رمز OTP المُدخل
  // ═════════════════════════════════════════════════════════════
  @override
  Future<AuthUser?> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    // ── وضع التطوير: يقبل الرمز "1234" فقط ──
    if (devMode && verificationId.startsWith('dev_otp_token|')) {
      await Future.delayed(const Duration(milliseconds: 600));
      if (smsCode == '1234') {
        // ✅ الرمز صحيح: نستخرج الرقم من المعرّف وننشئ UID
        final phone = verificationId.split('|').last;
debugPrint(
  '--- [FirebaseAuthService - DEV] OTP verified for phone: $phone ---',
);

// في devMode هنا نحتاج فقط إشارة نجاح التحقق من OTP
// لأن إنشاء الحساب الفعلي وUID الحقيقي يتم لاحقًا في register()
return AuthUser(uid: phone, phoneNumber: phone);
      } else {
        // ❌ الرمز خاطئ
        throw FirebaseAuthException(
          code: 'invalid-verification-code',
          message: 'رمز التحقق غير صحيح. استخدم 1234 في وضع التطوير.',
        );
      }
    }

    // ── الوضع الحقيقي: التحقق من الرمز عبر Firebase ──
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    final userCredential = await _auth.signInWithCredential(credential);
    return _mapFirebaseUser(userCredential.user);
  }

  /// تسجيل الخروج
  @override
  Future<void> signOut() => _auth.signOut();

  // ═════════════════════════════════════════════════════════════
  // تغيير كلمة المرور
  // في devMode: يتخطى Firebase Auth ويعتمد على Firestore فقط
  // في Production: يعيد المصادقة ثم يحدّث كلمة المرور في Firebase Auth
  // ═════════════════════════════════════════════════════════════
  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    String? emailFallback,
  }) async {
    if (devMode) {
      debugPrint('--- [FirebaseAuthService - DEV] changePassword: updating Firebase Auth password ---');
    }

    User? user = _auth.currentUser;
    String? email = user?.email ?? emailFallback;

    if (email == null || email.isEmpty) {
      throw FirebaseAuthException(
        code: 'requires-recent-login',
        message: 'تعذر العثور على بريد إلكتروني مرتبط بحسابك لإعادة التحقق.',
      );
    }

    try {
      if (user != null) {
        // إعادة المصادقة بكلمة المرور الحالية للتأكد من هوية المستخدم
        final credential = EmailAuthProvider.credential(
          email: email,
          password: currentPassword,
        );
        await user.reauthenticateWithCredential(credential);
      } else {
        // محاولة تسجيل دخول لاسترجاع الحساب
        final cred = await _auth.signInWithEmailAndPassword(
          email: email,
          password: currentPassword,
        );
        user = cred.user;
      }

      if (user != null) {
        // تحديث كلمة المرور في Firebase Auth
        await user.updatePassword(newPassword);
      } else {
        throw FirebaseAuthException(
          code: 'invalid-credential',
          message: 'فشل استرجاع حساب المستخدم',
        );
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw FirebaseAuthException(
          code: 'wrong-password',
          message: 'كلمة المرور الحالية المدخلة غير صحيحة',
        );
      }
      rethrow;
    }
  }
}



/*


//عند النشر افعل هالنسخة واحذف اللي فوق 


// ╔══════════════════════════════════════════════════════════════════════╗
// ║  خدمة Firebase للمصادقة (Firebase Auth Service)                     ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذا الملف هو التنفيذ الفعلي لعمليات المصادقة.                    ║
// ║  يتواصل مباشرةً مع خوادم Firebase لـ:                              ║
// ║    - إرسال رمز OTP عبر SMS                                        ║
// ║    - التحقق من الرمز                                               ║
// ║    - تسجيل الدخول وإنشاء الحسابات                                ║
// ║    - تغيير كلمة المرور                                            ║
// ║                                                                    ║
// ║  ⚠️  وضع التطوير (devMode):                                        ║
// ║     عندما devMode = true:‏                                         ║
// ║     - لا تُرسل رسائل SMS حقيقية                                    ║
// ║     - الرمز الصحيح للتجربة هو: 1234                               ║
// ║     - يتم إنشاء UID ثابت لكل رقم (مثل: dev_966512345678)         ║
// ║                                                                    ║
// ║     عندما devMode = false (الوضع الحقيقي):                        ║
// ║     - تُرسل رسائل SMS حقيقية بـ 6 أرقام                           ║
// ║     - يجب تفعيل Phone Auth في Firebase Console                    ║
// ║     - يجب إضافة SHA-1 وSHA-256 في إعدادات المشروع               ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import '../models/auth_user.dart';
import '../domain/i_auth_service.dart';
import 'user_session.dart';
class FirebaseAuthService implements IAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance; // نسخة Firebase Auth

  // ═════════════════════════════════════════════════════════════
  // ⚠️  مفتاح وضع التطوير (devMode)
  // ─────────────────────────────────────────────────────────────
  //   true  = تخطي الإرسال الحقيقي، الرمز = 1234
  //   false = إرسال SMS حقيقي عبر Firebase
  // غيّرها إلى false عند النشر (Production)
  // ═════════════════════════════════════════════════════════════
  static const bool devMode = false;

 

  /// يشفّر كلمة المرور بـ SHA-256 لحفظها بأمان في Firestore
  static String hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

  /// يحوّل كائن Firebase User إلى كائن AuthUser الخاص بالتطبيق
  AuthUser? _mapFirebaseUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      phoneNumber: user.phoneNumber,
    );
  }

  /// مراقبة حالة تسجيل الدخول (Stream يبعث تحديثات كلما تغيرت الحالة)
  /// ملاحظة: عند إنشاء حسابات فرعية (سائق/راكب)، نتجاهل التغييرات المؤقتة
  /// ونُعيد بيانات المستخدم الأصلي (الشركة) من UserSession
  @override
  Stream<AuthUser?> get onAuthStateChanged {
    return _auth.authStateChanges().map((firebaseUser) {
      // إذا كنا في وضع إنشاء حساب فرعي، أرجع UID الشركة المحفوظ
      if (UserSession.instance.isCreatingSubAccount) {
        final savedUid = UserSession.instance.uid;
        if (savedUid != null) {
          debugPrint('[AuthStream] Sub-account creation in progress. Keeping company UID: $savedUid');
          return AuthUser(uid: savedUid, email: null, displayName: null, phoneNumber: null);
        }
      }
      return _mapFirebaseUser(firebaseUser);
    });
  }

  /// المستخدم الحالي المسجل دخوله
  @override
  AuthUser? get currentUser => _mapFirebaseUser(_auth.currentUser);

  @override
  Future<AuthUser?> signIn({
    required String email,
    required String password,
  }) async {
    // In devMode signIn is handled in AuthController via Firestore lookup.
    // This path is only reached for non-dev production flow.
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _mapFirebaseUser(credential.user);
  }

  @override
Future<AuthUser?> register({
  required String email,
  required String password,
}) async {
  if (devMode) {
    final phone = email.split('@').first;

    debugPrint(
      '--- [FirebaseAuthService - DEV] Registering with real Firebase Auth ---',
    );

    try {
     final userCredential = await _auth.createUserWithEmailAndPassword(
  email: email,
  password: password,
);

debugPrint(
  '--- [FirebaseAuthService - DEV] Firebase Auth account created. UID: ${userCredential.user?.uid} ---',
);

/// نخزن UID داخل UserSession
UserSession.instance.setUid(_auth.currentUser?.uid);

/// للتأكد أن Firebase شايف المستخدم مسجل دخول
debugPrint(
  'CURRENT USER AFTER REGISTER: ${_auth.currentUser?.uid}',
);

// ✅ نرجع UID الحقيقي
return _mapFirebaseUser(userCredential.user);

    } catch (e) {
      debugPrint(
        '--- [FirebaseAuthService - DEV] Firebase Auth create failed, trying sign-in: $e ---',
      );

      try {
        final cred = await _auth.signInWithEmailAndPassword(
  email: email,
  password: password,
);

/// 🔥 مهم جدًا
UserSession.instance.setUid(cred.user?.uid);

debugPrint(
  'CURRENT USER AFTER SIGNIN: ${_auth.currentUser?.uid}',
);

return _mapFirebaseUser(cred.user);

      } catch (_) {
        debugPrint(
          '--- [FirebaseAuthService - DEV] Firebase Auth sign-in failed ---',
        );
        rethrow;
      }
    }
  }

  // 🔵 Production (بدون تغيير)
  final currentUser = _auth.currentUser;

  if (currentUser != null) {
    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    try {
      final linkedUser = await currentUser.linkWithCredential(credential);
      return _mapFirebaseUser(linkedUser.user);
    } catch (_) {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _mapFirebaseUser(userCredential.user);
    }
  } else {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _mapFirebaseUser(credential.user);
  }
}
  // ═════════════════════════════════════════════════════════════
  // إرسال رمز التحقق (OTP) عبر SMS
  // ═════════════════════════════════════════════════════════════
  @override
@override
Future<void> sendPhoneOtp({
  required String phone,
  required Function(String) onCodeSent,
  required Function(String) onError,
}) async {

  debugPrint('--- [FirebaseAuthService] Sending REAL OTP to $phone ---');

  await _auth.verifyPhoneNumber(
    phoneNumber: phone,
    verificationCompleted: (PhoneAuthCredential credential) async {
      // ممكن يحصل auto verification
      debugPrint('--- [FirebaseAuthService] Auto verification completed ---');
    },
    verificationFailed: (FirebaseAuthException e) {
      debugPrint('--- [FirebaseAuthService] OTP failed: ${e.message} ---');
      onError(e.message ?? 'فشل إرسال الرمز');
    },
    codeSent: (String verificationId, int? resendToken) {
      debugPrint('--- [FirebaseAuthService] OTP sent successfully ---');
      onCodeSent(verificationId);
    },
    codeAutoRetrievalTimeout: (String verificationId) {
      debugPrint('--- [FirebaseAuthService] Auto retrieval timeout ---');
    },
  );
}

  // ═════════════════════════════════════════════════════════════
  // التحقق من رمز OTP المُدخل
  // ═════════════════════════════════════════════════════════════
  @override
Future<AuthUser?> verifyPhoneOtp({
  required String verificationId,
  required String smsCode,
}) async {

  debugPrint('--- [FirebaseAuthService] Verifying OTP ---');

  final credential = PhoneAuthProvider.credential(
    verificationId: verificationId,
    smsCode: smsCode,
  );

  final userCredential = await _auth.signInWithCredential(credential);

  debugPrint('--- [FirebaseAuthService] OTP VERIFIED UID: ${userCredential.user?.uid} ---');

  return _mapFirebaseUser(userCredential.user);
}

  /// تسجيل الخروج
  @override
  Future<void> signOut() => _auth.signOut();

  // ═════════════════════════════════════════════════════════════
  // تغيير كلمة المرور
  // في devMode: يتخطى Firebase Auth ويعتمد على Firestore فقط
  // في Production: يعيد المصادقة ثم يحدّث كلمة المرور في Firebase Auth
  // ═════════════════════════════════════════════════════════════
  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    String? emailFallback,
  }) async {
    if (devMode) {
      debugPrint('--- [FirebaseAuthService - DEV] Bypassing Firebase Auth changePassword. Relying entirely on Firestore devPasswordHash sync. ---');
      await Future.delayed(const Duration(milliseconds: 500));
      return;
    }

    User? user = _auth.currentUser;
    String? email = user?.email ?? emailFallback;

    if (email == null || email.isEmpty) {
      throw FirebaseAuthException(
        code: 'requires-recent-login',
        message: 'تعذر العثور على بريد إلكتروني مرتبط بحسابك لإعادة التحقق.',
      );
    }

    try {
      if (user != null) {
        // إعادة المصادقة بكلمة المرور الحالية للتأكد من هوية المستخدم
        final credential = EmailAuthProvider.credential(
          email: email,
          password: currentPassword,
        );
        await user.reauthenticateWithCredential(credential);
      } else {
        // محاولة تسجيل دخول لاسترجاع الحساب
        final cred = await _auth.signInWithEmailAndPassword(
          email: email,
          password: currentPassword,
        );
        user = cred.user;
      }

      if (user != null) {
        // تحديث كلمة المرور في Firebase Auth
        await user.updatePassword(newPassword);
      } else {
        throw FirebaseAuthException(
          code: 'invalid-credential',
          message: 'فشل استرجاع حساب المستخدم',
        );
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw FirebaseAuthException(
          code: 'wrong-password',
          message: 'كلمة المرور الحالية المدخلة غير صحيحة',
        );
      }
      rethrow;
    }
  }
}

*/