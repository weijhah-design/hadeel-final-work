import re

path = r'lib\microservices\auth_service\data\firebase_auth_service.dart'
with open(path, 'r', encoding='utf-8', newline='') as f:
    lines = f.readlines()

# Find the @override before register(), and the line after the closing }
start = None
end = None
brace_depth = 0
in_method = False

for i, line in enumerate(lines):
    stripped = line.rstrip('\r\n')
    # Look for the override + register signature
    if start is None and i > 0 and 'Future<AuthUser?> register({' in stripped:
        # the @override is one line above
        start = i - 1
        in_method = True
        brace_depth = 0

    if in_method:
        brace_depth += stripped.count('{') - stripped.count('}')
        if brace_depth <= 0 and i > start + 2:
            end = i + 1  # line after closing brace
            break

print(f'register() found: lines {start+1} to {end}')

new_method_lines = [
    '  @override\r\n',
    '  Future<AuthUser?> register({\r\n',
    '    required String email,\r\n',
    '    required String password,\r\n',
    '  }) async {\r\n',
    '    // النهج الصحيح: استخدام تطبيق Firebase ثانوي مؤقت\r\n',
    '    // هذا يضمن بقاء جلسة الشركة في FirebaseAuth.instance كما هي\r\n',
    '    FirebaseApp? secondaryApp;\r\n',
    '    try {\r\n',
    "      secondaryApp = await Firebase.initializeApp(\r\n",
    "        name: 'SecondaryApp_${DateTime.now().millisecondsSinceEpoch}',\r\n",
    '        options: Firebase.app().options,\r\n',
    '      );\r\n',
    '      final FirebaseAuth auth2 = FirebaseAuth.instanceFor(app: secondaryApp);\r\n',
    '      String? newUid;\r\n',
    '      try {\r\n',
    '        final cred = await auth2.createUserWithEmailAndPassword(\r\n',
    '          email: email,\r\n',
    '          password: password,\r\n',
    '        );\r\n',
    '        newUid = cred.user?.uid;\r\n',
    "        debugPrint('--- [register] Secondary App: New UID: $newUid ---');\r\n",
    '      } catch (_) {\r\n',
    '        final cred = await auth2.signInWithEmailAndPassword(\r\n',
    '          email: email,\r\n',
    '          password: password,\r\n',
    '        );\r\n',
    '        newUid = cred.user?.uid;\r\n',
    "        debugPrint('--- [register] Secondary App: Existing UID: $newUid ---');\r\n",
    '      }\r\n',
    "      return AuthUser(uid: newUid ?? '', email: email, displayName: null, phoneNumber: null);\r\n",
    '    } catch (e) {\r\n',
    "      debugPrint('--- [register] Secondary App error: $e ---');\r\n",
    '      rethrow;\r\n',
    '    } finally {\r\n',
    '      if (secondaryApp != null) {\r\n',
    '        try { await secondaryApp.delete(); } catch (_) {}\r\n',
    '      }\r\n',
    '    }\r\n',
    '  }\r\n',
    '\r\n',
    '\r\n',
]

new_lines = lines[:start] + new_method_lines + lines[end:]

# Make sure firebase_core import exists
content = ''.join(new_lines)
if "import 'package:firebase_core/firebase_core.dart';" not in content:
    content = content.replace(
        "import 'package:firebase_auth/firebase_auth.dart';",
        "import 'package:firebase_auth/firebase_auth.dart';\nimport 'package:firebase_core/firebase_core.dart';"
    )
    print('Added firebase_core import')

with open(path, 'w', encoding='utf-8', newline='') as f:
    f.write(content)

print(f'Done! File written. Total lines: {len(content.splitlines())}')
