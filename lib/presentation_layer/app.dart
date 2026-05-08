/*
===========================================================
File: app.dart
Layer: Presentation Layer

الغرض من هذا الملف:
تشغيل التطبيق وفتح الصفحة الأولى.

الملف يُستخدم كنقطة دخول بديلة في بعض سياقات المشروع.
===========================================================
*/

import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/splash_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/routes/app_routes.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/login_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/phone_entry_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/auth/pages/role_router_page.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/admin/pages/admin_home_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/pages/user_home_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/company/pages/company_home_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/pages/driver_home_page.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      /// إخفاء شريط debug
      debugShowCheckedModeBanner: false,

      /// اسم التطبيق
      title: 'Weijhah',

      // [Production Cleanup]
      // Restored SplashPage as the entry point.
      // Previously hardcoded to DriverShellPage() which bypassed auth flow.
      home: const SplashPage(),

      routes: {
        AppRoutes.roleRouter: (_) => const RoleRouterPage(),
        AppRoutes.login: (_) => const LoginPage(),

        // التسجيل الحقيقي الآن يبدأ من PhoneEntryPage
        // بدل RegisterPage القديمة غير المستخدمة
        AppRoutes.register: (_) => const PhoneEntryPage(),

        AppRoutes.adminHome: (_) => AdminHomePage(),
        AppRoutes.userHome: (_) => const UserHomePage(),
        AppRoutes.companyHome: (_) => CompanyHomePage(),
        AppRoutes.driverHome: (_) => DriverHomePage(),
      },
    );
  }
}