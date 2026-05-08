import re

path = r'lib\microservices\auth_service\data\firebase_auth_service.dart'
with open(path, 'r', encoding='utf-8', newline='') as f:
    lines = f.readlines()

# ── 1. Add firebase_app_check import after firebase_core ──
new_lines = []
for line in lines:
    new_lines.append(line)
    if "import 'package:firebase_core/firebase_core.dart';" in line:
        if "firebase_app_check" not in ''.join(lines):
            new_lines.append("import 'package:firebase_app_check/firebase_app_check.dart';\r\n")
            print("Added firebase_app_check import")

lines = new_lines

# ── 2. Find register() method and replace it ──
start = None
end = None
brace_depth = 0
in_method = False

for i, line in enumerate(lines):
    stripped = line.rstrip('\r\n')
    if start is None and 'Future<AuthUser?> register({' in stripped:
        start = i - 1  # include @override line
        in_method = True
        brace_depth = 0

    if in_method:
        brace_depth += stripped.count('{') - stripped.count('}')
        if brace_depth <= 0 and i > start + 2:
            end = i + 1
            break

print(f"register() at lines {start+1}-{end}")

new_register = [
    '  @override\r\n',
    '  Future<AuthUser?> register({\r\n',
    '    required String email,\r\n',
    '    required String password,\r\n',
    '  }) async {\r\n',
    '    // ================================================================\r\n',
    '    // الحل النهائي: Secondary Firebase App + App Check\r\n',
    '    //\r\n',
    '    // ننشئ تطبيق Firebase ثانوي مؤقت مع تفعيل App Check عليه.\r\n',
    '    // هذا يضمن:\r\n',
    '    // 1. جلسة الشركة (FirebaseAuth.instance) لا تتغير\r\n',
    '    // 2. App Check token صحيح للتطبيق الثانوي\r\n',
    '    // 3. البيانات الموجودة لا تختفي\r\n',
    '    // ================================================================\r\n',
    '    FirebaseApp? secondaryApp;\r\n',
    '    try {\r\n',
    '      // 1. تهيئة تطبيق Firebase ثانوي\r\n',
    "      secondaryApp = await Firebase.initializeApp(\r\n",
    "        name: 'SubAccountApp_\${DateTime.now().millisecondsSinceEpoch}',\r\n",
    '        options: Firebase.app().options,\r\n',
    '      );\r\n',
    '\r\n',
    '      // 2. تفعيل App Check للتطبيق الثانوي (ضروري لتجنب خطأ invalid token)\r\n',
    '      try {\r\n',
    '        await FirebaseAppCheck.instanceFor(app: secondaryApp).activate(\r\n',
    '          androidProvider: kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,\r\n',
    '          appleProvider: kDebugMode ? AppleProvider.debug : AppleProvider.appAttest,\r\n',
    '        );\r\n',
    "        debugPrint('--- [register] App Check activated for secondary app ---');\r\n",
    '      } catch (appCheckErr) {\r\n',
    '        // App Check activation failed - continue anyway, may still work\r\n',
    "        debugPrint('--- [register] App Check activation skipped: \$appCheckErr ---');\r\n",
    '      }\r\n',
    '\r\n',
    '      // 3. نسخة مصادقة خاصة بالتطبيق الثانوي - لا تمس FirebaseAuth.instance\r\n',
    '      final FirebaseAuth auth2 = FirebaseAuth.instanceFor(app: secondaryApp);\r\n',
    '      String? newUid;\r\n',
    '      try {\r\n',
    '        final cred = await auth2.createUserWithEmailAndPassword(\r\n',
    '          email: email,\r\n',
    '          password: password,\r\n',
    '        );\r\n',
    '        newUid = cred.user?.uid;\r\n',
    "        debugPrint('--- [register] Secondary App: New UID: \$newUid ---');\r\n",
    '      } catch (createErr) {\r\n',
    "        debugPrint('--- [register] Secondary App: Account exists, signing in ---');\r\n",
    '        final cred = await auth2.signInWithEmailAndPassword(\r\n',
    '          email: email,\r\n',
    '          password: password,\r\n',
    '        );\r\n',
    '        newUid = cred.user?.uid;\r\n',
    "        debugPrint('--- [register] Secondary App: Existing UID: \$newUid ---');\r\n",
    '      }\r\n',
    '\r\n',
    "      return AuthUser(uid: newUid ?? '', email: email, displayName: null, phoneNumber: null);\r\n",
    '\r\n',
    '    } catch (e) {\r\n',
    "      debugPrint('--- [register] Error: \$e ---');\r\n",
    '      rethrow;\r\n',
    '    } finally {\r\n',
    '      // 4. حذف التطبيق الثانوي دائماً بعد الانتهاء\r\n',
    '      if (secondaryApp != null) {\r\n',
    '        try { await secondaryApp.delete(); } catch (_) {}\r\n',
    '      }\r\n',
    '    }\r\n',
    '  }\r\n',
    '\r\n',
    '\r\n',
]

result = lines[:start] + new_register + lines[end:]

with open(path, 'w', encoding='utf-8', newline='') as f:
    f.writelines(result)

print(f"Done! Total lines: {len(result)}")
