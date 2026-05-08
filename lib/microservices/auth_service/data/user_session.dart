import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class UserSession {
  UserSession._();

  static final UserSession instance = UserSession._();

  // UID المحفوظ يدوياً للشركة/المسؤول (يُستخدم عند إنشاء حسابات فرعية)
  String? _overrideUid;

  // علم يمنع authStateChanges من التأثير على التوجيه أثناء إنشاء الحسابات
  bool _isCreatingSubAccount = false;
  bool get isCreatingSubAccount => _isCreatingSubAccount;

  void setCreatingSubAccount(bool value) {
    _isCreatingSubAccount = value;
  }

  /// يُرجع الـ UID الصحيح:
  /// - إذا كنا نُنشئ حساباً فرعياً، يُرجع uid المحفوظ (الشركة)
  /// - وإلا يُرجع UID الجلسة الحالية من Firebase Auth
  String? get uid {
    if (_overrideUid != null) return _overrideUid;
    return FirebaseAuth.instance.currentUser?.uid;
  }

  bool get isAuthenticated => uid != null;

  /// احفظ UID المستخدم الحالي (يُستخدم لحماية جلسة الشركة)
  void setUid(String? newUid) {
    _overrideUid = newUid;
  }

  /// أزل الـ override وعُد للاعتماد على Firebase Auth مباشرة
  void clearOverride() {
    _overrideUid = null;
  }

  /// أنزل القفل بعد اكتمال كل عمليات إنشاء الحساب الفرعي
  void releaseSubAccountLock() {
    _isCreatingSubAccount = false;
    // لا نمسح _overrideUid حتى لا يتأثر uid getter
    debugPrint('[UserSession] Sub-account lock released.');
  }

  void reset() {
    _overrideUid = null;
    _isCreatingSubAccount = false;
    debugPrint('[UserSession] Session reset to default.');
  }

  void clear() {
    reset();
  }

  Future<void> signOut() async {
    clear();
    await FirebaseAuth.instance.signOut();
  }
}