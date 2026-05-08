path = 'lib/microservices/auth_service/data/firebase_auth_service.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

bs = chr(92)   # backslash
dol = chr(36)  # dollar

before = content.count(bs + dol)
# Replace all \$ with just $ in the file
content = content.replace(bs + dol, dol)
after = content.count(bs + dol)

with open(path, 'w', encoding='utf-8') as f:
    f.write(content)

print(f"Fixed: {before} -> {after} backslash-dollars")

# Verify lines around register()
lines = content.splitlines()
for i, line in enumerate(lines):
    if 99 <= i+1 <= 165:
        if dol in line or 'App' in line or 'UID' in line or 'register' in line:
            print(f"L{i+1}: {line[:90]}")
