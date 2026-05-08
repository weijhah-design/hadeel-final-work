/*
======================================================================
اسم الملف: live_trip_notifications_widget.dart

المسار المقترح:
lib/presentation_layer/shared/widgets/live_trip_notifications_widget.dart

الطبقة:
Presentation Layer / Shared / Widgets

الهدف من الملف:
توفير Widget مشترك يمكن وضعه داخل صفحة الرحلة الحية
للسائق أو الراكب، بحيث يتولى هو:

1) تشغيل الاستماع للإشعارات الحية
2) تصفية الإشعارات حسب سياق الصفحة
3) عرض الإشعار بالشكل المناسب
4) قراءة الهوية البصرية من NotificationCatalog
5) الحفاظ على نظافة الصفحات الرئيسية مثل:
   - TrackingPage
   - DriverTripLivePage

لماذا هذا الملف مهم؟
──────────────────────────────
لأننا لا نريد أن تحتوي صفحات الرحلة الحية نفسها على:
- ألوان الإشعارات
- منطق SnackBar / Dialog
- تحديد نوع العرض
- ترتيب الأولوية
- تفاصيل التعامل مع listener

بل نريد أن تكون الصفحات نظيفة جدًا،
وتستدعي فقط Widget جاهز مثلما فعلتِ سابقًا مع:
- NotificationBellButton

العلاقة مع الملفات الأخرى:
──────────────────────────────
1) NotificationCatalog:
   - هو المصدر المركزي للشكل
   - الأيقونة
   - اللون
   - نوع العرض داخل Live Trip
   - أولوية الإشعار

2) LiveTripNotificationListenerService:
   - هو المسؤول عن الاستماع من notifications
   - فلترة الإشعارات
   - منع التكرار
   - تعليم non-action notifications كمقروءة

3) NotificationActionResolver:
   - ليس من مسؤولية هذا الملف
   - لأن هذا الملف خاص بالرحلة الحية فقط
   - وليس أكشن الضغط داخل الجرس

ما الذي لا يفعله هذا الملف؟
──────────────────────────────
- لا يرسل إشعارات
- لا يجلب قائمة الجرس
- لا يفتح الشات من إشعار الجرس
- لا يفتح التقييم من إشعار الجرس
- لا يغير منطق الرحلة نفسه

بل فقط:
يعرض الإشعارات الحية داخل الصفحة المفتوحة.

[تحسين هذه النسخة]
──────────────────────────────
في النسخة السابقة كان لدينا queue + priority،
لكن إشعارات الـ SnackBar قد تُستبدل سريعًا إذا وصلت إشعارات
متقاربة، لأن كل إشعار جديد كان يخفي السابق مباشرة.

في هذه النسخة:
1) أصبح طابور الإشعارات ينتظر مدة SnackBar قبل الانتقال للتالي
2) أصبحت الأولوية مستخدمة فعليًا أثناء المعالجة
3) أصبح Dialog المهم لا يُزاحم بسهولة بإشعار أقل أهمية
4) بقيت نفس طريقة الاستخدام من الصفحات بدون تغيير
======================================================================
*/

import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/microservices/notification_service/live_trip_notification_listener_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/helpers/notification_catalog.dart';

/// =====================================================================
/// نوع المضيف الحالي
///
/// لماذا أضفناه رغم وجود LiveTripListenerContextType؟
///
/// لأننا داخل هذا الـ widget نحتاج تمييزًا أعلى مستوى من ناحية
/// "صفحة سائق" أو "صفحة راكب" حتى نسهّل الاستدعاء من الخارج.
///
/// أما الـ listener service نفسه فما زال يعتمد على:
/// LiveTripListenerContextType
/// =====================================================================
enum LiveTripNotificationsWidgetType {
  passengerTracking,
  driverTripLive,
}

/// =====================================================================
/// Callbacks اختيارية من الصفحة المضيفة
///
/// لماذا أضفنا هذه الطبقة؟
/// لأن بعض الصفحات قد تحتاج سلوكًا خاصًا بعد عرض الإشعار، مثل:
/// - عند bookingCancelled نريد الخروج من الصفحة
/// - عند pickupSkippedNoShow نريد الخروج من الصفحة
/// - عند driverArrived قد نريد تنفيذ شيء إضافي
///
/// الفكرة:
/// - هذا الـ widget لديه سلوك افتراضي موحد
/// - لكن يسمح للصفحة أن تضيف behavior خاص
///
/// مهم:
/// callback هنا يُنفذ "بعد" اكتمال العرض الافتراضي عادة،
/// أو بدل العرض الافتراضي إذا كان المطلوب ذلك في المستقبل.
/// =====================================================================
class LiveTripNotificationsWidgetCallbacks {
  final Future<void> Function(LiveTripNotificationEvent event)? onTripStarted;
  final Future<void> Function(LiveTripNotificationEvent event)? onDriverOnTheWay;
  final Future<void> Function(LiveTripNotificationEvent event)? onDriverArrived;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onBoardingConfirmed;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onBookingCancelled;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onPickupSkippedNoShow;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onDropoffCompleted;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onDriverTripReminder;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onDriverTripStartNow;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onDriverLateWarning;
  final Future<void> Function(LiveTripNotificationEvent event)?
      onReplanningDone;
  final Future<void> Function(LiveTripNotificationEvent event)? onChatMessage;

  const LiveTripNotificationsWidgetCallbacks({
    this.onTripStarted,
    this.onDriverOnTheWay,
    this.onDriverArrived,
    this.onBoardingConfirmed,
    this.onBookingCancelled,
    this.onPickupSkippedNoShow,
    this.onDropoffCompleted,
    this.onDriverTripReminder,
    this.onDriverTripStartNow,
    this.onDriverLateWarning,
    this.onReplanningDone,
    this.onChatMessage,
  });
}

/// =====================================================================
/// LiveTripNotificationsWidget
///
/// هذا هو الـ widget الرئيسي الذي يوضع داخل الصفحة.
///
/// الاستخدام المتوقع عند الراكب:
///
/// LiveTripNotificationsWidget(
///   type: LiveTripNotificationsWidgetType.passengerTracking,
///   userId: widget.userId,
///   tripId: widget.tripId,
///   bookingId: widget.bookingId,
///   child: ...,
/// )
///
/// الاستخدام المتوقع عند السائق:
///
/// LiveTripNotificationsWidget(
///   type: LiveTripNotificationsWidgetType.driverTripLive,
///   userId: driverId,
///   tripId: tripId,
///   child: ...,
/// )
///
/// ماذا يفعل؟
//// - يلف child
/// - يشغّل listener في الخلفية
/// - يعرض الإشعارات الحية حسب النوع
/// - يحافظ على عمر listener مرتبطًا بعمر الصفحة نفسها
/// =====================================================================
class LiveTripNotificationsWidget extends StatefulWidget {
  final LiveTripNotificationsWidgetType type;

  /// userId الحالي:
  /// - passengerId عند الراكب
  /// - driverId عند السائق
  final String userId;

  /// tripId الخاص بالرحلة الحالية
  final String tripId;

  /// bookingId مطلوب غالبًا عند الراكب فقط
  final String? bookingId;

  /// هل نعيد معالجة unread القديمة عند أول فتح؟
  final bool replayExistingUnread;

  /// هل نعلّم non-action notifications كمقروءة تلقائيًا؟
  final bool autoMarkNonActionAsRead;

  /// الـ child الذي تلتف حوله هذه الطبقة
  final Widget child;

  /// callbacks اختيارية من الصفحة
  final LiveTripNotificationsWidgetCallbacks callbacks;

  const LiveTripNotificationsWidget({
    super.key,
    required this.type,
    required this.userId,
    required this.tripId,
    required this.child,
    this.bookingId,
    this.replayExistingUnread = false,
    this.autoMarkNonActionAsRead = true,
    this.callbacks = const LiveTripNotificationsWidgetCallbacks(),
  });

  @override
  State<LiveTripNotificationsWidget> createState() =>
      _LiveTripNotificationsWidgetState();
}

class _LiveTripNotificationsWidgetState
    extends State<LiveTripNotificationsWidget> {
  /// السيرفس المسؤول عن الاستماع من Firestore
  late final LiveTripNotificationListenerService _listener;

  /// نستخدم هذا المتغير لمنع فتح أكثر من Dialog مهم في نفس اللحظة
  bool _dialogOpen = false;

  /// يخبرنا أن هناك SnackBar معروض حاليًا
  bool _snackVisible = false;

  /// آخر أولوية تم التعامل معها مؤخرًا
  ///
  /// لماذا؟
  /// لأننا نريد أن نمنع إشعارًا منخفض الأولوية
  /// من مزاحمة إشعار أعلى أهمية في نفس اللحظة تقريبًا.
  int _lastHandledPriority = -1;

  /// طابور داخلي بسيط للإشعارات القادمة
  ///
  /// لماذا؟
  /// لأن أكثر من إشعار قد يصل متقاربًا:
  /// - chatMessage
  /// - driverOnTheWay
  /// - driverArrived
  ///
  /// ونريد أن نعالجها بترتيب معقول بدل التشابك.
  final Queue<LiveTripNotificationEvent> _pendingQueue =
      Queue<LiveTripNotificationEvent>();

  /// هل هناك معالجة حالية جارية؟
  bool _isProcessingQueue = false;

  @override
  void initState() {
    super.initState();
    _listener = LiveTripNotificationListenerService();

    /// نؤخر بدء الاستماع إلى ما بعد أول frame
    /// حتى نتأكد أن context جاهز للـ SnackBar/Dialog.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startListening();
    });
  }

  @override
  void dispose() {
    // لأن dispose في listener غير متزامن، نطلقه بشكل آمن هنا
    unawaited(_listener.dispose());
    super.dispose();
  }

  /*
  ======================================================================
  _startListening
  ======================================================================

  الهدف:
  تشغيل listener وربطه بهذا الـ widget.

  كيف نحدد السياق؟
  - passengerTracking عند الراكب
  - driverTripLive عند السائق

  ثم نمرر callbacks موحدة،
  وكل callback منها لا يعرض UI بنفسه،
  بل يدخل الإشعار إلى طابور المعالجة.
  */
  void _startListening() {
    final contextType =
        widget.type == LiveTripNotificationsWidgetType.passengerTracking
            ? LiveTripListenerContextType.passengerTracking
            : LiveTripListenerContextType.driverTripLive;

    unawaited(
      _listener.start(
        context: context,
        userId: widget.userId,
        contextType: contextType,
        currentTripId: widget.tripId,
        currentBookingId: widget.bookingId,
        replayExistingUnread: widget.replayExistingUnread,
        autoMarkNonActionAsRead: widget.autoMarkNonActionAsRead,
        callbacks: LiveTripNotificationCallbacks(
          onTripStarted: (ctx, event) => _enqueueAndHandle(event),
          onDriverOnTheWay: (ctx, event) => _enqueueAndHandle(event),
          onDriverArrived: (ctx, event) => _enqueueAndHandle(event),
          onBoardingConfirmed: (ctx, event) => _enqueueAndHandle(event),
          onDropoffCompleted: (ctx, event) => _enqueueAndHandle(event),
          onBookingCancelled: (ctx, event) => _enqueueAndHandle(event),
          onPickupSkippedNoShow: (ctx, event) => _enqueueAndHandle(event),
          onDriverTripReminder: (ctx, event) => _enqueueAndHandle(event),
          onDriverTripStartNow: (ctx, event) => _enqueueAndHandle(event),
          onDriverLateWarning: (ctx, event) => _enqueueAndHandle(event),
          onReplanningDone: (ctx, event) => _enqueueAndHandle(event),
          onChatMessage: (ctx, event) => _enqueueAndHandle(event),
        ),
      ),
    );
  }

  /*
  ======================================================================
  _enqueueAndHandle
  ======================================================================

  الهدف:
  استقبال الإشعار من listener وإدخاله في طابور المعالجة.

  لماذا لا نعرضه مباشرة؟
  لأن وصول إشعارين أو أكثر بسرعة قد يسبب:
  - تداخل SnackBars
  - Dialog فوق Dialog
  - أو قطع إشعار مهم بإشعار أقل أهمية

  لذا:
  - نضعه في queue
  - ثم نبدأ المعالجة المنظمة
  */
  Future<bool> _enqueueAndHandle(LiveTripNotificationEvent event) async {
    _pendingQueue.add(event);
    await _processQueue();
    return true;
  }

  /*
  ======================================================================
  _processQueue
  ======================================================================

  الهدف:
  معالجة الإشعارات الموجودة في الطابور واحدًا واحدًا.

  كيف نستفيد من livePriority؟
  - نختار الإشعار الأعلى أولوية أولًا
  - نحاول منع الإشعار الضعيف من مزاحمة إشعار قوي

  [تحسين]
  في النسخة السابقة كان الـ SnackBar قد يُخفى فورًا إذا جاء إشعار
  آخر سريعًا. الآن ننتظر مدة عرضه فعليًا قبل الانتقال للتالي.
  */
  Future<void> _processQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;

    try {
      while (_pendingQueue.isNotEmpty && mounted) {
        final nextEvent = _takeHighestPriorityEvent();

        if (nextEvent == null) break;

        final item = NotificationCatalog.resolve(nextEvent.type);
        final currentPriority = item.livePriority;

        // إذا كان هناك Dialog مفتوح لإشعار أهم،
        // نعيد الإشعار الأقل للطابور وننتظر قليلًا.
        if (_dialogOpen && currentPriority < _lastHandledPriority) {
          _pendingQueue.add(nextEvent);
          await Future<void>.delayed(const Duration(milliseconds: 200));
          continue;
        }

        // إذا كان هناك SnackBar ظاهر لإشعار أعلى أهمية،
        // نؤخر الإشعار الأضعف بدل أن نستبدله فورًا.
        if (_snackVisible && currentPriority < _lastHandledPriority) {
          _pendingQueue.add(nextEvent);
          await Future<void>.delayed(const Duration(milliseconds: 150));
          continue;
        }

        _lastHandledPriority = currentPriority;
        await _showEvent(nextEvent, item);
        _lastHandledPriority = -1;
      }
    } finally {
      _isProcessingQueue = false;
    }
  }

  /*
  ======================================================================
  _takeHighestPriorityEvent
  ======================================================================

  الهدف:
  استخراج أعلى إشعار أولوية من الطابور الحالي.

  لماذا؟
  لأن الإشعار الأهم يجب أن يظهر أولًا.

  مثال:
  - driverArrived (أولوية 10)
  - chatMessage   (أولوية 3)

  المنطقي:
  نعرض الوصول أولًا.
  */
  LiveTripNotificationEvent? _takeHighestPriorityEvent() {
    if (_pendingQueue.isEmpty) return null;

    LiveTripNotificationEvent? bestEvent;
    int bestPriority = -999999;

    for (final event in _pendingQueue) {
      final item = NotificationCatalog.resolve(event.type);
      final priority = item.livePriority;

      if (bestEvent == null || priority > bestPriority) {
        bestEvent = event;
        bestPriority = priority;
      }
    }

    if (bestEvent != null) {
      _pendingQueue.remove(bestEvent);
    }

    return bestEvent;
  }

  /*
  ======================================================================
  _showEvent
  ======================================================================

  الهدف:
  عرض الإشعار حسب تعريفه داخل NotificationCatalog.

  هنا نقرأ:
  - livePresentation
  - liveUseUnifiedStyle
  - الألوان
  - الأيقونة

  ملاحظة:
  حتى لو كان liveUseUnifiedStyle = false،
  نستخدم هنا fallback آمن لنفس الستايل الموحد حالياً
  حتى لا ينكسر النظام.
  */
  Future<void> _showEvent(
    LiveTripNotificationEvent event,
    NotificationCatalogItem item,
  ) async {
    if (!mounted) return;

    switch (item.livePresentation) {
      case NotificationLivePresentation.snack:
        await _showUnifiedSnack(event, item);
        await _runCallbackIfNeeded(event);
        break;

      case NotificationLivePresentation.dialog:
        await _showUnifiedDialog(event, item);
        await _runCallbackIfNeeded(event);
        break;

      case NotificationLivePresentation.none:
        await _runCallbackIfNeeded(event);
        break;
    }
  }

  /*
  ======================================================================
  _showUnifiedSnack
  ======================================================================

  الهدف:
  عرض SnackBar موحد لإشعارات الرحلة الحية.

  ملاحظات تصميمية:
  - الخلفية غامقة
  - النص أبيض
  - الأيقونة مميزة حسب النوع
  - الشكل Floating
  - متناسق مع النظام

  [تحسين]
  هذه الدالة أصبحت تنتظر مدة الـ SnackBar فعليًا،
  حتى لا ينتقل الطابور مباشرة إلى الإشعار التالي.
  */
  Future<void> _showUnifiedSnack(
    LiveTripNotificationEvent event,
    NotificationCatalogItem item,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final duration = _resolveSnackDuration(item);

    _snackVisible = true;
    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        duration: duration,
        content: _LiveTripSnackContent(
          icon: item.icon,
          iconColor: item.liveIconColor,
          backgroundColor: item.liveBackgroundColor,
          textColor: item.liveTextColor,
          title: _resolveTitle(event),
          body: _resolveBody(event),
        ),
      ),
    );

    await Future<void>.delayed(duration + const Duration(milliseconds: 150));
    _snackVisible = false;
  }

  /*
  ======================================================================
  _showUnifiedDialog
  ======================================================================

  الهدف:
  عرض Dialog موحد للحالات المهمة.

  لماذا موحد؟
  لأننا نريد:
  - هوية بصرية ثابتة
  - وعدم تكرار AlertDialog في كل صفحة
  */
  Future<void> _showUnifiedDialog(
    LiveTripNotificationEvent event,
    NotificationCatalogItem item,
  ) async {
    if (!mounted) return;
    if (_dialogOpen) return;

    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
              contentPadding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              title: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: item.bgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      item.icon,
                      color: item.iconColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _resolveTitle(event),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              content: Text(
                _resolveBody(event),
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: Color(0xFF475569),
                ),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'حسنًا',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    } finally {
      _dialogOpen = false;
    }
  }

  /*
  ======================================================================
  _runCallbackIfNeeded
  ======================================================================

  الهدف:
  تشغيل callback اختياري من الصفحة إذا كان موجودًا.

  لماذا؟
  لأن بعض الصفحات قد تريد سلوكًا إضافيًا بعد العرض،
  مثل:
  - الخروج من الصفحة بعد bookingCancelled
  - الخروج بعد pickupSkippedNoShow
  */
  Future<void> _runCallbackIfNeeded(LiveTripNotificationEvent event) async {
    final c = widget.callbacks;

    switch (event.type) {
      case 'tripStarted':
        if (c.onTripStarted != null) await c.onTripStarted!(event);
        break;

      case 'driverOnTheWay':
        if (c.onDriverOnTheWay != null) await c.onDriverOnTheWay!(event);
        break;

      case 'driverArrived':
        if (c.onDriverArrived != null) await c.onDriverArrived!(event);
        break;

      case 'boardingConfirmed':
        if (c.onBoardingConfirmed != null) {
          await c.onBoardingConfirmed!(event);
        }
        break;

      case 'bookingCancelled':
        if (c.onBookingCancelled != null) {
          await c.onBookingCancelled!(event);
        }
        break;

      case 'pickupSkippedNoShow':
        if (c.onPickupSkippedNoShow != null) {
          await c.onPickupSkippedNoShow!(event);
        }
        break;

      case 'dropoffCompleted':
        if (c.onDropoffCompleted != null) {
          await c.onDropoffCompleted!(event);
        }
        break;

      case 'driverTripReminder':
        if (c.onDriverTripReminder != null) {
          await c.onDriverTripReminder!(event);
        }
        break;

      case 'driverTripStartNow':
        if (c.onDriverTripStartNow != null) {
          await c.onDriverTripStartNow!(event);
        }
        break;

      case 'driverLateWarning':
        if (c.onDriverLateWarning != null) {
          await c.onDriverLateWarning!(event);
        }
        break;

      case 'replanningDone':
        if (c.onReplanningDone != null) await c.onReplanningDone!(event);
        break;

      case 'chatMessage':
        if (c.onChatMessage != null) await c.onChatMessage!(event);
        break;
    }
  }

  /*
  ======================================================================
  _resolveTitle
  ======================================================================

  الهدف:
  تجهيز عنوان مناسب للعرض الحي.

  القاعدة:
  - إذا title موجود نستخدمه
  - وإلا نستخدم fallback مناسب حسب النوع
  */
  String _resolveTitle(LiveTripNotificationEvent event) {
    if (event.title.trim().isNotEmpty) return event.title.trim();

    switch (event.type) {
      case 'tripStarted':
        return 'بدأت الرحلة';
      case 'driverOnTheWay':
        return 'السائق في الطريق';
      case 'driverArrived':
        return 'السائق وصل';
      case 'boardingConfirmed':
        return 'تم الصعود';
      case 'bookingCancelled':
        return 'تم إلغاء الحجز';
      case 'pickupSkippedNoShow':
        return 'تم تسجيل عدم الحضور';
      case 'dropoffCompleted':
        return 'اكتملت الرحلة';
      case 'driverTripReminder':
        return 'تذكير بالرحلة';
      case 'driverTripStartNow':
        return 'حان وقت الرحلة';
      case 'driverLateWarning':
        return 'تنبيه تأخر';
      case 'replanningDone':
        return 'تم تحديث المسار';
      case 'chatMessage':
        return 'رسالة جديدة';
      default:
        return 'إشعار جديد';
    }
  }

  /*
  ======================================================================
  _resolveBody
  ======================================================================

  الهدف:
  تجهيز نص مناسب للعرض الحي.

  القاعدة:
  - إذا body موجود نستخدمه
  - وإلا نستخدم fallback حسب النوع
  */
  String _resolveBody(LiveTripNotificationEvent event) {
    if (event.body.trim().isNotEmpty) return event.body.trim();

    switch (event.type) {
      case 'tripStarted':
        return 'بدأت الرحلة الآن ويمكنك متابعة التتبع مباشرة.';
      case 'driverOnTheWay':
        return event.etaText.isNotEmpty
            ? 'السائق في طريقه إليك — ${event.etaText}'
            : 'السائق متجه إليك الآن.';
      case 'driverArrived':
        return 'السائق وصل إلى نقطة الالتقاط وينتظرك الآن.';
      case 'boardingConfirmed':
        return 'تم تأكيد صعودك بنجاح.';
      case 'bookingCancelled':
        return 'تم إلغاء الحجز الحالي.';
      case 'pickupSkippedNoShow':
        return 'تم تجاوز نقطة الالتقاط لعدم الحضور.';
      case 'dropoffCompleted':
        return 'انتهت الرحلة ويمكنك الآن التقييم.';
      case 'driverTripReminder':
        return 'لديك رحلة قادمة قريبًا.';
      case 'driverTripStartNow':
        return 'حان وقت بدء الرحلة الآن.';
      case 'driverLateWarning':
        return 'يوجد تنبيه متعلق بتأخر الرحلة.';
      case 'replanningDone':
        return 'تم تعديل المسار بناءً على آخر تحديث تشغيلي.';
      case 'chatMessage':
        return 'وصلتك رسالة جديدة.';
      default:
        return 'لديك إشعار جديد.';
    }
  }

  /*
  ======================================================================
  _resolveSnackDuration
  ======================================================================

  الهدف:
  تحديد مدة الـ SnackBar حسب أهمية النوع.

  القاعدة العامة:
  - إذا الأولوية مرتفعة، نعطي وقتًا أطول قليلًا
  - لكن بدون مبالغة حتى لا يزعج المستخدم
  */
  Duration _resolveSnackDuration(NotificationCatalogItem item) {
    if (item.livePriority >= 8) {
      return const Duration(seconds: 5);
    }

    if (item.livePriority >= 5) {
      return const Duration(seconds: 4);
    }

    return const Duration(seconds: 3);
  }

  @override
  Widget build(BuildContext context) {
    /// هذا الـ widget نفسه لا يرسم UI مباشر،
    /// بل فقط يلف child ويشغل منطق الإشعارات الحية في الخلفية.
    return widget.child;
  }
}

/*
========================================================================
_LiveTripSnackContent
========================================================================

Widget داخلي صغير مسؤول عن شكل SnackBar نفسه.

لماذا فصلناه؟
- حتى يبقى الكود الرئيسي أوضح
- وحتى يكون شكل الـ snack موحدًا
- ويسهل تعديله لاحقًا بدون تغيير بقية الملف
*/
class _LiveTripSnackContent extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final Color textColor;
  final String title;
  final String body;

  const _LiveTripSnackContent({
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.textColor,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor.withOpacity(0.92),
                      fontSize: 12.8,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}