/*
======================================================================
اسم الملف: user_live_trip_controller.dart

المسار:
lib/presentation_layer/ui/user/controllers/user_live_trip_controller.dart

الطبقة:
Presentation Layer / User / Controllers

الهدف من الملف:
Thin Orchestrator — يُنسّق بين الخدمات والـ repository
لإدارة صفحة الرحلة الحية للراكب.

ما يفعله هذا الكنترولر تحديداً؟
──────────────────────────────
1. تنسيق تدفق الشاشة (initialize → listen → sync → dispose)
2. إدارة Firestore streams الثلاثة: رحلة + حجز + محطات
3. استدعاء الخدمات الفرعية وتمرير البيانات لها
4. تجميع الـ view state النهائي من كل الخدمات
5. تنفيذ إلغاء الحجز عند طلب المستخدم

ما لا يفعله هذا الكنترولر؟
──────────────────────────────
- لا يحسب ETA أو ينقصه ثانية بثانية        ← UserEtaTickerService
- لا يدير stream السائق ولا يجلب هاتفه      ← UserDriverStreamService
- لا يدير StreamController للدردشة          ← UserChatAvailabilityService
- لا يحسب stepIndex أو رسائل الواجهة        ← UserTripViewHelper
- لا يحتوي على Firestore queries مباشرة     ← UserLiveTripRepository

الخدمات الفرعية:
──────────────────────────────
- UserEtaTickerService         → ETA countdown + sync
- UserDriverStreamService      → stream السائق + phone
- UserChatAvailabilityService  → stream حالة الدردشة

الـ Helper الخاص بالعرض:
──────────────────────────────
- UserTripViewHelper           → static functions للـ view state

[تعديل متعلق بنظام الإشعارات]
──────────────────────────────
في هذه النسخة تمت إزالة الاعتماد على TripReminderService من هذا
الكنترولر، لأن الإشعارات الرسمية لم تعد تُدار من Flutter هنا،
بل أصبحت من:
- Cloud Functions للإشعارات الرسمية
- LiveTripNotificationsWidget للإشعارات الحية داخل الصفحة

مهم:
هذا التعديل لا يغيّر ETA نفسه،
ولا يغيّر منطق الواجهة،
ولا يغيّر streams أو حالة الرحلة،
بل فقط يزيل ربطًا قديمًا لم يعد مطلوبًا.
======================================================================
*/

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_weijhah_app/data/models/user_live_trip_models.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/repository/user_live_trip_repository.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/helpers/user_trip_view_helper.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/services/user_chat_availability_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/services/user_driver_stream_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/services/user_eta_ticker_service.dart';

class UserLiveTripController extends ChangeNotifier {
  // ======================================================================
  // القسم الأول: الخدمات والـ Repository
  // ======================================================================

  /// البوابة الوحيدة للتواصل مع Firestore
  final UserLiveTripRepository _repository;

  /// خدمة ETA countdown — تُنقص الوقت ثانية بثانية محلياً
  late final UserEtaTickerService _etaTicker;

  /// خدمة stream السائق — تدير الاستماع لبيانات السائق وجلب هاتفه
  late final UserDriverStreamService _driverService;

  /// خدمة حالة الدردشة — تبث Stream<bool> لصفحات الدردشة
  late final UserChatAvailabilityService _chatService;

  // ======================================================================
  // القسم الثاني: البيانات الحية (Live Data)
  // ======================================================================

  /// بيانات الرحلة الكاملة (tripId, driverId, status, livePassengerEtas...)
  UserTripModel? trip;

  /// بيانات حجز هذا الراكب (status, rideStatus, canTrackLive, stopIds...)
  UserBookingModel? booking;

  /// قائمة جميع محطات الرحلة (للبحث عن محطة الالتقاط والإنزال)
  List<TripStopModel> tripStops = [];

  // ======================================================================
  // القسم الثالث: حالات الواجهة
  // ======================================================================

  /// هل الصفحة تحمّل البيانات الآن؟
  bool isLoading = true;

  /// هل جارٍ تنفيذ طلب الإلغاء الآن؟ (لمنع الضغط المزدوج)
  bool isCancelling = false;

  /// رسالة خطأ لو حدث شيء غلط — null = لا يوجد خطأ
  String? errorMessage;

  // ======================================================================
  // القسم الرابع: اشتراكات Firestore
  // ======================================================================

  StreamSubscription<UserTripModel?>? _tripSub;
  StreamSubscription<UserBookingModel?>? _bookingSub;
  StreamSubscription<List<TripStopModel>>? _stopsSub;

  // ======================================================================
  // القسم الخامس: المعرفات
  // ======================================================================

  String? _tripId;
  String? _bookingId;
  String? _userId;

  // ======================================================================
  // Constructor
  // ======================================================================
  UserLiveTripController({UserLiveTripRepository? repository})
      : _repository = repository ?? UserLiveTripRepository() {
    _etaTicker = UserEtaTickerService();
    _driverService = UserDriverStreamService(
      repository: _repository,
      onDriverUpdated: notifyListeners,
    );
    _chatService = UserChatAvailabilityService();

    _etaTicker.addListener(notifyListeners);
  }

  // ======================================================================
  // الدالة: initialize
  // ======================================================================
  Future<void> initialize({
    required String tripId,
    required String bookingId,
    required String userId,
  }) async {
    _tripId = tripId;
    _bookingId = bookingId;
    _userId = userId;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    await _cancelSubscriptions();

    _etaTicker.reset();
    await _driverService.stopListening();

    // [FIX 1] بدء stream المحطات فوراً دون انتظار _bookingSub
    //
    // المشكلة السابقة:
    // كانت _listenToStops() تُستدعى فقط من داخل _bookingSub listener،
    // مما يعني أن tripStops = [] في كل مرة تُستدعى فيها _rebuild()
    // قبل وصول أول تحديث من booking stream.
    //
    // النتيجة:
    // pickupStop = null → stopGeo = null → لا marker محطة → لا polyline
    //
    // الإصلاح:
    // تشغيل stream المحطات مباشرة هنا حتى تكون جاهزة
    // بحلول وقت أول _rebuild().
    //
    // لماذا آمن؟
    // - لا يتغير أي منطق بيانات
    // - _listenToStops() تلغي الاشتراك القديم وتبدأ جديداً (cancel + re-listen)
    // - ستُستدعى مرة أخرى من _bookingSub كالمعتاد دون أي تعارض
    _listenToStops();

    _tripSub = _repository.watchTrip(tripId).listen(
      (value) {
        trip = value;

        // ══════════════════════════════════════════════════════
        // [VALIDATION LOG] — تحقق من السبب الجذري
        // يُظهر حالة trip.userLiveView و currentTargetPassengerId
        // في كل مرة يصل فيها تحديث على Stream الرحلة.
        // ══════════════════════════════════════════════════════
        debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        debugPrint('🔵 [VALIDATE-TRIP-STREAM] تحديث جديد على رحلة $tripId');
        debugPrint('   ├ trip.status           : ${value?.status}');
        debugPrint('   ├ routePhase            : ${value?.routePhase}');
        debugPrint('   ├ currentTargetPassenger: ${value?.currentTargetPassengerId}');
        debugPrint('   ├ currentTargetStopId   : ${value?.currentTargetStopId}');
        debugPrint('   ├ userLiveView == null  : ${value?.userLiveView == null}');
        debugPrint('   ├ userLiveView.targetId : ${value?.userLiveView?.targetPassengerId}');
        debugPrint('   ├ userLiveView.etaSec   : ${value?.userLiveView?.etaSeconds}');
        debugPrint('   ├ polylinePoints.length : ${value?.userLiveView?.polylinePoints.length ?? 0}');
        debugPrint('   ├ tripStops.length NOW  : ${tripStops.length}   ← [RACE? اذا 0 هنا المشكلة مؤكدة]');
        debugPrint('   ├ booking.rideStatus    : ${booking?.rideStatus}');
        debugPrint('   ├ booking.pickupStopId  : ${booking?.pickupStopId}');
        debugPrint('   └ userId                : $_userId');
        debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        // ══════════════════════════════════════════════════════

        if (value?.driverId.isNotEmpty == true) {
          _driverService.startListening(value!.driverId);
        }

        _etaTicker.syncFromTrip(
          trip: trip,
          userId: _userId,
          isCurrentTarget: isCurrentUserTarget,
          rideStatus: booking?.rideStatus,
          routePhase: trip?.routePhase,
        );

        _etaTicker.updateDriverLocationTime(
          value?.lastLocationUpdatedAt,
        );

        // ملاحظة:
        // في النسخة القديمة كان هذا الموضع يستدعي TripReminderService
        // لجدولة تذكيرات ETA من Flutter.
        //
        // الآن أزلنا هذا الربط لأن:
        // - الإشعارات الرسمية أصبحت من Cloud Functions
        // - والـ ETA نفسه ما زال يعمل طبيعيًا من خلال UserEtaTickerService
        //
        // بالتالي حذف هذا الاستدعاء لا يغيّر منطق العد التنازلي،
        // ولا يغيّر عرض ETA، بل فقط يزيل مسار إشعارات قديم.

        _updateLoadingState();
        _pushChatState();
        notifyListeners();
      },
      onError: _onStreamError,
    );

    _bookingSub = _repository.watchBooking(bookingId).listen(
      (value) {
        booking = value;

        // ══════════════════════════════════════════════════════
        // [VALIDATION LOG] — تحقق من تأخر تشغيل _listenToStops()
        // هل _listenToStops() تُستدعى للمرة الأولى هنا؟
        // إذا كان tripStops.length == 0 عند هذه النقطة → Race Condition مؤكدة
        // ══════════════════════════════════════════════════════
        debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        debugPrint('🟡 [VALIDATE-BOOKING-STREAM] تحديث جديد على حجز $bookingId');
        debugPrint('   ├ booking.rideStatus    : ${value?.rideStatus}');
        debugPrint('   ├ booking.status        : ${value?.status}');
        debugPrint('   ├ booking.pickupStopId  : ${value?.pickupStopId}');
        debugPrint('   ├ booking.dropoffStopId : ${value?.dropoffStopId}');
        debugPrint('   ├ booking.isCurrentTarget: ${value?.isCurrentTarget}');
        debugPrint('   ├ booking.canTrackLive  : ${value?.canTrackLive}');
        debugPrint('   ├ tripStops.length NOW  : ${tripStops.length}   ← [RACE? اذا 0 هنا _listenToStops لم تُشغَّل بعد]');
        debugPrint('   ├ trip?.userLiveView != null: ${trip?.userLiveView != null}');
        debugPrint('   └ _stopsSub active      : ${_stopsSub != null}');
        debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        // ══════════════════════════════════════════════════════

        // ─────────────────────────────────────────────────────────────
        // إعادة مزامنة ETA بعد تغير booking
        //
        // لماذا ما زلنا نحتاج هذا رغم تخفيف الاعتماد على booking؟
        // لأن ETA النهائي المعروض للراكب ما زال يتأثر بحالة الراكب:
        // - waiting
        // - driverOnTheWay
        // - boarded
        // - dropoffInProgress
        //
        // لكننا خففنا الهشاشة في قرار "إظهار الخريطة"
        // نفسه داخل UserTripViewHelper بحيث لا يعتمد بشكل صارم
        // على isCurrentTarget / canTrackLive / driverOnTheWay معًا.
        // ─────────────────────────────────────────────────────────────
        _etaTicker.syncFromTrip(
          trip: trip,
          userId: _userId,
          isCurrentTarget: isCurrentUserTarget,
          rideStatus: booking?.rideStatus,
          routePhase: trip?.routePhase,
        );

        _listenToStops();
        _updateLoadingState();
        _pushChatState();
        notifyListeners();
      },
      onError: _onStreamError,
    );

    _etaTicker.start();
  }

  // ======================================================================
  // الدالة: _listenToStops
  // ======================================================================
  void _listenToStops() {
    if (_tripId == null) return;
    _stopsSub?.cancel();

    // ══════════════════════════════════════════════════════
    // [VALIDATION LOG] — تحقق من وقت بدء تشغيل _listenToStops()
    // هذا اللوج يُظهر متى بدأ الـ stream فعلياً
    // ══════════════════════════════════════════════════════
    debugPrint('🟠 [VALIDATE-STOPS-STREAM] بدء _listenToStops() للرحلة: $_tripId');
    debugPrint('   └ tripStops.length قبل الـ stream: ${tripStops.length}');
    // ══════════════════════════════════════════════════════

    _stopsSub = _repository.watchTripStops(_tripId!).listen(
      (value) {
        tripStops = value;

        // ══════════════════════════════════════════════════════
        // [VALIDATION LOG] — تحقق من وصول محطات الرحلة
        // ══════════════════════════════════════════════════════
        debugPrint('🟢 [VALIDATE-STOPS-ARRIVED] وصلت محطات الرحلة');
        debugPrint('   ├ tripStops.length: ${value.length}');
        for (final s in value) {
          debugPrint('   ├ stopId=${s.stopId} | type=${s.stopType} | passengerId=${s.passengerId} | seq=${s.sequence}');
        }
        debugPrint('   └ booking.pickupStopId: ${booking?.pickupStopId}');

        // تحقق مباشر من resolvePickupStop
        TripStopModel? pickup;
        try {
          pickup = value.firstWhere((s) => s.stopId == (booking?.pickupStopId ?? ''));
        } catch (_) {
          pickup = null;
        }
        debugPrint('   🔍 resolvePickupStop result: ${pickup == null ? "NULL ← المشكلة هنا! pickupStopId=${booking?.pickupStopId}" : "OK → lat=${pickup.location?.latitude}, lng=${pickup.location?.longitude}"}');
        // ══════════════════════════════════════════════════════

        notifyListeners();
      },
      onError: _onStreamError,
    );
  }

  // ======================================================================
  // الدالة: _onStreamError
  // ======================================================================
  void _onStreamError(Object error) {
    errorMessage = error.toString();
    isLoading = false;
    notifyListeners();
  }

  // ======================================================================
  // الدالة: _updateLoadingState
  // ======================================================================
  void _updateLoadingState() {
    isLoading = trip == null || booking == null;
  }

  // ======================================================================
  // الدالة: _pushChatState
  // ======================================================================
  void _pushChatState() {
    _chatService.push(isDriverHeadingToUser);
  }

  // ======================================================================
  // Getters — منطق الحالة
  // ======================================================================

  /// هل الرحلة نشطة؟
  bool get isTripActive => trip?.status == TripStatus.active;

  /// هل الحجز مؤكد؟
  bool get isBookingConfirmed => booking?.status == BookingStatus.confirmed;

  /// هل تم إلغاء الحجز؟
  bool get isBookingCancelled => booking?.status == BookingStatus.cancelled;

  /// هل أُنزل هذا الراكب تحديداً؟
  ///
  /// هذا خاص بالراكب نفسه، وليس بانتهاء الرحلة الكاملة لكل الركاب.
  /// عند تحوله إلى completed فهذا يعني أن السائق أنهى هذا الراكب،
  /// ومن هنا تبدأ تجربة التقييم من المسار الصحيح الموجود أصلًا.
  bool get isRideCompleted => booking?.rideStatus == RideStatus.completed;

  /// هل هذا الراكب هو الهدف الحالي للسائق؟
  ///
  /// هذا getter يعتمد فقط على trip كمصدر أساسي للحقيقة،
  /// وهو مفيد لبعض الخدمات مثل ETA ticker حتى لو لم تظهر الخريطة.
  bool get isCurrentUserTarget {
    if (trip == null || _userId == null) return false;
    return trip!.currentTargetPassengerId == _userId;
  }

  // ======================================================================
  // [DROPOFF FIX] مرحلة الإنزال — الراكب صعد وينتظر وجهته
  // ======================================================================

  /// هل الراكب في مرحلة الإنزال وقد صعد بالفعل؟
  ///
  /// سبب هذا الـ getter:
  /// خلال مرحلة الإنزال، كل راكب صعد له الحق في رؤية:
  /// - موقع السائق الحي
  /// - مسار من السائق نحو وجهته الخاصة (dropoff stop)
  /// - ETA الخاص به
  ///
  /// المشكلة السابقة:
  /// userLiveView.targetPassengerId يشير دائماً للراكب الأول في الإنزال فقط.
  /// الراكب الثاني والثالث كانوا يحصلون على polylinePoints = []
  /// لأن currentUserLiveView كانت ترجع null لهم (فلتر الهوية).
  ///
  /// الحل:
  /// tracking_map_controller يستخدم هذا الـ getter لتفعيل مسار fallback
  /// (خط مباشر: موقع السائق ← وجهة هذا الراكب تحديداً)
  /// دون الكشف عن وجهات الركاب الآخرين.
  ///
  /// مهم: لا علاقة لهذا الـ getter بمرحلة الالتقاط (pickup) إطلاقاً.
  bool get isInDropoffPhaseAndBoarded {
    final hasBoarded = booking?.rideStatus == RideStatus.boarded ||
        booking?.rideStatus == RideStatus.dropoffInProgress;
    return trip?.routePhase == 'dropoff' && hasBoarded;
  }

  /// هل هذا الراكب هو الهدف الحالي في userLiveView؟
  ///
  /// سبب هذا الـ getter:
  /// خلال الإنزال، userLiveView.targetPassengerId يشير للراكب المستهدف (A).
  /// الراكب A يحصل على userLivePolylinePoints مباشرة → لا يحتاج dropoffFullRoutePoints.
  /// الراكب B (isLiveViewTargetingUser = false) يحتاج المسار الكامل والاقتطاع.
  ///
  /// مهم: لا يؤثر على pickup — في pickup تُستخدم userLivePolylinePoints فقط.
  bool get isLiveViewTargetingUser =>
      trip?.userLiveView?.targetPassengerId == _userId;

  /// هل السائق متجه لهذا الراكب تحديداً الآن؟
  ///
  /// القرار النهائي هنا مفوض بالكامل إلى UserTripViewHelper
  /// حتى يكون منطق العرض في مكان واحد.
  bool get isDriverHeadingToUser => UserTripViewHelper.isDriverHeadingToUser(
        trip: trip,
        booking: booking,
        userId: _userId,
      );

  /// هل نُظهر الخريطة الحية؟
  ///
  /// الإظهار النهائي للخريطة:
  /// - يشترط أن الرحلة نشطة
  /// - والحجز مؤكد
  /// - وأن helper اعتبر أن السائق متجه لهذا الراكب الآن
  bool get showLiveMap => UserTripViewHelper.shouldShowLiveMap(
        isTripActive: isTripActive,
        isBookingConfirmed: isBookingConfirmed,
        isDriverHeadingToUser: isDriverHeadingToUser,
      );

  // ======================================================================
  // Getters — بيانات السائق
  // ======================================================================

  DriverInfoModel? get driver => _driverService.driver;

  String get driverPhone => _driverService.driverPhone;

  // ======================================================================
  // Getters — ETA
  // ======================================================================

  int get displayedEtaSeconds => _etaTicker.displayedEtaSeconds;

  int get displayedEtaMinutes => _etaTicker.displayedEtaMinutes;

  String get displayedEtaText => _etaTicker.displayedEtaText;

  // ======================================================================
  // Getters — الـ View State
  // ======================================================================

  int get currentStepIndex => UserTripViewHelper.currentStepIndex(
        booking: booking,
        routePhase: trip?.routePhase,
      );

  String get currentStepLabel => UserTripViewHelper.currentStepLabel(
        booking: booking,
        routePhase: trip?.routePhase,
      );

  // ======================================================================
  // Getters — محطات الراكب
  // ======================================================================

  /// محطة الالتقاط الخاصة بهذا الراكب
  TripStopModel? get pickupStop => UserTripViewHelper.resolvePickupStop(
        booking: booking,
        tripStops: tripStops,
      );

  /// محطة الإنزال الخاصة بهذا الراكب
  TripStopModel? get dropoffStop => UserTripViewHelper.resolveDropoffStop(
        booking: booking,
        tripStops: tripStops,
      );

  /// محطة الهدف الحالية التي يتجه إليها السائق الآن.
  ///
  /// هذه ليست محطة الراكب بالضرورة، بل المحطة النشطة الحالية في الرحلة.
  /// نستخدمها فقط لاشتقاق حالة العرض:
  /// - هل السائق يلتقط قبلي؟
  /// - أم أن هناك ركابًا آخرين في المسار الآن؟
  TripStopModel? get currentTargetStop {
    final currentStopId = trip?.currentTargetStopId ?? '';
    if (currentStopId.isEmpty) return null;

    try {
      return tripStops.firstWhere((s) => s.stopId == currentStopId);
    } catch (_) {
      return null;
    }
  }

  // ======================================================================
  // Getters — ETA Model
  // ======================================================================

  LivePassengerEtaModel? get currentUserEtaModel {
    if (trip == null || _userId == null) return null;
    return trip!.livePassengerEtas[_userId];
  }

  // ======================================================================
  // Getters — Live View
  // ======================================================================

  UserLiveViewModel? get currentUserLiveView {
    if (trip == null || _userId == null) return null;
    final lv = trip!.userLiveView;
    if (lv == null || lv.targetPassengerId != _userId) return null;
    return lv;
  }

  List<RoutePointModel> get userLivePolylinePoints {
    return currentUserLiveView?.polylinePoints ?? const [];
  }

  // ======================================================================
  // Getters — اشتقاق حالات الخصوصية للعرض فقط
  // ======================================================================

  /// هل السائق الآن في مرحلة pickup ويأخذ ركابًا قبل هذا الراكب؟
  ///
  /// هذا المنطق نُقل إلى helper للحفاظ على:
  /// - مركزية قرار العرض
  /// - التوافق مع الصفحة
  /// - عدم تضخم الكنترولر
  bool get isDriverPickingOthersBeforeUser =>
      UserTripViewHelper.isDriverPickingOthersBeforeUser(
        trip: trip,
        booking: booking,
        pickupStop: pickupStop,
        currentTargetStop: currentTargetStop,
        isDriverHeadingToUser: isDriverHeadingToUser,
      );

  /// هل السائق في pickup لكنه ليس متجهًا لهذا الراكب الآن
  /// والهدف الحالي متأخر عنه في الترتيب؟
  bool get isDriverPickingOthersAfterUser =>
      UserTripViewHelper.isDriverPickingOthersAfterUser(
        trip: trip,
        booking: booking,
        pickupStop: pickupStop,
        currentTargetStop: currentTargetStop,
        isDriverHeadingToUser: isDriverHeadingToUser,
      );

  /// الرسالة فوق الخريطة أو فوق طبقة منع التتبع
  String get mapMessage => UserTripViewHelper.mapMessage(
        isBookingCancelled: isBookingCancelled,
        showLiveMap: showLiveMap,
        driverPickingOthersBeforeUser: isDriverPickingOthersBeforeUser,
        driverPickingOthersAfterUser: isDriverPickingOthersAfterUser,
      );

  /// الرسالة النصية في لوحة الحالة السفلية
  String get waitingMessage => UserTripViewHelper.waitingMessage(
        showLiveMap: showLiveMap,
        currentUserEtaModel: currentUserEtaModel,
        displayedEtaText: displayedEtaText,
        rideStatus: booking?.rideStatus,
        routePhase: trip?.routePhase,
        driverPickingOthersBeforeUser: isDriverPickingOthersBeforeUser,
        driverPickingOthersAfterUser: isDriverPickingOthersAfterUser,
      );

  // ======================================================================
  // Stream — حالة الدردشة
  // ======================================================================
  Stream<bool> get isDriverHeadingToUserStream => _chatService.stream;

  // ======================================================================
  // الدالة: cancelCurrentBooking
  // ======================================================================
  Future<bool> cancelCurrentBooking() async {
    if (_bookingId == null || _tripId == null || _userId == null) {
      errorMessage = 'بيانات الرحلة غير مكتملة';
      notifyListeners();
      return false;
    }

    if (isCancelling) return false;
    if (!isBookingConfirmed) return false;

    try {
      isCancelling = true;
      errorMessage = null;
      notifyListeners();

      await _repository.cancelBooking(
        bookingId: _bookingId!,
        tripId: _tripId!,
        userId: _userId!,
      );

      isCancelling = false;
      notifyListeners();
      return true;
    } catch (e) {
      isCancelling = false;
      errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ======================================================================
  // الدالة: _cancelSubscriptions
  // ======================================================================
  Future<void> _cancelSubscriptions() async {
    await _tripSub?.cancel();
    await _bookingSub?.cancel();
    await _stopsSub?.cancel();
    _tripSub = null;
    _bookingSub = null;
    _stopsSub = null;
  }

  // ======================================================================
  // dispose
  // ======================================================================
  @override
  void dispose() {
    // ملاحظة:
    // في النسخة القديمة كان هنا cancelTripReminders من
    // TripReminderService.
    //
    // بعد إزالة هذا السيرفس من هذا الكنترولر لم نعد بحاجة
    // لهذا التنظيف، لأن:
    // - لم تعد هناك Timers جدولة تخص هذا الكنترولر
    // - والإشعارات الرسمية أصبحت خارجه

    _etaTicker.removeListener(notifyListeners);
    _etaTicker.dispose();
    _driverService.dispose();
    _chatService.dispose();
    _cancelSubscriptions();
    super.dispose();
  }
}