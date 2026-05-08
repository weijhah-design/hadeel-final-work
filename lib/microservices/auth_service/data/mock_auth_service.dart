import 'dart:async';
import '../models/auth_user.dart';
import '../domain/i_auth_service.dart';

class MockAuthService implements IAuthService {
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  @override
  Stream<AuthUser?> get onAuthStateChanged => _controller.stream;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser?> signIn({
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    _currentUser = AuthUser(
      uid: 'mock_uid_123',
      email: email,
      displayName: 'User التجريبي',
    );
    _controller.add(_currentUser);
    return _currentUser;
  }

  @override
  Future<AuthUser?> register({
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    _currentUser = AuthUser(
      uid: 'mock_uid_123',
      email: email,
      displayName: 'User التجريبي',
    );
    _controller.add(_currentUser);
    return _currentUser;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> sendPhoneOtp({
    required String phone,
    required Function(String) onCodeSent,
    required Function(String) onError,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    // في وضع التجريب، نعتبر الإرسال نجح دائماً ونعطي ID وهمي
    onCodeSent('mock_verification_id');
  }

  @override
  Future<AuthUser?> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    // الرمز الصحيح هو 1234
    if (smsCode == '1234') {
      _currentUser = AuthUser(
        uid: 'mock_uid_123',
        email: 'mock@weijhah.com',
        displayName: 'User التجريبي',
      );
      _controller.add(_currentUser);
      return _currentUser;
    } else {
      throw Exception('Invalid OTP');
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    String? emailFallback,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    // في الوضع التجريبي، نعتبر العملية نجحت دائماً
  }
}
