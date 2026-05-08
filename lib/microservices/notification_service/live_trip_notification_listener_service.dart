/*
======================================================================
اسم الملف:
live_trip_notification_listener_service.dart

المسار:
lib/microservices/notification_service/live_trip_notification_listener_service.dart

الطبقة:
Microservices / Notification Service

الهدف:
توفير طبقة استماع حيّة للإشعارات داخل التطبيق،
بحيث لا تبقى الإشعارات محصورة فقط في:
- زر الجرس
- صفحة NotificationsPage

بل يمكن أيضاً تحويلها إلى تفاعل حي داخل الصفحات المفتوحة مثل:
- TrackingPage للراكب
- DriverTripLivePage للسائق

الفكرة الأساسية:
────────────────────────────────────────────────────────────
Cloud Functions تنشئ الإشعارات رسميًا داخل:
notifications/{notificationId}

وهذا السيرفس:
1) يستمع لهذه الإشعارات لحظياً
2) يفلتر فقط ما يخص المستخدم الحالي
3) يفلتر فقط ما يخص الصفحة/الرحلة الحالية عند الحاجة
4) يمنع تكرار المعالجة داخل نفس الجلسة
5) يشغّل رد فعل UI مناسب:
   - SnackBar
   - Dialog
   - Callback مخصص من الصفحة
6) يعلّم الإشعارات العادية كمقروءة عند التعامل معها
   مع الإبقاء على action notifications بدون تعليم تلقائي افتراضيًا

لماذا هذا الملف مهم؟
────────────────────────────────────────────────────────────
لأن النظام الحالي عندك ممتاز من جهة:
- إنشاء الإشعار
- تخزينه
- عرضه في الجرس

لكن ينقصه layer تجعل الصفحة "تتفاعل" مباشرة مع الإشعار
إذا كانت مفتوحة أثناء حدوثه.

مهم:
────────────────────────────────────────────────────────────
- هذا الملف لا يغيّر Cloud Functions
- لا يغيّر NotificationsPage
- لا يغيّر NotificationsBellButton
- بل يضيف فقط Foreground Live Reactions Layer

[التعديل في هذه النسخة]
────────────────────────────────────────────────────────────
تمت إضافة دعم النوع الجديد:
- tripStarted

لماذا؟
لأن Cloud Functions أصبحت ترسل هذا الإشعار رسميًا عند
تحول trip.status إلى ACTIVE، وهذا يعني أن الراكب يجب أن
يستقبله أيضًا داخل TrackingPage إذا كانت الصفحة مفتوحة،
وليس فقط في الجرس أو Push Notification.

ما الذي أضفناه تحديدًا؟
1) callback اختياري: onTripStarted
2) دعم tripStarted داخل passengerTracking context
3) default behavior يعرض SnackBar إذا لم تعالج الصفحة
   هذا الإشعار بنفسها

هذا التعديل لا يغيّر بقية السلوك الحالي، بل يوسّع النظام
بطريقة متوافقة مع اللوجك الموجود.
======================================================================
*/

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// =====================================================================
/// نوع الصفحة/السياق الحالي الذي يستمع للإشعارات
/// =====================================================================
enum LiveTripListenerContextType {
  passengerTracking,
  driverTripLive,
  general,
}

/// =====================================================================
/// موديل مبسط لإشعار الرحلة الحي
///
/// الهدف:
/// تحويل مستند Firestore الخام إلى كائن أوضح وأسهل للاستخدام
/// داخل الصفحات والـ callbacks.
/// =====================================================================
class LiveTripNotificationEvent {
  final String notificationId;
  final String userId;
  final String type;
  final String title;
  final String body;
  final String referenceId;
  final Map<String, dynamic> data;
  final bool isRead;
  final bool requiresAction;
  final Timestamp? createdAt;
  final DocumentReference<Map<String, dynamic>> reference;

  LiveTripNotificationEvent({
    required this.notificationId,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    required this.referenceId,
    required this.data,
    required this.isRead,
    required this.requiresAction,
    required this.createdAt,
    required this.reference,
  });

  factory LiveTripNotificationEvent.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final raw = doc.data();

    return LiveTripNotificationEvent(
      notificationId: (raw['notificationId'] as String?) ?? doc.id,
      userId: (raw['userId'] as String?) ?? '',
      type: (raw['type'] as String?) ?? '',
      title: (raw['title'] as String?) ?? '',
      body: (raw['body'] as String?) ?? '',
      referenceId: (raw['referenceId'] as String?) ?? '',
      data: Map<String, dynamic>.from(
        (raw['data'] as Map<String, dynamic>?) ?? const {},
      ),
      isRead: (raw['isRead'] as bool?) ?? false,
      requiresAction: (raw['requiresAction'] as bool?) ?? false,
      createdAt: raw['createdAt'] as Timestamp?,
      reference: doc.reference,
    );
  }

  /// tripId قد يكون داخل data أو أحيانًا referenceId
  String get tripId {
    final fromData = (data['tripId'] as String?) ?? '';
    if (fromData.isNotEmpty) return fromData;
    return referenceId;
  }

  /// bookingId مهم جدًا في صفحة الراكب
  String get bookingId => (data['bookingId'] as String?) ?? '';

  /// driverName مفيد لإشعار التقييم
  String get driverName => (data['driverName'] as String?) ?? 'السائق';

  /// ETA نصي جاهز للعرض
  String get etaText => (data['etaText'] as String?) ?? '';

  /// senderIsDriver مفيد لإشعار الشات إن احتجناه لاحقًا
  bool get senderIsDriver => (data['senderIsDriver'] as bool?) ?? true;

  /// بعض الأنواع تعتبر action types ولا يفضل تعليمها كمقروءة تلقائيًا
  bool get isActionType => type == 'dropoffCompleted' || type == 'chatMessage';
}

/// =====================================================================
/// Callbacks اختيارية من الصفحة
///
/// لماذا وضعناها؟
/// لأننا نريد السيرفس يكون احترافي ومرن:
/// - عنده default behavior جاهز
/// - لكن الصفحة قادرة تتدخل عند الحالات الحساسة
///
/// مثال:
/// TrackingPage قد تريد عند bookingCancelled أن:
/// - تظهر dialog
/// - ثم ترجع للصفحة السابقة
///
/// لذلك نسمح للصفحة أن تعالج الإشعار بنفسها.
/// إذا callback أعاد true => نعتبر الإشعار تم التعامل معه
/// ولا نشغّل الـ default UI.
/// =====================================================================
class LiveTripNotificationCallbacks {
  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onTripStarted;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onDriverOnTheWay;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onDriverArrived;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onBoardingConfirmed;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onDropoffCompleted;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onBookingCancelled;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onPickupSkippedNoShow;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onDriverTripReminder;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onDriverTripStartNow;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onDriverLateWarning;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onReplanningDone;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onChatMessage;

  final Future<bool> Function(
    BuildContext context,
    LiveTripNotificationEvent event,
  )? onUnhandled;

  const LiveTripNotificationCallbacks({
    this.onTripStarted,
    this.onDriverOnTheWay,
    this.onDriverArrived,
    this.onBoardingConfirmed,
    this.onDropoffCompleted,
    this.onBookingCancelled,
    this.onPickupSkippedNoShow,
    this.onDriverTripReminder,
    this.onDriverTripStartNow,
    this.onDriverLateWarning,
    this.onReplanningDone,
    this.onChatMessage,
    this.onUnhandled,
  });
}

/// =====================================================================
/// LiveTripNotificationListenerService
///
/// الاستخدام المتوقع:
/// - في initState للصفحة: start(...)
/// - في dispose للصفحة: dispose()
///
/// مهم:
/// هذا السيرفس ليس Singleton عمداً.
/// الأفضل أن تملك كل صفحة instance خاص بها،
/// حتى يكون عمره مرتبطًا بعمر الصفحة نفسها.
/// =====================================================================
class LiveTripNotificationListenerService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  /// لمنع إعادة معالجة نفس الإشعار أكثر من مرة داخل نفس الجلسة
  final Set<String> _handledInSession = <String>{};

  /// لمنع إزعاج المستخدم بكل الإشعارات القديمة فور فتح الصفحة
  bool _hasSeenFirstSnapshot = false;

  /// لمنع فتح أكثر من Dialog متداخل
  bool _dialogOpen = false;

  /// مهم لمنع استخدام context بعد dispose
  bool _isDisposed = false;

  /// ===================================================================
  /// start
  ///
  /// هذه هي نقطة الدخول الرئيسية.
  ///
  /// المعاملات:
  /// - context              : Context الصفحة الحالية
  /// - userId               : صاحب الإشعارات الحالي
  /// - contextType          : نوع الصفحة (راكب / سائق / عام)
  /// - currentTripId        : لتصفية إشعارات الرحلة الحالية فقط
  /// - currentBookingId     : لتصفية إشعارات الحجز الحالي فقط للراكب
  /// - replayExistingUnread : هل نعالج unread القديمة عند أول snapshot؟
  /// - autoMarkNonActionAsRead : تعليم non-action notifications كمقروءة
  /// - callbacks            : ردود فعل مخصصة من الصفحة
  ///
  /// مهم:
  /// افتراضيًا لا نعيد تشغيل unread القديمة عند أول فتح للصفحة،
  /// حتى لا تظهر SnackBars قديمة للمستخدم.
  /// ===================================================================
  Future<void> start({
    required BuildContext context,
    required String userId,
    required LiveTripListenerContextType contextType,
    String? currentTripId,
    String? currentBookingId,
    bool replayExistingUnread = false,
    bool autoMarkNonActionAsRead = true,
    LiveTripNotificationCallbacks callbacks =
        const LiveTripNotificationCallbacks(),
  }) async {
    await dispose();

    _isDisposed = false;
    _handledInSession.clear();
    _hasSeenFirstSnapshot = false;

    _subscription = _db
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .limit(25)
        .snapshots()
        .listen(
      (snapshot) async {
        if (_isDisposed) return;
        if (!context.mounted) return;

        if (!_hasSeenFirstSnapshot) {
          _hasSeenFirstSnapshot = true;

          if (!replayExistingUnread) {
            for (final doc in snapshot.docs) {
              _handledInSession.add(doc.id);
            }
            return;
          }
        }

        final docs = snapshot.docs.reversed.toList();

        for (final doc in docs) {
          if (_isDisposed) return;
          if (!context.mounted) return;

          if (_handledInSession.contains(doc.id)) continue;

          final event = LiveTripNotificationEvent.fromDoc(doc);

          if (event.isRead) {
            _handledInSession.add(event.notificationId);
            continue;
          }

          if (!_isRelevantToCurrentContext(
            event: event,
            contextType: contextType,
            currentTripId: currentTripId,
            currentBookingId: currentBookingId,
          )) {
            continue;
          }

          _handledInSession.add(event.notificationId);

          final bool handled = await _dispatchEvent(
            context: context,
            event: event,
            contextType: contextType,
            callbacks: callbacks,
          );

          if (handled && autoMarkNonActionAsRead && !event.isActionType) {
            await _markAsReadSafe(event.reference);
          }
        }
      },
    );
  }

  bool _isRelevantToCurrentContext({
    required LiveTripNotificationEvent event,
    required LiveTripListenerContextType contextType,
    String? currentTripId,
    String? currentBookingId,
  }) {
    if (currentTripId != null &&
        currentTripId.isNotEmpty &&
        event.tripId.isNotEmpty &&
        event.tripId != currentTripId) {
      return false;
    }

    if (currentBookingId != null &&
        currentBookingId.isNotEmpty &&
        event.bookingId.isNotEmpty &&
        event.bookingId != currentBookingId) {
      return false;
    }

    switch (contextType) {
      case LiveTripListenerContextType.passengerTracking:
        return {
          'tripStarted',
          'driverOnTheWay',
          'driverArrived',
          'boardingConfirmed',
          'dropoffCompleted',
          'bookingCancelled',
          'pickupSkippedNoShow',
          'chatMessage',
        }.contains(event.type);

      case LiveTripListenerContextType.driverTripLive:
        return {
          'driverTripReminder',
          'driverTripStartNow',
          'driverLateWarning',
          'replanningDone',
          'chatMessage',
        }.contains(event.type);

      case LiveTripListenerContextType.general:
        return true;
    }
  }

  Future<bool> _dispatchEvent({
    required BuildContext context,
    required LiveTripNotificationEvent event,
    required LiveTripListenerContextType contextType,
    required LiveTripNotificationCallbacks callbacks,
  }) async {
    if (!context.mounted || _isDisposed) return false;

    switch (event.type) {
      case 'tripStarted':
        if (callbacks.onTripStarted != null) {
          final handled = await callbacks.onTripStarted!(context, event);
          if (handled) return true;
        }
        return _defaultTripStarted(context, event);

      case 'driverOnTheWay':
        if (callbacks.onDriverOnTheWay != null) {
          final handled = await callbacks.onDriverOnTheWay!(context, event);
          if (handled) return true;
        }
        return _defaultDriverOnTheWay(context, event);

      case 'driverArrived':
        if (callbacks.onDriverArrived != null) {
          final handled = await callbacks.onDriverArrived!(context, event);
          if (handled) return true;
        }
        return _defaultDriverArrived(context, event);

      case 'boardingConfirmed':
        if (callbacks.onBoardingConfirmed != null) {
          final handled = await callbacks.onBoardingConfirmed!(context, event);
          if (handled) return true;
        }
        return _defaultBoardingConfirmed(context, event);

      case 'dropoffCompleted':
        if (callbacks.onDropoffCompleted != null) {
          final handled = await callbacks.onDropoffCompleted!(context, event);
          if (handled) return true;
        }
        return false;

      case 'bookingCancelled':
        if (callbacks.onBookingCancelled != null) {
          final handled = await callbacks.onBookingCancelled!(context, event);
          if (handled) return true;
        }
        return _defaultBookingCancelled(context, event);

      case 'pickupSkippedNoShow':
        if (callbacks.onPickupSkippedNoShow != null) {
          final handled = await callbacks.onPickupSkippedNoShow!(context, event);
          if (handled) return true;
        }
        return _defaultPickupSkippedNoShow(context, event);

      case 'driverTripReminder':
        if (callbacks.onDriverTripReminder != null) {
          final handled = await callbacks.onDriverTripReminder!(context, event);
          if (handled) return true;
        }
        return _defaultSimpleSnack(context, event);

      case 'driverTripStartNow':
        if (callbacks.onDriverTripStartNow != null) {
          final handled = await callbacks.onDriverTripStartNow!(context, event);
          if (handled) return true;
        }
        return _defaultSimpleSnack(context, event);

      case 'driverLateWarning':
        if (callbacks.onDriverLateWarning != null) {
          final handled = await callbacks.onDriverLateWarning!(context, event);
          if (handled) return true;
        }
        return _defaultSimpleSnack(context, event);

      case 'replanningDone':
        if (callbacks.onReplanningDone != null) {
          final handled = await callbacks.onReplanningDone!(context, event);
          if (handled) return true;
        }
        return _defaultSimpleSnack(context, event);

      case 'chatMessage':
        if (callbacks.onChatMessage != null) {
          final handled = await callbacks.onChatMessage!(context, event);
          if (handled) return true;
        }
        return _defaultChatMessageSnack(context, event);

      default:
        if (callbacks.onUnhandled != null) {
          final handled = await callbacks.onUnhandled!(context, event);
          if (handled) return true;
        }
        return false;
    }
  }

  Future<bool> _defaultTripStarted(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    _showSnack(
      context,
      text: event.body.isNotEmpty ? event.body : 'بدأت الرحلة الآن',
      duration: const Duration(seconds: 4),
    );
    return true;
  }

  Future<bool> _defaultDriverOnTheWay(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    final text = event.etaText.isNotEmpty
        ? 'السائق في طريقه إليك — ${event.etaText}'
        : (event.body.isNotEmpty ? event.body : event.title);

    _showSnack(
      context,
      text: text,
      duration: const Duration(seconds: 4),
    );

    return true;
  }

  Future<bool> _defaultDriverArrived(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    if (_dialogOpen || !context.mounted) return false;

    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: Text(event.title.isNotEmpty ? event.title : 'السائق وصل'),
          content: Text(
            event.body.isNotEmpty
                ? event.body
                : 'السائق وصل إلى نقطة الالتقاط وينتظرك الآن.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('حسنًا'),
            ),
          ],
        ),
      );
      return true;
    } finally {
      _dialogOpen = false;
    }
  }

  Future<bool> _defaultBoardingConfirmed(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    _showSnack(
      context,
      text: event.body.isNotEmpty ? event.body : 'تم تسجيل صعودك بنجاح',
      duration: const Duration(seconds: 3),
    );
    return true;
  }

  Future<bool> _defaultBookingCancelled(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    if (_dialogOpen || !context.mounted) return false;

    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: Text(event.title.isNotEmpty ? event.title : 'تم إلغاء الحجز'),
          content: Text(
            event.body.isNotEmpty ? event.body : 'تم إلغاء الحجز الحالي.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('موافق'),
            ),
          ],
        ),
      );
      return true;
    } finally {
      _dialogOpen = false;
    }
  }

  Future<bool> _defaultPickupSkippedNoShow(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    if (_dialogOpen || !context.mounted) return false;

    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: Text(
            event.title.isNotEmpty ? event.title : 'تم تسجيل عدم الحضور',
          ),
          content: Text(
            event.body.isNotEmpty
                ? event.body
                : 'تم تجاوز نقطة الالتقاط لعدم الحضور.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('حسنًا'),
            ),
          ],
        ),
      );
      return true;
    } finally {
      _dialogOpen = false;
    }
  }

  Future<bool> _defaultSimpleSnack(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    _showSnack(
      context,
      text: event.body.isNotEmpty ? event.body : event.title,
      duration: const Duration(seconds: 4),
    );
    return true;
  }

  Future<bool> _defaultChatMessageSnack(
    BuildContext context,
    LiveTripNotificationEvent event,
  ) async {
    _showSnack(
      context,
      text: event.title.isNotEmpty ? event.title : 'وصلتك رسالة جديدة',
      duration: const Duration(seconds: 3),
    );
    return true;
  }

  void _showSnack(
    BuildContext context, {
    required String text,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!context.mounted || _isDisposed) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: duration,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _markAsReadSafe(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      await ref.update({
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await _subscription?.cancel();
    _subscription = null;
  }
}