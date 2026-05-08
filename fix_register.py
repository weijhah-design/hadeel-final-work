"""
Fix firebase_auth_service.dart:
1. Fix onAuthStateChanged to respect isCreatingSubAccount flag
2. Fix register() to use flag + restore session instead of secondary app
"""

path = r'lib\microservices\auth_service\data\firebase_auth_service.dart'

with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# ── Fix 1: onAuthStateChanged getter ──
old_getter = """  /// مراقبة حالة تسجيل الدخول (Stream يبعث تحديثات كلما تغيرت الحالة)
  @override
  Stream<AuthUser?> get onAuthStateChanged =>
      _auth.authStateChanges().map(_mapFirebaseUser);"""

new_getter = """  /// مراقبة حالة تسجيل الدخول (Stream يبعث تحديثات كلما تغيرت الحالة)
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
  }"""

if old_getter in content:
    content = content.replace(old_getter, new_getter)
    print("Fixed onAuthStateChanged getter.")
else:
    print("WARNING: old_getter not found exactly. Trying partial match...")
    # Try to find and replace just the stream line
    old_simple = "  Stream<AuthUser?> get onAuthStateChanged =>\n      _auth.authStateChanges().map(_mapFirebaseUser);"
    if old_simple in content:
        content = content.replace(old_simple, new_getter.split("  @override\n")[1])
        print("Fixed with partial match.")
    else:
        print("ERROR: Could not find getter to replace")

# ── Fix 2: register() method ──
# Find and replace the current register method
old_reg_start = '  @override\n  Future<AuthUser?> register({'
end_marker = '\n  // ═════════════════════════════════════════════════════════════\n  // إرسال رمز التحقق'

start_idx = content.find(old_reg_start)
end_idx = content.find(end_marker, start_idx)

if start_idx == -1 or end_idx == -1:
    print(f"ERROR: register method bounds not found: start={start_idx}, end={end_idx}")
    exit(1)

new_register = """  @override
  Future<AuthUser?> register({
    required String email,
    required String password,
  }) async {
    // ═══════════════════════════════════════════════════════════════════
    // الحل الصحيح: استخدام علم isCreatingSubAccount
    //
    // المنطق:
    // 1. نحفظ UID الشركة في UserSession
    // 2. نرفع علم isCreatingSubAccount = true
    //    → onAuthStateChanged سيتجاهل أي تغيير في Firebase Auth
    //    → RoleRouterPage لن يُعيد التوجيه
    // 3. نُنشئ الحساب بشكل طبيعي
    // 4. نُعيد ضبط كل شيء
    // ═══════════════════════════════════════════════════════════════════

    // حفظ UID الجلسة الحالية (الشركة/المسؤول)
    final savedUid = _auth.currentUser?.uid;
    debugPrint('--- [register] Company UID before: $savedUid ---');

    // رفع العلم: يمنع authStateChanges من إعادة التوجيه
    UserSession.instance.setUid(savedUid);
    UserSession.instance.setCreatingSubAccount(true);

    try {
      String? newUid;
      try {
        // إنشاء الحساب الجديد
        final cred = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        newUid = cred.user?.uid;
        debugPrint('--- [register] New account created. UID: $newUid ---');
      } catch (createErr) {
        // الحساب موجود، سجّل الدخول للحصول على UID
        debugPrint('--- [register] Account exists, signing in: $createErr ---');
        final cred = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        newUid = cred.user?.uid;
        debugPrint('--- [register] Existing UID: $newUid ---');
      }

      return AuthUser(uid: newUid ?? '', email: email, displayName: null, phoneNumber: null);

    } finally {
      // ✅ دائماً: أعد الـ UID المحفوظ وأخفض العلم
      // هذا يضمن أن RoleRouterPage يرى جلسة الشركة دائماً
      UserSession.instance.setUid(savedUid);
      UserSession.instance.setCreatingSubAccount(false);
      debugPrint('--- [register] Flag cleared. Session UID restored to: $savedUid ---');
    }
  }

"""

content = content[:start_idx] + new_register + content[end_idx:]
print("Fixed register() method.")

# ── Fix 3: Ensure UserSession import is present ──
user_session_import = "import 'package:flutter_weijhah_app/microservices/auth_service/data/user_session.dart';"
local_import = "import 'user_session.dart';"

if user_session_import not in content and local_import not in content:
    content = content.replace(
        "import '../domain/i_auth_service.dart';",
        "import '../domain/i_auth_service.dart';\nimport 'user_session.dart';"
    )
    print("Added UserSession import.")
elif user_session_import in content:
    content = content.replace(user_session_import, local_import)
    print("Fixed UserSession import path.")

# Remove firebase_core import if added by previous script (not needed now)
content = content.replace(
    "import 'package:firebase_core/firebase_core.dart';\n",
    ""
)

with open(path, 'w', encoding='utf-8') as f:
    f.write(content)

print(f"SUCCESS. File length: {len(content)} chars")
