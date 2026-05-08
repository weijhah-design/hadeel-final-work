import 'package:cloud_firestore/cloud_firestore.dart';
import '../domain/i_user_repository.dart';

class FirebaseUserRepository implements IUserRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  @override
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
    // Force role normalization immediately for passengers
    final normalizedRole = (role == 'user' || role == 'PASSENGER') ? 'PASSENGER' : role;
    
    final data = <String, dynamic>{
      'name': name,
      'email': email,
      'role': normalizedRole,
      'phone': phone,
      'nationalId': nationalId,
      'city': city,
      'district': district,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'createdAt': FieldValue.serverTimestamp(),
    };

    // If it's a passenger, we inject the legacy schema fields to bridge compatibility
    if (normalizedRole == 'PASSENGER') {
      data['fullName'] = name;
      data['phoneNumber'] = phone;
      data['canLogin'] = true;
      data['status'] = 'ACTIVE';
      data['profileImageUrl'] = '';
      data['userId'] = uid;
    }

    if (devPasswordHash != null) {
      data['devPasswordHash'] = devPasswordHash;
    }

    // 1. Write structured data to `users`
    await _users.doc(uid).set(data, SetOptions(merge: true));

    // 2. Dual-write to `passengers` if applicable to keep collections synced
    if (normalizedRole == 'PASSENGER') {
      await _db.collection('passengers').doc(uid).set(data, SetOptions(merge: true));
    }
  }

  @override
  Future<String?> getUserRole(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists) return null;
    return doc.data()?['role'] as String?;
  }

  @override
  Future<Map<String, dynamic>?> getUserData(String uid) async {
    // 1. Check users collection first
    var doc = await _users.doc(uid).get();
    if (doc.exists) return doc.data();

    // 2. Fallback to companies collection
    doc = await _db.collection('companies').doc(uid).get();
    if (doc.exists) {
      final data = doc.data()!;
      // Map company data to match expected user data structure if needed
      data['role'] = 'COMPANY';
      data['name'] = data['companyName'] ?? data['ownerName'] ?? 'شركة';
      return data;
    }

    // 3. Fallback to passengers collection
    doc = await _db.collection('passengers').doc(uid).get();
    if (doc.exists) return doc.data();

    // 4. Fallback to drivers collection
    doc = await _db.collection('drivers').doc(uid).get();
    if (doc.exists) return doc.data();

    return null;
  }

  @override
  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) async {
    // 1. Update the 'users' collection
    // Merge true to only update the provided fields and preserve others (like role, createdAt)
    await _users.doc(uid).set(data, SetOptions(merge: true));

    // 2. Check role and sync with 'passengers' if applicable
    final role = await getUserRole(uid);
    // Passengers are typically saved with role 'user', but we check variations to be safe
    if (role == 'user' || role == 'passenger' || role == 'PASSENGER') {
      await _db.collection('passengers').doc(uid).set(data, SetOptions(merge: true));
    }
  }

  // Helper: find a doc matching any of the given phone values across both field names.
  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> _findByPhone(
    List<String> phoneVariants,
  ) async {
    for (final field in ['phone', 'phoneNumber']) {
      for (final value in phoneVariants) {
        final snap = await _users.where(field, isEqualTo: value).limit(1).get();
        if (snap.docs.isNotEmpty) return snap.docs.first;
      }
    }
    return null;
  }

  // Normalize: given a raw 9-digit number, produce both formats.
  static List<String> _phoneVariants(String phone) {
    // phone comes in as e.g '+966500000021' or '0500000021' or '500000021'
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), ''); // strip + and spaces
    // digits could be '966500000021' or '0500000021' or '500000021'
    final local9 = digits.length > 9 ? digits.substring(digits.length - 9) : digits;
    return [
      '+966$local9',   // e.g. +966500000021
      '0$local9',      // e.g. 0500000021
      local9,          // e.g. 500000021
      phone,           // pass through as-is in case it matches exactly
    ];
  }

  @override
  Future<bool> checkUserExistsByPhone(String phone) async {
    // نستخرج الـ 9 أرقام الأخيرة فقط للمقارنة
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final local9 = digits.length > 9 ? digits.substring(digits.length - 9) : digits;
    final e164 = '+966$local9';

    // نُشغّل استعلامَين بالتوازي بدل 8 استعلامات متتالية
    final results = await Future.wait([
      _users.where('phone', isEqualTo: e164).limit(1).get(),
      _users.where('phoneNumber', isEqualTo: e164).limit(1).get(),
    ]);

    return results.any((snap) => snap.docs.isNotEmpty);
  }

  @override
  Future<String?> getUidByPhoneAndPassword(String phone, String passwordHash) async {
    // First find the doc by phone (any format/field), then verify hash.
    final doc = await _findByPhone(_phoneVariants(phone));
    if (doc == null) return null;
    final storedHash = doc.data()['devPasswordHash'] as String?;
    if (storedHash == passwordHash) return doc.id;
    return null;
  }

  @override
  Future<String?> getUidByPhone(String phone) async {
    final doc = await _findByPhone(_phoneVariants(phone));
    return doc?.id;
  }
}
