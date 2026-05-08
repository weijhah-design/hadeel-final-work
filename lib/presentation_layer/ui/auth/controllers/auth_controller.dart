// ╔══════════════════════════════════════════════════════════════════════╗
// ║  متحكم المصادقة (Auth Controller)                                    ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذا المتحكم هو "الوسيط" بين الواجهات (الصفحات) وخدمات            ║
// ║  Firebase للمصادقة. يدير:                                           ║
// ║    1. تسجيل الدخول (برقم الهاتف + كلمة المرور)                     ║
// ║    2. إرسال رمز التحقق (sendPhoneOtp)                              ║
// ║    3. التحقق من الرمز (verifyPhoneOtp)                             ║
// ║    4. إنشاء حساب جديد (راكب أو شركة)                               ║
// ║    5. إدارة حالات التحميل والأخطاء والتنقل بين الصفحات            ║
// ║                                                                    ║
// ║  يستخدم ChangeNotifier لإعلام الواجهات بالتغييرات                 ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'package:flutter/material.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../api_gateway/gateway.dart';
import 'package:flutter_weijhah_app/microservices/auth_service/data/user_session.dart';

enum AuthNavigationEvent {
  none,
  navigateToHome,
  navigateToRegister,
  navigateToForgotPassword,
  navigateToRoleRouter,
  navigateToOtp,
  navigateToCompleteInfo,
  navigateToLogin,
  navigateToUserHome,
  navigateToDriverHome,
  navigateToAdminHome,
  navigateToCompanyHome,
}

class AuthController with ChangeNotifier {
  final ApiGateway _api = ApiGateway.instance;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _phoneError;
  String? get phoneError => _phoneError;

  String? _passError;
  String? get passError => _passError;

  String? _nameError;
  String? get nameError => _nameError;

  String? _emailError;
  String? get emailError => _emailError;

  bool _isButtonEnabled = false;
  bool get isButtonEnabled => _isButtonEnabled;

  AuthNavigationEvent _navigationEvent = AuthNavigationEvent.none;
  AuthNavigationEvent get navigationEvent => _navigationEvent;

  String? _verificationId;
  String? get verificationId => _verificationId;

  void setVerificationId(String id) {
    _verificationId = id;
  }

  void consumeNavigationEvent() {
    _navigationEvent = AuthNavigationEvent.none;
  }

  void validateLoginFields(String phone, String pass) {
    if (phone.isNotEmpty) {
      final isDigits = RegExp(r'^[0-9]+$').hasMatch(phone);
      final isLength = phone.length == 9;
      final noLeadingZero = !phone.startsWith('0');

      if (!isDigits || !isLength || !noLeadingZero) {
        _phoneError = 'رقم الهاتف يجب أن يتكون من 9 أرقام بدون الصفر';
      } else {
        _phoneError = null;
      }
    } else {
      _phoneError = null;
    }

    if (pass.isNotEmpty) {
      final hasMinLength = pass.length >= 8;
      final hasLetter = RegExp(r'[a-zA-Z]').hasMatch(pass);
      final hasNumber = RegExp(r'[0-9]').hasMatch(pass);

      if (!hasMinLength || !hasLetter || !hasNumber) {
        _passError = 'كلمة المرور يجب أن تستوفي الشروط';
      } else {
        _passError = null;
      }
    } else {
      _passError = null;
    }

    _isButtonEnabled =
        phone.isNotEmpty &&
        pass.isNotEmpty &&
        _phoneError == null &&
        _passError == null;

    notifyListeners();
  }

  Future<void> login(String phone, String password) async {
    _isLoading = true;
    _passError = null;
    notifyListeners();

    try {
      debugPrint('--- [AuthController] login started - DEPLOY MODE ---');

      final formattedPhone = '+966$phone';
      final email = '$formattedPhone@weijhah.com';

      /*
      ===========================================================
      DEPLOY MODE LOGIN
      ===========================================================

      تسجيل الدخول الحقيقي يتم فقط من خلال FirebaseAuth.

      مهم:
      لا نقرأ UID من Firestore.
      لا نستخدم devMode.
      لا نكمل التوجيه إذا فشل FirebaseAuth.

      هذا يمنع مشكلة:
      [firebase_storage/unauthenticated]
      لأن Firebase Storage يحتاج مستخدم مسجل دخول فعليًا.
      */
      final user = await _api
          .signIn(
            email: email,
            password: password,
          )
          .timeout(const Duration(seconds: 15));

      if (user == null) {
        _passError = 'رقم الجوال أو كلمة المرور غير صحيحة.';
        return;
      }

      final uid = user.uid;

      debugPrint('--- [AuthController] Firebase Auth success ---');
      debugPrint('--- [AuthController] authenticated uid: $uid ---');

      /*
      ملاحظة:
      UserSession لا يحفظ UID يدويًا.
      هو يقرأ UID من FirebaseAuth.currentUser.
      هذا السطر موجود فقط حتى لا تتعطل الأكواد القديمة.
      */
      UserSession.instance.setUid(uid);

      final userDoc = await _api.getUserData(uid);
      debugPrint('--- [AuthController] fetched user document: $userDoc ---');

      if (userDoc == null) {
        await _api.signOut();
        _passError = 'لم يتم العثور على بيانات المستخدم.';
        return;
      }

      final roleStr = userDoc['role']?.toString() ?? '';
      final role = roleStr.trim().toUpperCase();

      debugPrint('--- [AuthController] fetched role: $role ---');

      if (role == 'COMPANY') {
        final companyDoc = await FirebaseFirestore.instance
            .collection('companies')
            .doc(uid)
            .get();

        debugPrint(
          '--- [AuthController] fetched company document: ${companyDoc.data()} ---',
        );

        if (!companyDoc.exists) {
          await _api.signOut();
          _passError = 'لم يتم العثور على بيانات الشركة.';
          return;
        }

        final approvalStatus =
            (companyDoc.data()?['approvalStatus']?.toString() ??
                    companyDoc.data()?['status']?.toString() ??
                    'PENDING')
                .trim()
                .toUpperCase();

        debugPrint(
          '--- [AuthController] approvalStatus value: $approvalStatus ---',
        );

        if (approvalStatus == 'PENDING') {
          await _api.signOut();
          _passError = 'حساب الشركة قيد المراجعة حالياً.';
          return;
        }

        if (approvalStatus == 'REJECTED') {
          await _api.signOut();
          _passError = 'تم رفض حساب الشركة. يرجى مراجعة الإدارة.';
          return;
        }

        debugPrint('--- [AuthController] navigation target: CompanyHomePage ---');
        _navigationEvent = AuthNavigationEvent.navigateToCompanyHome;
        return;
      }

      if (role == 'PASSENGER' || role == 'USER') {
        debugPrint('--- [AuthController] navigation target: PassengerHomePage ---');
        _navigationEvent = AuthNavigationEvent.navigateToUserHome;
        return;
      }

      if (role == 'DRIVER') {
        debugPrint('--- [AuthController] navigation target: DriverHomePage ---');
        _navigationEvent = AuthNavigationEvent.navigateToDriverHome;
        return;
      }

      if (role == 'ADMIN') {
        debugPrint('--- [AuthController] navigation target: AdminHomePage ---');
        _navigationEvent = AuthNavigationEvent.navigateToAdminHome;
        return;
      }

      await _api.signOut();
      debugPrint(
        '--- [AuthController] ERROR: unknown role "$role" for uid: $uid ---',
      );
      _passError = 'تعذر تحديد نوع الحساب. يرجى التواصل مع الدعم.';
    } on TimeoutException {
      debugPrint('--- [AuthController] Login TimeoutException ---');
      _passError = 'استغرق تسجيل الدخول وقتاً طويلاً. تأكد من اتصالك.';
    } catch (e) {
      debugPrint('--- [AuthController] Login failed: $e ---');
      _passError = 'رقم الجوال أو كلمة المرور غير صحيحة.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> sendPhoneOtp(String phone) async {
    _isLoading = true;
    _phoneError = null;
    notifyListeners();

    try {
      final formattedPhone = "+966$phone";

      final exists = await _api.checkUserExistsByPhone(formattedPhone);
      if (exists) {
        _phoneError = 'هذا الرقم مسجل بالفعل. يرجى تسجيل الدخول.';
        _isLoading = false;
        notifyListeners();
        return;
      }

      await _api.sendPhoneOtp(
        phone: formattedPhone,
        onCodeSent: (String verId) {
          _verificationId = verId;
          _isLoading = false;
          _navigationEvent = AuthNavigationEvent.navigateToOtp;
          notifyListeners();
        },
        onError: (String err) {
          _phoneError = err;
          _isLoading = false;
          notifyListeners();
        },
      );
    } catch (e) {
      _phoneError = 'حدث خطأ غير متوقع';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> verifyPhoneOtp(String smsCode) async {
    if (_verificationId == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      final user = await _api.verifyPhoneOtp(
        verificationId: _verificationId!,
        smsCode: smsCode,
      );

      if (user != null) {
        _navigationEvent = AuthNavigationEvent.navigateToCompleteInfo;
      } else {
        _passError = 'رمز التحقق غير صحيح';
      }
    } catch (e) {
      _passError = 'رمز التحقق غير صحيح';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String id,
    required String role,
    required String city,
    required String district,
    required String phone,
    double? latitude,
    double? longitude,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      debugPrint(
        '--- [AuthController] Starting registration for phone: $phone ---',
      );

      final formattedPhone = '+966$phone';
      final generatedEmail = '$formattedPhone@weijhah.com';

      final user = await _api.register(
        email: generatedEmail,
        password: password,
      );

      if (user != null) {
        debugPrint(
          '--- [AuthController] Auth OK. UID: ${user.uid}. Saving Firestore profile... ---',
        );

        UserSession.instance.setUid(user.uid);

        /*
        Deploy Mode:
        لا نحفظ password hash في Firestore.
        كلمة المرور تدار فقط من Firebase Authentication.
        */
        await _api.createUserProfile(
          uid: user.uid,
          name: name,
          email: email,
          role: role,
          phone: formattedPhone,
          nationalId: id,
          city: city,
          district: district,
          latitude: latitude,
          longitude: longitude,
          devPasswordHash: null,
        );

        debugPrint(
          '--- [AuthController] Firestore profile saved successfully! ---',
        );

        _navigationEvent = AuthNavigationEvent.navigateToLogin;
      } else {
        debugPrint('--- [AuthController] register() returned null ---');
        _passError = 'فشل التسجيل الداخلي.';
      }
    } catch (e) {
      debugPrint('--- [AuthController] REGISTRATION FAILED: $e ---');
      _passError = 'حدث خطأ أثناء التسجيل. ${e.toString()}';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> registerCompany({
    required String representativeName,
    required String nationalId,
    required String phone,
    required String password,
    required String companyName,
    required String commercialRegNumber,
    required String transportLicenseNumber,
    required String email,
    required String city,
    List<String>? coverageAreas,
    String? bankName,
    String? accountNumber,
    String? price,
    String? university,
    String? companyDescription,
    String? workingHours,
    String? termsAndConditions,
    String? beneficiaryName,
    double? latitude,
    double? longitude,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      debugPrint(
        '--- [AuthController] Starting COMPANY registration for phone: $phone ---',
      );

      final formattedPhone = '+966$phone';
      final generatedEmail = '$formattedPhone@weijhah.com';

      final user = await _api.register(
        email: generatedEmail,
        password: password,
      );

      if (user != null) {
        debugPrint(
          '--- [AuthController] Auth OK. UID: ${user.uid}. Saving company profile... ---',
        );

        UserSession.instance.setUid(user.uid);

        /*
        Deploy Mode:
        لا نحفظ password hash للشركة أيضًا.
        FirebaseAuth هو المسؤول الوحيد عن كلمة المرور.
        */
        await _api.createUserProfile(
          uid: user.uid,
          name: representativeName,
          email: email,
          role: 'COMPANY',
          phone: formattedPhone,
          nationalId: nationalId,
          city: city,
          district: '',
          latitude: latitude,
          longitude: longitude,
          devPasswordHash: null,
        );

        debugPrint(
          '--- [AuthController] User profile saved for company representative ---',
        );

        await FirebaseFirestore.instance.collection('companies').doc(user.uid).set({
          'companyId': user.uid,
          'userId': user.uid,
          'companyName': companyName,
          'ownerName': representativeName,
          'city': city,
          'commercialRegistrationNumber': commercialRegNumber,
          'transportActivityLicenseNumber': transportLicenseNumber,
          'approvalStatus': 'pending',
          'approvedAt': null,
          'approvedBy': null,
          'rejectionReason': null,
          'isActive': false,
          'joinRequestId': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        debugPrint(
          '--- [AuthController] Company document saved successfully! ---',
        );

        _navigationEvent = AuthNavigationEvent.navigateToLogin;
      } else {
        debugPrint('--- [AuthController] registerCompany() returned null ---');
        _passError = 'فشل التسجيل الداخلي.';
      }
    } catch (e) {
      debugPrint('--- [AuthController] COMPANY REGISTRATION FAILED: $e ---');
      _passError = 'حدث خطأ أثناء التسجيل. ${e.toString()}';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void onForgotPasswordPressed() {
    _navigationEvent = AuthNavigationEvent.navigateToForgotPassword;
    notifyListeners();
  }

  void onCreateAccountPressed() {
    _navigationEvent = AuthNavigationEvent.navigateToRegister;
    notifyListeners();
  }
}