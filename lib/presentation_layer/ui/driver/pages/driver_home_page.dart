import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';

import '../../driver/controllers/driver_account_controller.dart';
import '../controllers/driver_home_controller.dart';
import '../widgets/driver_support_dialog.dart';
import '../../../shared/theme/app_theme.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/notifications_bell_button.dart';
import 'package:flutter_weijhah_app/microservices/auth_service/data/user_session.dart';

/*
======================================================================
اسم الملف: driver_home_page.dart

الطبقة:
Presentation Layer / Driver / Pages

الهدف:
الصفحة الرئيسية للسائق.

ما تم الحفاظ عليه:
1- تصميم صفحة السائق الخاص بسمر.
2- كارد النظرة السريعة.
3- التحية باسم السائق.
4- التاريخ العربي.
5- زر الدعم.
6- زر الإشعارات المشترك.

ما تم تعديله هنا:
1- جعل driverId يعتمد على UserSession / FirebaseAuth بدل القيمة الثابتة.
2- الإبقاء على DriverHomeController لجلب الإحصائيات.
3- الإبقاء على DriverAccountController لجلب اسم السائق.
4- عدم إضافة أزرار ARRIVED / BOARDED / NO_SHOW هنا لأنها ليست جزءًا من UI الحالي.

مهم:
هذا الملف الآن يحافظ على UI الحالي بدون كسر منطق الصفحة.
======================================================================
*/

class DriverHomePage extends StatefulWidget {
  const DriverHomePage({super.key});

  @override
  State<DriverHomePage> createState() => _DriverHomePageState();
}

class _DriverHomePageState extends State<DriverHomePage> {
  final DriverHomeController homeController = DriverHomeController();
  final DriverAccountController accountController = DriverAccountController();

  /*
  ======================================================================
  driverId

  الغرض:
  حفظ معرف السائق الحالي لاستخدامه في:
  - زر الإشعارات
  - إرسال رسالة الدعم
  - أي منطق لاحق يحتاج معرفة السائق الحالي

  المصدر:
  1) UserSession.instance.uid
  2) FirebaseAuth.instance.currentUser?.uid
  3) driver_demo_1 كقيمة احتياطية مؤقتة وقت التجربة
  ======================================================================
  */
  late final String driverId;

  @override
  void initState() {
    super.initState();

    /*
    ====================================================================
    تهيئة driverId

    نحاول أولًا قراءته من UserSession لأنه المصدر الموحد في المشروع،
    وإذا لم يكن موجودًا نرجع إلى FirebaseAuth،
    وإذا لم يكن المستخدم مسجل دخول أثناء التجربة نستخدم قيمة مؤقتة.
    ====================================================================
    */
    driverId = UserSession.instance.uid ??
        FirebaseAuth.instance.currentUser?.uid ??
        'driver_demo_1';

    /*
    ====================================================================
    تحميل بيانات الصفحة عند فتحها

    - loadStats:
      يجلب إحصائيات رحلات السائق.
    - loadDriverAccountData:
      يجلب بيانات حساب السائق لعرض الاسم في التحية.
    ====================================================================
    */
    homeController.loadStats();
    accountController.loadDriverAccountData();
  }

  /*
  ======================================================================
  _showSupportDialog

  الغرض:
  فتح نافذة الدعم الخاصة بالسائق وتمرير driverId الحالي لها.
  ======================================================================
  */
  void _showSupportDialog() {
    showDriverSupportDialog(
      context,
      driverId: driverId,
    );
  }

  @override
  void dispose() {
    /*
    ====================================================================
    تنظيف الكنترولرز عند إغلاق الصفحة
    ====================================================================
    */
    homeController.dispose();
    accountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              /*
              ============================================================
              Header

              يحتوي على:
              - عنوان الصفحة
              - زر الدعم
              - زر الإشعارات المشترك
              ============================================================
              */
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    const Text(
                      'الرئيسية',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            color: AppColors.textDark,
                            size: 24,
                          ),
                          onPressed: _showSupportDialog,
                        ),

                        /*
                        ==================================================
                        NotificationsBellButton

                        زر إشعارات مشترك بدل تكرار منطق:
                        - قراءة الإشعارات
                        - عرض badge
                        - فتح نافذة الإشعارات

                        يتم تمرير driverId الحالي حتى تظهر إشعارات السائق.
                        ==================================================
                        */
                        NotificationsBellButton(
                          userId: driverId,
                          iconColor: AppColors.textDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.divider),

              Expanded(
                child: AnimatedBuilder(
                  /*
                  ========================================================
                  AnimatedBuilder

                  يستمع إلى:
                  - homeController
                  - accountController

                  حتى يعيد بناء الصفحة عند:
                  - انتهاء تحميل الإحصائيات
                  - وصول بيانات الحساب
                  - حدوث خطأ
                  ========================================================
                  */
                  animation: Listenable.merge([
                    homeController,
                    accountController,
                  ]),
                  builder: (context, _) {
                    final bool isLoading =
                        homeController.isLoading || accountController.isLoading;

                    /*
                    ======================================================
                    اسم السائق

                    إذا لم تصل البيانات بعد نعرض ...
                    ======================================================
                    */
                    final String driverName =
                        accountController.data.fullName.isNotEmpty
                            ? accountController.data.fullName
                            : '...';

                    /*
                    ======================================================
                    عرض رسالة الخطأ إن وجدت
                    ======================================================
                    */
                    if (homeController.errorMessage != null) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            homeController.errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ),
                      );
                    }

                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                      child: Column(
                        children: [
                          if (isLoading)
                            const Padding(
                              padding: EdgeInsets.only(top: 40),
                              child: CircularProgressIndicator(),
                            )
                          else
                            /*
                            ==============================================
                            Quick Overview Card

                            تعرض:
                            - اسم السائق
                            - تاريخ اليوم بالعربي
                            - إجمالي الرحلات
                            - الرحلات المنجزة
                            - الرحلات المتبقية
                            ==============================================
                            */
                            _QuickOverviewCard(
                              driverName: driverName,
                              completed: homeController.completedTrips,
                              totalTrips: homeController.totalTrips,
                              remaining: homeController.remainingTrips,
                            ),

                          const SizedBox(height: 16),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/*
======================================================================
_QuickOverviewCard

الغرض:
كارد النظرة السريعة في الصفحة الرئيسية للسائق.

يعرض:
1- تحية باسم السائق
2- تاريخ اليوم بالعربي
3- إحصائيات الرحلات
======================================================================
*/
class _QuickOverviewCard extends StatelessWidget {
  final String driverName;
  final int totalTrips;
  final int remaining;
  final int completed;

  const _QuickOverviewCard({
    required this.driverName,
    required this.totalTrips,
    required this.remaining,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.fieldBg),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /*
          ================================================================
          تحية السائق
          ================================================================
          */
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'مرحبا كابتن $driverName',
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.waving_hand_rounded,
                size: 20,
                color: Color(0xFFF59E0B),
              ),
            ],
          ),

          const SizedBox(height: 4),

          /*
          ================================================================
          تاريخ اليوم باللغة العربية
          ================================================================
          */
          Text(
            DateFormat("EEEE - d MMMM", 'ar').format(DateTime.now()),
            style: const TextStyle(
              color: AppColors.textGrey,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 18),

          /*
          ================================================================
          إحصائيات الرحلات
          ================================================================
          */
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _StatTile(
                      label: 'إجمالي الرحلات',
                      value: totalTrips.toString(),
                      icon: Icons.directions_bus_rounded,
                    ),
                    const SizedBox(height: 12),
                    _StatTile(
                      label: 'متبقية',
                      value: remaining.toString(),
                      icon: Icons.remove_circle_outline_rounded,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  icon: Icons.verified_rounded,
                  label: 'منجزة',
                  value: completed.toString(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/*
======================================================================
_StatTile

الغرض:
مربع صغير داخل كارد النظرة السريعة يعرض:
- أيقونة
- عنوان الإحصائية
- القيمة
======================================================================
*/
class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.fieldBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          /*
          ================================================================
          أيقونة الإحصائية
          ================================================================
          */
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 20, color: AppColors.textDark),
          ),

          const SizedBox(width: 12),

          /*
          ================================================================
          اسم الإحصائية
          ================================================================
          */
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.start,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: AppColors.textGrey,
              ),
            ),
          ),

          const SizedBox(width: 12),

          /*
          ================================================================
          قيمة الإحصائية
          ================================================================
          */
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }
}