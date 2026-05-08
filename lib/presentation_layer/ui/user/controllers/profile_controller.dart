// استيراد المكتبات اللازمة
import 'package:flutter/material.dart';
import '../../../../api_gateway/gateway.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import 'package:firebase_storage/firebase_storage.dart';

// كنترولر إدارة الملف الشخصي (Profile)
class ProfileController with ChangeNotifier {
  // نسخة من بوابة البيانات (ApiGateway)
  final ApiGateway _api = ApiGateway.instance;

  // متغيرات لحالة التحميل والبيانات
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _name;
  String? get name => _name;

  String? _phone;
  String? get phone => _phone;

  String? _email;
  String? get email => _email;

  String? _nationalId;
  String? get nationalId => _nationalId;

  String? _city;
  String? get city => _city;

  String? _district;
  String? get district => _district;

  double? _latitude;
  double? get latitude => _latitude;

  double? _longitude;
  double? get longitude => _longitude;

  String? _profileImageUrl;
  String? get profileImageUrl => _profileImageUrl;

  // دالة تجلب بيانات اليوزر من قاعدة البيانات
  Future<void> fetchUserData() async {
    final uid = UserSession.instance.uid; // معرف اليوزر
    if (uid == null) {
      debugPrint('[ProfileController] No UID in UserSession.');
      return;
    }

    _isLoading = true; // بدء التحميل
    notifyListeners(); // تنبيه الواجهة

    try {
      debugPrint('[ProfileController] Fetching data for UID: $uid');
      // طلب البيانات من البوابة
      final data = await _api.getUserData(uid);
      if (data != null) {
        // توزيع البيانات على المتغيرات المحلية (مع التحقق من الأسماء المختلفة للحقول)
        _name = data['name'] ?? data['fullName'] ?? 'مستخدم';
        _phone = data['phone'] ?? data['phoneNumber'] ?? 'غير متوفر';
        _email = data['email'] ?? '';
        _nationalId = data['id'] ?? data['nationalId'] ?? '';
        _city = data['city'] ?? '';
        _district = data['district'] ?? '';
        _latitude = (data['latitude'] as num?)?.toDouble();
        _longitude = (data['longitude'] as num?)?.toDouble();
        _profileImageUrl = data['profileImageUrl'] as String?;
        debugPrint('[ProfileController] Loaded Profile details');
      } else {
        debugPrint('[ProfileController] No data found in Firestore for UID: $uid');
      }
    } catch (e) {
      debugPrint('[ProfileController] Error fetching user data: $e');
    } finally {
      _isLoading = false; // انتهاء التحميل
      notifyListeners();
    }
  }

  // دالة ترفع صورة الملف الشخصي للتخزين السحابي
  Future<bool> uploadProfileImage(dynamic fileBytes) async {
    final uid = UserSession.instance.uid;
    if (uid == null) return false;

    _isLoading = true;
    notifyListeners();

    try {
      // تحديد مسار حفظ الصورة في الفايربيز ستورج
      final storageRef = FirebaseStorage.instance.ref().child('profiles/passenger_${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      final metadata = SettableMetadata(contentType: 'image/jpeg');
      
      // رفع البيانات
      final uploadTask = storageRef.putData(fileBytes, metadata);
      final snapshot = await uploadTask;
      // جلب رابط الصورة بعد الرفع
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      // تحديث رابط الصورة في قاعدة بيانات اليوزر
      await _api.updateUserProfile(uid, {'profileImageUrl': downloadUrl});
      
      _profileImageUrl = downloadUrl; // تحديث الرابط محلياً
      return true;
    } catch (e) {
      debugPrint('[ProfileController] Error uploading profile image: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // دالة تحديث بيانات الملف الشخصي نصياً
  Future<bool> updateProfile({
    required String newName,
    required String newPhone,
    required String newEmail,
    required String newNationalId,
    required String newCity,
    required String newDistrict,
    double? latitude,
    double? longitude,
  }) async {
    final uid = UserSession.instance.uid;
    if (uid == null) return false;

    _isLoading = true;
    notifyListeners();

    try {
      // تجهيز البيانات للإرسال
      final Map<String, dynamic> dataToUpdate = {
        'fullName': newName,
        'phoneNumber': newPhone,
        'email': newEmail,
        'id': newNationalId,
        'city': newCity,
        'district': newDistrict,
        'name': newName, // حقل مكرر للتوافق
        'phone': newPhone,
      };

      if (latitude != null) dataToUpdate['latitude'] = latitude;
      if (longitude != null) dataToUpdate['longitude'] = longitude;

      // إرسال البيانات المحدثة للبوابة
      await _api.updateUserProfile(uid, dataToUpdate);

      // تحديث الحالة المحلية فوراً
      _name = newName;
      _phone = newPhone;
      _email = newEmail;
      _nationalId = newNationalId;
      _city = newCity;
      _district = newDistrict;
      if (latitude != null) _latitude = latitude;
      if (longitude != null) _longitude = longitude;
      
      return true;
    } catch (e) {
      debugPrint('[ProfileController] Error updating profile: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
