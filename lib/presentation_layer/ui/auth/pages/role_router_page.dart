/*
======================================================================
اسم الملف:
role_router_page.dart

المسار:
lib/presentation_layer/ui/auth/pages/role_router_page.dart

الطبقة:
Presentation Layer / Authentication / Pages

الغرض من الصفحة:
هذه الصفحة تعمل كـ "موجّه أدوار" بعد تسجيل الدخول.

فكرتها الأساسية:
بدلاً من أن كل صفحة تقرر بنفسها أين يذهب المستخدم بعد المصادقة،
تأتي هذه الصفحة لتكون نقطة مركزية تقرر الوجهة الصحيحة بناءً على:

1) هل يوجد مستخدم مسجل دخول حاليًا؟
2) ما هو دور هذا المستخدم داخل قاعدة البيانات؟
3) ثم توجيهه إلى الصفحة المناسبة:
   - راكب
   - سائق
   - شركة
   - إدارة

المهام التي تقوم بها الصفحة:
1) الاستماع إلى authStateChanges من خلال ApiGateway
2) التحقق هل هناك مستخدم مسجل دخول أم لا
3) إذا لم يوجد مستخدم:
   - يتم توجيهه إلى صفحة تسجيل الدخول
4) إذا وجد مستخدم:
   - يتم تهيئة FCM لهذا المستخدم مرة واحدة فقط
   - ثم قراءة role من قاعدة البيانات
   - ثم توجيهه إلى الواجهة المناسبة حسب نوع الحساب

ملاحظات مهمة:
- هذه الصفحة لا تنشئ المستخدم ولا تسجل دخوله
- هي فقط تقرر "إلى أين يذهب"
- تم تعديلها لتدعم الأدوار الموحدة الجديدة:
  ADMIN / COMPANY / DRIVER / PASSENGER
- مع الإبقاء على دعم القيم القديمة الصغيرة احتياطًا:
  admin / company / driver / user
======================================================================
*/

import 'package:flutter/material.dart';
import '../../../../api_gateway/gateway.dart';
import '../../../../microservices/auth_service/models/auth_user.dart';
import '../../../routes/app_routes.dart';
import '../../../../microservices/notification_service/fcm_token_service.dart';

class RoleRouterPage extends StatefulWidget {
  const RoleRouterPage({super.key});

  @override
  State<RoleRouterPage> createState() => _RoleRouterPageState();
}

class _RoleRouterPageState extends State<RoleRouterPage> {
  final ApiGateway _api = ApiGateway.instance;

  /*
  ======================================================================
  هذا المتغير يُستخدم لمنع تهيئة FCM أكثر من مرة
  ======================================================================

  الفكرة:
  أحيانًا يعاد بناء الصفحة أكثر من مرة بسبب تغيرات الواجهة،
  ولو لم نحتفظ بآخر userId تمت تهيئته، قد نكرر initForUser بلا داعٍ.
  */
  String? _lastInitializedFcmUserId;

  @override
  void dispose() {
    /*
    ====================================================================
    عند التخلص من الصفحة
    ====================================================================

    لا نحذف التوكن من Firestore هنا،
    فقط نلغي الاستماع المحلي إن وجد داخل خدمة FCM.
    */
    FcmTokenService.instance.clearLocalListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    /*
    ====================================================================
    StreamBuilder للاستماع لحالة تسجيل الدخول
    ====================================================================

    نستمع إلى authStateChanges القادمة من ApiGateway:
    - إذا كان هناك مستخدم → نحدد دوره
    - إذا لم يوجد مستخدم → نعيده لصفحة الدخول
    */
    return StreamBuilder<AuthUser?>(
      stream: _api.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return _loading();
        }

        final user = snap.data;

        /*
        ==================================================================
        إذا لا يوجد مستخدم مسجل دخول
        ==================================================================

        نوجّه مباشرة إلى صفحة تسجيل الدخول
        */
        if (user == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushReplacementNamed(context, AppRoutes.login);
          });
          return _loading();
        }

        /*
        ==================================================================
        تهيئة FCM للمستخدم الحالي مرة واحدة فقط
        ==================================================================
        */
        _ensureFcmInitialized(user.uid);

        /*
        ==================================================================
        بعد التأكد من وجود مستخدم
        ==================================================================

        نقرأ role من قاعدة البيانات لتحديد الصفحة المناسبة.
        */
        return FutureBuilder<String?>(
          future: _api.getUserRole(user.uid),
          builder: (context, roleSnap) {
            if (roleSnap.connectionState == ConnectionState.waiting) {
              return _loading();
            }

            /*
            ==============================================================
            توحيد قراءة الدور
            ==============================================================

            نحول role إلى uppercase حتى ندعم:
            - القيم الجديدة: ADMIN / COMPANY / DRIVER / PASSENGER
            - وأيضًا القيم القديمة الصغيرة مثل admin / company / driver / user
            */
            final rawRole = roleSnap.data ?? '';
            final role = rawRole.trim().toUpperCase();

            if (role == 'ADMIN') {
              return _redirect(context, AppRoutes.adminShell);
            } else if (role == 'COMPANY') {
              return _redirect(context, AppRoutes.companyHome);
            } else if (role == 'DRIVER') {
              return _redirect(context, AppRoutes.driverHome);
            } else if (role == 'PASSENGER' || role == 'USER') {
              return _redirect(context, AppRoutes.userHome);
            } else {
              /*
              ============================================================
              في حال لم يكن الدور معروفًا
              ============================================================

              نوجّه افتراضيًا إلى واجهة الراكب كحل احتياطي،
              ويمكن لاحقًا استبدال هذا بتوجيه لصفحة خطأ أو دعم فني.
              */
              return _redirect(context, AppRoutes.userHome);
            }
          },
        );
      },
    );
  }

  /*
  ======================================================================
  _ensureFcmInitialized
  ======================================================================

  الغرض:
  تهيئة FCM للمستخدم الحالي مرة واحدة فقط.

  لماذا؟
  لأن الصفحة قد تُعاد بناؤها عدة مرات،
  ولا نريد تكرار initForUser لنفس المستخدم في كل rebuild.
  */
  void _ensureFcmInitialized(String userId) {
    if (_lastInitializedFcmUserId == userId) return;

    _lastInitializedFcmUserId = userId;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await FcmTokenService.instance.initForUser(userId);
    });
  }

  /*
  ======================================================================
  _loading
  ======================================================================

  الغرض:
  إظهار شاشة تحميل بسيطة أثناء:
  - انتظار auth state
  - انتظار role
  - أو أثناء تنفيذ التوجيه
  */
  Widget _loading() {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  /*
  ======================================================================
  _redirect
  ======================================================================

  الغرض:
  تنفيذ التوجيه إلى route معين بعد انتهاء build الحالي.

  لماذا نستخدم addPostFrameCallback؟
  حتى لا يتم استدعاء Navigator أثناء بناء الواجهة مباشرة،
  لأن ذلك قد يسبب مشاكل في Flutter.
  */
  Widget _redirect(BuildContext context, String route) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.pushReplacementNamed(context, route);
    });
    return _loading();
  }
}
