/*/*
======================================================================
اسم الملف: trip_live_notifications.dart

المسار:
lib/shared/services/notification_service/trip_live_notifications.dart

الهدف بعد هذا التعديل:
جعل Cloud Functions هو المصدر الرئيسي الوحيد للإشعارات الرسمية
التشغيلية المرتبطة بحالة الرحلة، مع الإبقاء على هذا الملف فقط لـ:

1) chatMessage
2) replanningDone
3) watchUnreadCount
4) الإرسال الموحد إلى notifications + fcm_triggers

[التحسين في هذه النسخة]
──────────────────────────────
تمت إزالة التكرار في تحديد هل نوع الإشعار requiresAction أم لا.

سابقًا:
- كان هذا الملف يحدد requiresAction محليًا عبر _requiresAction()
- بينما NotificationCatalog يملك نفس المعرفة أيضًا

الآن:
- أصبح NotificationCatalog هو المرجع الموحد
- وهذا يقلل احتمال عدم التوافق مستقبلًا

مهم:
──────────────────────────────
هذا التحسين لا يغير:
- بنية notifications collection
- بنية fcm_triggers
- طريقة إرسال chatMessage
- طريقة إرسال replanningDone
- ولا يغير أي لوجك تشغيلي

بل فقط:
يوحد مصدر الحقيقة الخاص بكون الإشعار Action أو لا.
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/helpers/notification_catalog.dart';

enum TripNotificationType {
  driverOnTheWay,
  driverArrived,
  boardingConfirmed,
  dropoffCompleted,
  replanningDone,
  chatMessage,

  // تنبيهات مؤقتة
  driverTripReminder,
  driverTripStartNow,
  passengerDriverApproaching,

  // أنواع إضافية
  bookingCancelled,
  pickupSkippedNoShow,
  driverLateWarning,
}

class TripLiveNotifications {
  TripLiveNotifications._();
  static final TripLiveNotifications instance = TripLiveNotifications._();

  final _db = FirebaseFirestore.instance;

  // ====================================================================
  // إشعارات الراكب الرسمية
  // ====================================================================

  Future<void> notifyDriverOnTheWay({
    required String passengerId,
    required String tripId,
    required String bookingId,
    required String etaText,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyDriverOnTheWay تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyDriverArrived({
    required String passengerId,
    required String tripId,
    required String bookingId,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyDriverArrived تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyBoardingConfirmed({
    required String passengerId,
    required String tripId,
    required String bookingId,
    required String etaToDestination,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyBoardingConfirmed تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyDropoffCompleted({
    required String passengerId,
    required String tripId,
    required String bookingId,
    required String driverName,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyDropoffCompleted تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyPassengerDriverApproaching({
    required String passengerId,
    required String tripId,
    required int minutesLeft,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyPassengerDriverApproaching تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyBookingCancelled({
    required String passengerId,
    required String tripId,
    required String bookingId,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyBookingCancelled تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyPickupSkippedNoShow({
    required String passengerId,
    required String tripId,
    required String bookingId,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyPickupSkippedNoShow تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  // ====================================================================
  // إشعارات السائق
  // ====================================================================

  Future<void> notifyReplanningDone({
    required String driverId,
    required String tripId,
    required String reason,
    required int newStopsCount,
  }) =>
      _send(
        to: driverId,
        type: TripNotificationType.replanningDone,
        title: 'تم تحديث مسار الرحلة ⚡',
        body: '$reason — $newStopsCount محطة متبقية',
        referenceId: tripId,
        data: {
          'tripId': tripId,
          'reason': reason,
          'newStopsCount': newStopsCount,
        },
      );

  Future<void> notifyDriverTripReminder({
    required String driverId,
    required String tripId,
    required String tripName,
    required int minutesLeft,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyDriverTripReminder تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyDriverTripStartNow({
    required String driverId,
    required String tripId,
    required String tripName,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyDriverTripStartNow تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  Future<void> notifyDriverLateWarning({
    required String driverId,
    required String tripId,
    required String tripName,
  }) async {
    debugPrint(
      'ℹ️ [TripNotif Disabled] notifyDriverLateWarning تم تعطيلها في Flutter '
      'لأن Cloud Functions أصبحت المصدر الرئيسي.',
    );
  }

  // ====================================================================
  // إشعارات الدردشة — مشتركة
  // ====================================================================
  //
  // هذا الإشعار يحمل بيانات كافية لفتح الشات مباشرة:
  // - tripId
  // - senderId
  // - senderName
  // - senderIsDriver
  // - targetId
  // - passengerId
  //
  // ملاحظات مهمة:
  // 1) to          = مستلم الإشعار (الطرف الآخر)
  // 2) targetId    = الشخص الذي يجب فتح المحادثة معه عند الضغط
  // 3) passengerId = معرف شات الرحلة لأن مسار الرسائل مبني عليه
  //
  Future<void> notifyChatMessage({
    required String to,
    required String tripId,
    required String senderId,
    required String senderName,
    required String messageText,
    required String targetId,
    required String passengerId,
    required bool senderIsDriver,
  }) =>
      _send(
        to: to,
        type: TripNotificationType.chatMessage,
        title: 'رسالة من $senderName 💬',
        body: messageText.length > 80
            ? '${messageText.substring(0, 80)}...'
            : messageText,
        referenceId: tripId,
        data: {
          'tripId': tripId,
          'senderId': senderId,
          'senderName': senderName,
          'senderIsDriver': senderIsDriver,
          'targetId': targetId,
          'passengerId': passengerId,
          'openChat': true,
        },
      );

  // ====================================================================
  // watchUnreadCount
  // ====================================================================

  Stream<int> watchUnreadCount(String userId) {
    return _db
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  // ====================================================================
  // Helpers
  // ====================================================================

  /*
  ======================================================================
  _requiresAction
  ======================================================================

  الهدف:
  تحديد هل هذا النوع من الإشعارات يحتاج Action من المستخدم.

  التحسين هنا:
  بدل أن نكرر المعرفة محليًا، نرجع إلى NotificationCatalog
  باعتباره المرجع الرسمي الموحد.

  الفائدة:
  - تقليل التكرار
  - تقليل احتمال عدم التوافق مستقبلاً
  - توحيد behavior بين:
    * الإرسال
    * العرض
    * التنفيذ عند الضغط
  */
  bool _requiresAction(TripNotificationType type) {
    return NotificationCatalog.isActionType(type.name);
  }

  /*
  ======================================================================
  _send
  ======================================================================

  الهدف:
  إرسال الإشعار بشكل موحد إلى:
  1) notifications  → سجل الإشعارات داخل التطبيق
  2) fcm_triggers   → trigger للتنبيه الخارجي عبر FCM

  ملاحظات:
  - نستخدم batch حتى نضمن كتابة المستندين معًا
  - إذا فشل الإرسال لا نرمي exception للخارج
    لأن بعض الاستدعاءات تعتبر الإشعار خطوة مكمّلة لا أساسية
  */
  Future<void> _send({
    required String to,
    required TripNotificationType type,
    required String title,
    required String body,
    required String referenceId,
    required Map<String, dynamic> data,
  }) async {
    try {
      final batch = _db.batch();
      final now = FieldValue.serverTimestamp();

      final notifRef = _db.collection('notifications').doc();
      batch.set(notifRef, {
        'notificationId': notifRef.id,
        'userId': to,
        'title': title,
        'body': body,
        'type': type.name,
        'referenceId': referenceId,
        'data': data,
        'isRead': false,
        'readAt': null,
        'requiresAction': _requiresAction(type),
        'createdAt': now,
        'updatedAt': now,
      });

      final triggerRef = _db.collection('fcm_triggers').doc();
      batch.set(triggerRef, {
        'to': to,
        'title': title,
        'body': body,
        'type': type.name,
        'referenceId': referenceId,
        'data': data,
        'processed': false,
        'createdAt': now,
      });

      await batch.commit();

      debugPrint('📨 [TripNotif] ${type.name} → $to | $title');
    } catch (e) {
      debugPrint('⚠️ [TripNotif] فشل الإرسال: $e');
    }
  }
}
*/