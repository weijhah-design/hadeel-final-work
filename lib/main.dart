/*
===========================================================
File: main.dart
Layer: Application Entry Point

الهدف من الملف:
هذا الملف هو نقطة البداية الرئيسية للتطبيق.

المسؤوليات:
1) تهيئة Flutter قبل تشغيل أي Plugin
2) تهيئة Firebase قبل تشغيل التطبيق
3) تهيئة Firebase Messaging بشكل عام
4) تفعيل App Check
5) ربط background handler للإشعارات
6) تشغيل التطبيق من شاشة البداية SplashPage

ملاحظات:
- App Check في وضع التطوير يستخدم Debug Provider
- في الإنتاج يتم استخدام Play Integrity تلقائيًا
===========================================================
*/

import 'dart:io' show Platform;

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:flutter_weijhah_app/infra/config/firebase_options.dart';
import 'package:flutter_weijhah_app/presentation_layer/routes/app_routes.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/admin/pages/admin_home_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/admin/pages/admin_shell_page.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/login_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/phone_entry_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/splash_page.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/company/pages/company_home_page.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/driver/pages/driver_shell_page.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/user/controllers/passenger_booking_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/controllers/passenger_membership_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/controllers/passenger_navigation_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/pages/user_home_page.dart';

/// ===========================================================
/// دالة موحدة وآمنة لتهيئة Firebase
/// ===========================================================
Future<void> _ensureFirebaseInitialized() async {
  try {
    if (Firebase.apps.isEmpty) {
      if (kIsWeb) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      } else if (Platform.isAndroid) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      } else {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    }
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') {
      rethrow;
    }
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }
}

/// ===========================================================
/// تفعيل App Check
///
/// ── DEVELOPMENT (kDebugMode = true) ──
/// يستخدم Debug Provider → يطبع debug token في اللوج (Logcat).
/// يجب نسخ هذا الـ token وإضافته في:
///   Firebase Console → App Check → [اختر التطبيق الصحيح:
///   com.example.flutter_weijhah_app] → Manage debug tokens
/// ⚠️ تأكد أنك تضيف التوكن تحت التطبيق الصحيح وليس تطبيق آخر.
/// ⚠️ التوكن يتغير إذا حذفت التطبيق أو مسحت بيانات المحاكي.
///
/// ── PRODUCTION (kDebugMode = false) ──
/// يستخدم Play Integrity (Android) / App Attest (iOS).
/// يتطلب:
///   - إعداد Play Integrity في Google Cloud Console
///   - تسجيل SHA-1 و SHA-256 الصحيحة في Firebase Console
///   - ربط التطبيق في Google Play Console
/// ===========================================================
/// ===========================================================
/// تنبيه حول App Check في وضع التطوير:
///
/// لا تستخدم قيمة getToken() المطبوعة هنا كـ secret في Firebase Console.
/// التوكن الصحيح (Debug Secret) يطبع تلقائياً من مكتبة Firebase native في Logcat
/// تحت مسمى: "DebugAppCheckProvider: Enter this debug secret into the allow list..."
/// ===========================================================
Future<void> _logAppCheckToken() async {
  if (!kDebugMode) return;
  try {
    final token = await FirebaseAppCheck.instance.getToken();
    debugPrint('ℹ️ Firebase App Check (Verification Token): $token');
  } catch (e) {
    debugPrint('⚠️ Failed to get App Check token: $e');
  }
}

  Future<void> _activateAppCheck() async {
  await FirebaseAppCheck.instance.activate(
    androidProvider: kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
    appleProvider: kDebugMode ? AppleProvider.debug : AppleProvider.appAttest,
  );
  debugPrint('🔒 App Check activated in \\${kDebugMode ? "DEBUG" : "PRODUCTION"} mode '
      '(Android: \\${kDebugMode ? "DebugProvider" : "PlayIntegrity"}, '
      'Apple: \\${kDebugMode ? "DebugProvider" : "AppAttest"})');
}


/// ===========================================================
/// معالج الرسائل في الخلفية
/// ===========================================================
Future<void> _firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  await _ensureFirebaseInitialized();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('ar');

  /// 1) تهيئة Firebase
  await _ensureFirebaseInitialized();

  /// 2) تفعيل App Check
  await _activateAppCheck();
  await _logAppCheckToken();

  /// 3) ربط background handler
  FirebaseMessaging.onBackgroundMessage(
    _firebaseMessagingBackgroundHandler,
  );

  /// 4) Seed للتطوير فقط (معلّق في الإنتاج)
  // await resetTripLiveReady();
  // await seedTripLiveReady();

  // [Production Cleanup]
  // Removed seed calls (resetTripLiveReady / seedTripLiveReady) and
  // hardcoded devUserId FCM init. These were dev-only and are not
  // needed in production. FCM token is now initialized after real
  // user authentication inside the auth flow (SplashPage → login).

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => PassengerNavigationController(),
        ),
        ChangeNotifierProvider(
          create: (_) => PassengerBookingController(),
        ),
        ChangeNotifierProxyProvider2<
            PassengerNavigationController,
            PassengerBookingController,
            PassengerMembershipController>(
          create: (context) => PassengerMembershipController(
            context.read<PassengerNavigationController>(),
            context.read<PassengerBookingController>(),
          ),
          update: (context, navi, booking, previous) =>
              previous ?? PassengerMembershipController(navi, booking),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

/// ===========================================================
/// الكلاس الرئيسي للتطبيق
/// ===========================================================
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // [Production Cleanup]
      // Restored SplashPage as the entry point instead of hardcoded
      // DriverShellPage(driverId: '...'). 
      // SplashPage → WelcomePage → Login → role-based routing.

      // اسم التطبيق (يظهر في قائمة التطبيقات المفتوحة)
      title: 'وجهة',

      // نشيل علامة الـ Debug
      debugShowCheckedModeBanner: false,

      // نحدد شكل التطبيق (Theme) والخط المستخدم (خط تجوال العربي)
      theme: ThemeData(
        fontFamily: 'Tajawal',
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0E2233),
      ),

      // بداية التطبيق – أول صفحة تفتح للمستخدم هي شاشة الـ Splash (الشعار)
      home: const SplashPage(),

      // للاختبار المباشر: قم بتعليق السطر أعلاه وفعّل أحد الخيارات التالية:
      // home: const DriverShellPage(driverId: '5B8EqiFcGUVaojcSMRx0mZf0wyu2'),
      // home: const LoginPage(),

      routes: {
        AppRoutes.login: (_) => const LoginPage(),

        AppRoutes.register: (_) => const PhoneEntryPage(),

        AppRoutes.adminShell: (_) => AdminShellPage(
              key: AdminShellPage.shellKey,
            ),

        AppRoutes.adminHome: (_) => const AdminHomePage(),

        AppRoutes.userHome: (_) => const UserHomePage(),

        AppRoutes.companyHome: (_) => const CompanyHomePage(),

        AppRoutes.driverHome: (_) => const DriverShellPage(
              driverId: 'driver_demo_1',
            ),

        // مسار احتياطي قديم للـ driver
        '/driverHome': (_) => const DriverShellPage(
              driverId: 'driver_demo_1',
            ),
      },
    );
  }
}