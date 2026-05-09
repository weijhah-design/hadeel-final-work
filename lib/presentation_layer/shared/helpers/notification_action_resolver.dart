/*
======================================================================
اسم الملف: notification_action_resolver.dart

المسار المقترح:
lib/presentation_layer/shared/helpers/notification_action_resolver.dart

الطبقة:
Presentation Layer / Shared / Helpers

الهدف من الملف:
تجميع منطق "ماذا يحدث عند الضغط على الإشعار؟"
في مكان واحد فقط بدل تكراره داخل NotificationsPage
أو أي صفحة أخرى مستقبلًا.

لماذا هذا الملف مهم؟
──────────────────────────────
سابقًا كان منطق الإشعارات موزعًا داخل NotificationsPage نفسها:
- إذا كان الإشعار chatMessage → افتح الشات
- إذا كان الإشعار dropoffCompleted → افتح التقييم
- إذا لم يكن action → علّمه كمقروء

هذا الأسلوب يعمل، لكنه يسبب مشاكل على المدى الطويل:
1) الصفحة تصبح مزدحمة بمنطق لا يخص العرض فقط
2) أي نوع جديد من الإشعارات يحتاج تعديل داخل الصفحة
3) إذا أردنا إعادة استخدام نفس السلوك في مكان آخر
   سنضطر لتكرار نفس اللوجك

الحل الاحترافي:
──────────────────────────────
إنشاء Resolver مستقل تكون مسؤوليته الوحيدة:
- استقبال بيانات الإشعار
- فهم نوعه
- تنفيذ الإجراء المناسب

ما الذي يفعله هذا الملف؟
──────────────────────────────
1) يحدد هل الإشعار يحتاج action أم لا
2) ينفذ action حسب النوع:
   - فتح صفحة الشات
   - فتح نافذة التقييم
   - أو تعليم الإشعار كمقروء
3) يحافظ على توافق الإشعارات القديمة والجديدة

مهم جدًا:
──────────────────────────────
هذا الملف:
- لا يجلب قائمة الإشعارات
- لا يرسم أي عنصر UI في القائمة
- لا يحسب badge
- لا يقرر شكل الأيقونات
- لا يرسل إشعارات

بل فقط:
ينفذ السلوك المناسب بعد أن يضغط المستخدم على إشعار موجود بالفعل.
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/helpers/notification_catalog.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/pages/live_trip_chat_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/pages/trip_rating_dialog.dart';

class NotificationActionResolver {
  NotificationActionResolver._();

  /*
  ======================================================================
  isActionType
  ======================================================================

  الهدف:
  إرجاع هل هذا النوع من الإشعارات يحتاج إجراء مباشر من المستخدم أم لا.

  لماذا أبقيناه هنا رغم وجود NotificationCatalog؟
  - لتوفير واجهة بسيطة لبقية الملفات
  - حتى لا تضطر NotificationsPage لمعرفة تفاصيل الـ catalog
  - فيكفيها أن تسأل:
      هل هذا النوع Action Type؟
  */
  static bool isActionType(String type) =>
      NotificationCatalog.isActionType(type);

  /*
  ======================================================================
  handleTap
  ======================================================================

  هذه هي نقطة الدخول الرئيسية في هذا الملف.

  المدخلات:
  - context            : سياق الصفحة الحالية
  - notificationId     : رقم مستند الإشعار داخل notifications
  - currentUserId      : المستخدم الحالي (سائق أو راكب)
  - notificationData   : كامل بيانات مستند الإشعار

  ماذا تفعل؟
  - تقرأ النوع type
  - تقرأ البيانات الفرعية data
  - ثم تفوض التنفيذ إلى الدالة المناسبة حسب النوع

  لماذا هذا مهم؟
  لأنه يجعل NotificationsPage نفسها لا تحتوي if/else كثير،
  بل تستدعي resolver واحد فقط.
  */
  static Future<bool> handleTap({
    required BuildContext context,
    required String notificationId,
    required String currentUserId,
    required Map<String, dynamic> notificationData,
  }) async {
    final type = notificationData['type'] as String? ?? '';

    // البيانات الإضافية الخاصة بالإشعار
    // مثل:
    // - tripId
    // - bookingId
    // - driverName
    // - targetId
    // - passengerId
    final nestedData =
        (notificationData['data'] as Map<String, dynamic>?) ?? {};

    switch (type) {
      case 'dropoffCompleted':
        return _handleDropoffCompleted(
          context: context,
          notificationId: notificationId,
          currentUserId: currentUserId,
          data: nestedData,
        );

      case 'chatMessage':
        return _handleChatMessage(
          context: context,
          notificationId: notificationId,
          currentUserId: currentUserId,
          notificationData: notificationData,
          data: nestedData,
        );

      default:
        // أي نوع آخر لا يحتاج action خاص:
        // نعتبر الضغط عليه مجرد قراءة
        await _markAsRead(notificationId);
        return true;
    }
  }

  /*
  ======================================================================
  _handleDropoffCompleted
  ======================================================================

  الهدف:
  معالجة إشعار "اكتملت الرحلة/الإنزال" الذي يجب أن يفتح نافذة التقييم.

  السيناريو:
  - المستخدم يضغط على إشعار dropoffCompleted
  - نفتح TripRatingDialog
  - بعد إتمام التقييم:
      1) نحذف الإشعار
      2) نحدث booking.ratingPending = false

  لماذا نحذف الإشعار هنا؟
  لأن هذا النوع يعتبر action notification:
  يبقى موجودًا حتى يكمل المستخدم الإجراء المطلوب (التقييم).
  */
  static Future<bool> _handleDropoffCompleted({
    required BuildContext context,
    required String notificationId,
    required String currentUserId,
    required Map<String, dynamic> data,
  }) async {
    final bookingId  = data['bookingId']  as String? ?? '';
    final tripId     = data['tripId']     as String? ?? '';
    final driverName = data['driverName'] as String? ?? 'السائق';

    // ── الخطوة 1: نقرأ driverId و companyId من payload الإشعار مباشرة ──
    // Cloud Function أصبحت تُرسلهما بشكل صريح منذ الإصلاح.
    String driverId  = data['driverId']  as String? ?? '';
    String companyId = data['companyId'] as String? ?? '';

    // ── الخطوة 2: Fallback — نجلبهما من booking/trip إن كانا فارغين ──
    if (driverId.isEmpty || companyId.isEmpty) {
      try {
        // أولاً: من الحجز
        if (bookingId.isNotEmpty) {
          final bookingDoc = await FirebaseFirestore.instance
              .collection('bookings')
              .doc(bookingId)
              .get();
          final bd = bookingDoc.data() ?? {};
          if (driverId.isEmpty)  driverId  = bd['driverId']  as String? ?? '';
          if (companyId.isEmpty) companyId = bd['companyId'] as String? ?? '';
        }

        // ثانياً: من الرحلة إذا لم نجد في الحجز
        if ((driverId.isEmpty || companyId.isEmpty) && tripId.isNotEmpty) {
          final tripDoc = await FirebaseFirestore.instance
              .collection('trips')
              .doc(tripId)
              .get();
          final td = tripDoc.data() ?? {};
          if (driverId.isEmpty)  driverId  = td['driverId']  as String? ?? '';
          if (companyId.isEmpty) companyId = td['companyId'] as String? ?? '';
        }
      } catch (_) {
        // نتجاهل الخطأ — الحقول قد تبقى فارغة والنافذة تعمل بأمان
      }
    }

    if (!context.mounted) return false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TripRatingDialog(
        bookingId:  bookingId,
        tripId:     tripId,
        driverId:   driverId,
        userId:     currentUserId,
        passengerId: currentUserId,
        companyId:  companyId,
        driverName: driverName,
        onDone: () async {
          // 1) نحذف الإشعار لأنه انتهى غرضه
          await _deleteNotification(notificationId);

          // 2) نوقف حالة ratingPending في الحجز
          if (bookingId.isNotEmpty) {
            await FirebaseFirestore.instance
                .collection('bookings')
                .doc(bookingId)
                .update({'ratingPending': false});
          }
        },
      ),
    );

    return true;
  }

  /*
  ======================================================================
  _handleChatMessage
  ======================================================================

  الهدف:
  فتح صفحة الشات الصحيحة عند الضغط على إشعار chatMessage.

  لماذا هذه الدالة مهمة جدًا؟
  لأن هذه كانت أكبر نقطة ضعف سابقة في اللوجك:
  كان النظام يعتمد أحيانًا على tripId فقط ويستنتج driverId،
  وهذا لا يكفي دائمًا، خصوصًا عند السائق.

  ما الذي نفعله الآن؟
  1) نعتمد أولًا على البيانات الكاملة الجديدة داخل الإشعار:
     - tripId
     - targetId
     - senderIsDriver
     - passengerId
  2) وإذا كان الإشعار قديمًا ولا يحمل targetId
     نستخدم fallback متوافق مع النظام السابق.
  */
  static Future<bool> _handleChatMessage({
    required BuildContext context,
    required String notificationId,
    required String currentUserId,
    required Map<String, dynamic> notificationData,
    required Map<String, dynamic> data,
  }) async {
    /*
    ====================================================================
    tripId
    ====================================================================

    نحاول أولًا قراءته من data.tripId
    وإذا لم يوجد، نرجع إلى referenceId
    للحفاظ على التوافق مع إشعارات أقدم.
    */
    final tripId = data['tripId'] as String? ??
        notificationData['referenceId'] as String? ??
        '';

    /*
    ====================================================================
    senderIsDriver
    ====================================================================

    يحدد لنا من هو المرسل:
    - true  → المرسل سائق
    - false → المرسل راكب

    هذا مهم لتحديد Role الصفحة عند فتح الشات.
    */
    final senderIsDriver = data['senderIsDriver'] as bool? ?? true;

    /*
    ====================================================================
    passengerId
    ====================================================================

    مهم جدًا لأن مسار الشات في المشروع مبني على passengerId:
      trips/{tripId}/chats/{passengerId}/messages

    حتى لو لم نستخدمه دائمًا مباشرة في targetId،
    فهو مهم جدًا كبيانات معيارية للشات.
    */
    final passengerId = data['passengerId'] as String? ?? '';

    /*
    ====================================================================
    targetId
    ====================================================================

    هذا هو الطرف الآخر الذي يجب فتح المحادثة معه.

    في النظام الجديد:
    - إشعار الشات نفسه يجب أن يحمل targetId صراحة
    - وبالتالي لا نحتاج التخمين

    لكننا أبقينا fallback للإشعارات القديمة.
    */
    String targetId = data['targetId'] as String? ?? '';

    if (tripId.isEmpty) return false;

    /*
    ====================================================================
    fallback للإشعارات القديمة
    ====================================================================

    لماذا نحتاج هذا؟
    لأن بعض الإشعارات القديمة قد تكون مخزنة قبل التعديل،
    ولا تحتوي targetId داخل data.

    لذلك نحاول تقدير targetId بطريقة آمنة قدر الإمكان:
    - إذا المرسل سائقًا → المستلم راكب → الهدف غالبًا السائق نفسه
    - إذا المرسل راكبًا → المستلم سائق → الهدف غالبًا الراكب

    هذا ليس هو المسار المثالي،
    لكنه يحافظ على توافق الإشعارات القديمة.
    */
    if (targetId.isEmpty) {
      try {
        final tripDoc = await FirebaseFirestore.instance
            .collection('trips')
            .doc(tripId)
            .get();

        final driverId = tripDoc.data()?['driverId'] as String? ?? '';

        if (senderIsDriver) {
          // المستلم راكب → الهدف هو السائق
          targetId = driverId;
        } else {
          // المستلم سائق → الهدف هو الراكب
          targetId = passengerId;
        }
      } catch (_) {
        // إذا فشلنا، يبقى targetId فارغًا وسنوقف العملية بأمان
      }
    }

    if (targetId.isEmpty) return false;
    if (!context.mounted) return false;

    /*
    ====================================================================
    فتح صفحة الشات
    ====================================================================

    role:
    - إذا المرسل سائق → المستخدم الحالي راكب → نفتح الصفحة كـ passenger
    - إذا المرسل راكب → المستخدم الحالي سائق → نفتح الصفحة كـ driver
    */
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveTripChatPage(
          tripId: tripId,
          currentUserId: currentUserId,
          targetId: targetId,
          role: senderIsDriver ? ChatRole.passenger : ChatRole.driver,
        ),
      ),
    );

    /*
    ====================================================================
    بعد فتح الشات
    ====================================================================

    نحذف الإشعار لأن action المطلوب تم تنفيذه:
    المستخدم فتح المحادثة بالفعل.
    */
    await _deleteNotification(notificationId);
    return true;
  }

  /*
  ======================================================================
  _markAsRead
  ======================================================================

  الهدف:
  تعليم الإشعار كمقروء فقط.

  نستخدمها في:
  - الإشعارات التي لا تتطلب action خاص
  - أو عند الضغط على إشعار عادي

  لماذا نحفظ readAt؟
  حتى يبقى لدينا سجل أوضح:
  - متى قُرئ الإشعار
  - يفيد لاحقًا في analytics / debugging
  */
  static Future<void> _markAsRead(String notificationId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(notificationId)
        .update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  /*
  ======================================================================
  _deleteNotification
  ======================================================================

  الهدف:
  حذف إشعار action بعد أن يُنجز المستخدم الإجراء المطلوب.

  مثال:
  - chatMessage → بعد فتح الشات
  - dropoffCompleted → بعد إتمام التقييم
  */
  static Future<void> _deleteNotification(String notificationId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(notificationId)
        .delete();
  }
}