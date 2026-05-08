

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter_weijhah_app/microservices/route_optimization_service/replanning_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/booking_repository.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/passenger_stats_repository.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/trip_firestore_repository.dart';
import 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart'
    show TripPassengerStatuses, TripEventTypes;

// ──────────────────────────────────────────────────────────────────────
// [إضافة] استيراد Validation Layer
//
// TripStateValidator:
// يطبق قواعد الـ State Machine قبل تنفيذ أي transition فعلي.
//
// مثال:
// - لا يسمح بـ BOARDED إلا إذا كانت الحالة الحالية ARRIVED
// - لا يسمح بـ DROPPED_OFF إلا في dropoff phase
// - لا يسمح بالانتقال إلى dropoff قبل إنهاء pickup
// ──────────────────────────────────────────────────────────────────────
import 'package:flutter_weijhah_app/domain/validation/trip_state_validator.dart';

// ══════════════════════════════════════════════════════════════════════
// إشعارات الراكب (وصل، صعد، أُنزل) نُقلت إلى Cloud Functions
// تُطلق تلقائياً عند تغيير rideStatus في bookings/{bookingId}
// حتى تصل الإشعارات للراكب حتى لو التطبيق مغلق.
// ══════════════════════════════════════════════════════════════════════

class TripPassengerActionsController extends ChangeNotifier {
  /*
  ======================================================================
  الخدمات والـ repositories
  ======================================================================
  */
  final TripFirestoreRepository _tripRepository;
  final BookingRepository _bookingRepository;
  final PassengerStatsRepository _passengerStatsRepository;
  final ReplanningService _replanningService;

  // ────────────────────────────────────────────────────────────────────
  // [إضافة] validator مركزي
  //
  // هذه الطبقة لا تغير المنطق التشغيلي،
  // بل تمنع فقط تنفيذ action غير مسموح بحسب حالة الراكب والمرحلة.
  // ────────────────────────────────────────────────────────────────────
  final TripStateValidator _validator = const TripStateValidator();

  /*
  ======================================================================
  Callbacks
  ======================================================================
  */

  /// يُستدعى بعد كل إجراء عادي (صعود، إنزال، غياب...)
  final Future<void> Function() onActionCompleted;

  /// يُستدعى بعد اكتمال الالتقاط — يُحدِّث phase إلى dropoff
  final Future<void> Function() onPickupCompleted;

  /*
  ======================================================================
  حالة الإجراءات
  ======================================================================
  */

  /// رسالة حالة إعادة التخطيط
  String replanningStatus = 'لم يتم تنفيذ إعادة التخطيط بعد';

  /// منع الضغطات المكررة على نفس الإجراء لنفس الراكب
  final Set<String> _processingPassengerActions = {};

  /// توقيت الوصول لكل راكب
  final Map<String, DateTime> _arrivalTimesByPassengerId = {};

  /*
  ======================================================================
  المُنشئ Constructor
  ======================================================================
  */
  TripPassengerActionsController({
    required TripFirestoreRepository tripRepository,
    required BookingRepository bookingRepository,
    required PassengerStatsRepository passengerStatsRepository,
    required ReplanningService replanningService,
    required this.onActionCompleted,
    required this.onPickupCompleted,
  })  : _tripRepository = tripRepository,
        _bookingRepository = bookingRepository,
        _passengerStatsRepository = passengerStatsRepository,
        _replanningService = replanningService;

  /*
  ======================================================================
  الدالة: markStopArrived

  الهدف:
  تسجيل أن السائق وصل إلى نقطة التقاط هذا الراكب.

  [إضافة]
  قبل تنفيذ الوصول، نتحقق أن:
  - المرحلة الحالية pickup
  - حالة الراكب الحالية PENDING

  لماذا؟
  حتى لا نسجل ARRIVED لراكب:
  - صعد بالفعل
  - ألغي
  - اعتُبر NO_SHOW
  - أو كان النظام في dropoff
  ======================================================================
  */
  Future<void> markStopArrived({
    required String tripId,
    required String phase,
    required int planVersion,
    required String passengerId,
    required List<ReplanningStopState> tripStopStates,
  }) async {
    final String actionKey = 'arrive_$passengerId';
    if (!_tryBeginPassengerAction(actionKey)) return;

    try {
      final String? stopDocId = _findTripStopDocIdByPassengerId(
        passengerId: passengerId,
        stopType: 'pickup',
        tripStopStates: tripStopStates,
      );

      if (stopDocId == null) {
        replanningStatus = 'تعذر العثور على محطة الالتقاط الخاصة بالراكب';
        notifyListeners();
        return;
      }

      // ────────────────────────────────────────────────────────────────
      // [إضافة] قراءة الحالة الحالية للراكب ثم التحقق من صحة الوصول
      // ────────────────────────────────────────────────────────────────
      final String currentStatus = _findTripStopStatusByPassengerId(
            passengerId: passengerId,
            stopType: 'pickup',
            tripStopStates: tripStopStates,
          ) ??
          TripPassengerStatuses.pending;

      final validation = _validator.validateArrive(
        tripPhase: phase,
        passengerStatus: currentStatus,
      );

      if (!validation.isValid) {
        replanningStatus = validation.message;
        notifyListeners();
        return;
      }

      final DateTime now = DateTime.now();
      _arrivalTimesByPassengerId[passengerId] = now;

      await _tripRepository.updateTripStopDocument(
        tripId: tripId,
        stopDocId: stopDocId,
        data: {
          'status': TripPassengerStatuses.arrived,
          'arrivedAt': Timestamp.fromDate(now),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      await _tripRepository.logTripEvent(
        tripId: tripId,
        eventType: 'ARRIVED_STOP',
        phase: phase,
        planVersion: planVersion,
        passengerId: passengerId,
        stopId: stopDocId,
        extra: {'arrivedAt': Timestamp.fromDate(now)},
      );

      await _bookingRepository.updateBookingForPassenger(
        tripId: tripId,
        passengerId: passengerId,
        data: {
          'rideStatus': 'ARRIVED',
          'canTrackLive': true,
          'isCurrentTarget': true,
          'arrivedAt': Timestamp.fromDate(now),
        },
      );

      replanningStatus = 'تم الوصول إلى الراكب $passengerId';
      notifyListeners();

      await onActionCompleted();
    } finally {
      _finishPassengerAction(actionKey);
    }
  }

  /*
  ======================================================================
  الدالة: markPassengerBoarded

  الهدف:
  تسجيل صعود الراكب فعلياً إلى الباص.

  [إضافة]
  قبل تنفيذ الصعود، نتحقق أن:
  - المرحلة الحالية pickup
  - الحالة الحالية للراكب ARRIVED

  لماذا؟
  لا يجوز تسجيل BOARDED مباشرة من PENDING أو بعد NO_SHOW أو CANCELLED.
  ======================================================================
  */
  Future<void> markPassengerBoarded({
    required String tripId,
    required String phase,
    required int planVersion,
    required String passengerId,
    required List<ReplanningStopState> tripStopStates,
  }) async {
    final String actionKey = 'board_$passengerId';
    if (!_tryBeginPassengerAction(actionKey)) return;

    try {
      final String? stopDocId = _findTripStopDocIdByPassengerId(
        passengerId: passengerId,
        stopType: 'pickup',
        tripStopStates: tripStopStates,
      );

      if (stopDocId == null) {
        replanningStatus = 'تعذر العثور على محطة الالتقاط الخاصة بالراكب';
        notifyListeners();
        return;
      }

      final String currentStatus = _findTripStopStatusByPassengerId(
            passengerId: passengerId,
            stopType: 'pickup',
            tripStopStates: tripStopStates,
          ) ??
          TripPassengerStatuses.pending;

      final validation = _validator.validateBoard(
        tripPhase: phase,
        passengerStatus: currentStatus,
      );

      if (!validation.isValid) {
        replanningStatus = validation.message;
        notifyListeners();
        return;
      }

      final DateTime now = DateTime.now();
      final DateTime arrivedAt = _arrivalTimesByPassengerId[passengerId] ?? now;
      final int waitingTimeSec = now.difference(arrivedAt).inSeconds < 0
          ? 0
          : now.difference(arrivedAt).inSeconds;

      await _tripRepository.updateTripStopDocument(
        tripId: tripId,
        stopDocId: stopDocId,
        data: {
          'status': TripPassengerStatuses.boarded,
          'boardedAt': Timestamp.fromDate(now),
          'waitingTimeSec': waitingTimeSec,
          'isCompleted': true,
          'completedAt': Timestamp.fromDate(now),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      await _tripRepository.logTripEvent(
        tripId: tripId,
        eventType: TripEventTypes.passengerBoarded,
        phase: phase,
        planVersion: planVersion,
        passengerId: passengerId,
        stopId: stopDocId,
        extra: {
          'boardedAt': Timestamp.fromDate(now),
          'waitingTimeSec': waitingTimeSec,
        },
      );

      await _passengerStatsRepository.updateStatsOnBoarded(
        passengerId: passengerId,
        waitingTimeSec: waitingTimeSec,
      );

      await _bookingRepository.updateBookingForPassenger(
        tripId: tripId,
        passengerId: passengerId,
        data: {
          'rideStatus': 'BOARDED',
          'boardedAt': Timestamp.fromDate(now),
          'waitingTimeSec': waitingTimeSec,
          'canTrackLive': true,
          'isCurrentTarget': false,
        },
      );

      replanningStatus =
          'تم تسجيل الراكب $passengerId كـ BOARDED، ووقت الانتظار = $waitingTimeSec ثانية';

      notifyListeners();

      await onActionCompleted();
    } finally {
      _finishPassengerAction(actionKey);
    }
  }

  /*
  ======================================================================
  الدالة: markPassengerNoShowAndReplan

  الهدف:
  تسجيل أن الراكب لم يحضر، ثم إعادة التخطيط.

  [إضافة]
  قبل التنفيذ، نتحقق أن:
  - المرحلة pickup
  - حالة الراكب ARRIVED

  لماذا؟
  لأن NoShow في هذا المنطق يعني:
  "السائق وصل، والراكب لم يظهر".

  [إضافة موضعية]
  بعد تحديث pickup إلى NO_SHOW،
  نقوم أيضًا بتنظيف dropoff التابعة لنفس الراكب حتى لا تبقى
  وجهته ضمن خطة الرحلة رغم أنه لم يصعد أصلًا.
  ======================================================================
  */
  Future<void> markPassengerNoShowAndReplan({
    required String tripId,
    required String phase,
    required int planVersion,
    required String passengerId,
    required List<ReplanningStopState> tripStopStates,
  }) async {
    final String actionKey = 'noshow_$passengerId';
    if (!_tryBeginPassengerAction(actionKey)) return;

    try {
      final String? stopDocId = _findTripStopDocIdByPassengerId(
        passengerId: passengerId,
        stopType: 'pickup',
        tripStopStates: tripStopStates,
      );

      if (stopDocId == null) {
        replanningStatus = 'تعذر العثور على محطة الالتقاط الخاصة بالراكب';
        notifyListeners();
        return;
      }

      final String currentStatus = _findTripStopStatusByPassengerId(
            passengerId: passengerId,
            stopType: 'pickup',
            tripStopStates: tripStopStates,
          ) ??
          TripPassengerStatuses.pending;

      final validation = _validator.validateNoShow(
        tripPhase: phase,
        passengerStatus: currentStatus,
      );

      if (!validation.isValid) {
        replanningStatus = validation.message;
        notifyListeners();
        return;
      }

      final DateTime now = DateTime.now();

      await _tripRepository.updateTripStopDocument(
        tripId: tripId,
        stopDocId: stopDocId,
        data: {
          'status': TripPassengerStatuses.noShow,
          'isCompleted': true,
          'completedAt': Timestamp.fromDate(now),
          'skipReason': 'no_show',
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      // ==========================================================
      // [إضافة]
      // تنظيف محطة الإنزال التابعة لنفس الراكب أيضاً
      // لأن الراكب الذي أصبح NO_SHOW لن يصل أصلاً إلى مرحلة dropoff.
      // ==========================================================
      await _cleanupPassengerDropoffStop(
        tripId: tripId,
        passengerId: passengerId,
        tripStopStates: tripStopStates,
        now: now,
        skipReason: 'pickup_no_show',
      );

      await _tripRepository.logTripEvent(
        tripId: tripId,
        eventType: TripEventTypes.passengerNoShow,
        phase: phase,
        planVersion: planVersion,
        passengerId: passengerId,
        stopId: stopDocId,
        extra: {'recordedAt': Timestamp.fromDate(now)},
      );

      await _passengerStatsRepository.updateStatsOnNoShow(
        passengerId: passengerId,
      );

      await _bookingRepository.updateBookingForPassenger(
        tripId: tripId,
        passengerId: passengerId,
        data: {
          'rideStatus': 'NO_SHOW',
          'status': 'COMPLETED',
          'noShowAt': Timestamp.fromDate(now),
          'canTrackLive': false,
          'isCurrentTarget': false,
        },
      );

      replanningStatus = 'جاري إعادة التخطيط بعد تسجيل عدم حضور الراكب...';
      notifyListeners();

      final result = await _replanningService.replanFromOperationalEvent(
        tripId: tripId,
        currentPhase: phase,
        eventType: TripEventTypes.passengerNoShow,
        currentPlanVersion: planVersion,
        stopStates: tripStopStates,
      );

      replanningStatus = result.reason;
      notifyListeners();
      await onActionCompleted();
    } finally {
      _finishPassengerAction(actionKey);
    }
  }

  /*
  ======================================================================
  الدالة: markPassengerCancelledAndReplan

  الهدف:
  تسجيل أثر إلغاء الراكب تشغيلياً ثم إعادة التخطيط.

  [إضافة]
  قبل التنفيذ، نتحقق أن:
  - المرحلة pickup
  - الحالة الحالية ليست من الحالات النهائية التي لا يجوز بعدها الإلغاء

  ملاحظة:
  لم نغير منطقك، فقط أضفنا طبقة حماية قبل التنفيذ.

  [إضافة موضعية]
  بعد إلغاء pickup، يتم أيضًا تنظيف dropoff التابعة لنفس الراكب
  حتى لا تبقى محطته في مسار الإنزال لاحقًا.
  ======================================================================
  */
  Future<void> markPassengerCancelledAndReplan({
    required String tripId,
    required String phase,
    required int planVersion,
    required String passengerId,
    required List<ReplanningStopState> tripStopStates,
  }) async {
    final String actionKey = 'cancel_$passengerId';
    if (!_tryBeginPassengerAction(actionKey)) return;

    try {
      final String? stopDocId = _findTripStopDocIdByPassengerId(
        passengerId: passengerId,
        stopType: 'pickup',
        tripStopStates: tripStopStates,
      );

      if (stopDocId == null) {
        replanningStatus = 'تعذر العثور على محطة الالتقاط الخاصة بالراكب';
        notifyListeners();
        return;
      }

      final String currentStatus = _findTripStopStatusByPassengerId(
            passengerId: passengerId,
            stopType: 'pickup',
            tripStopStates: tripStopStates,
          ) ??
          TripPassengerStatuses.pending;

      final validation = _validator.validateCancel(
        tripPhase: phase,
        passengerStatus: currentStatus,
      );

      if (!validation.isValid) {
        replanningStatus = validation.message;
        notifyListeners();
        return;
      }

      final DateTime now = DateTime.now();

      await _tripRepository.updateTripStopDocument(
        tripId: tripId,
        stopDocId: stopDocId,
        data: {
          'status': TripPassengerStatuses.cancelled,
          'isCompleted': true,
          'completedAt': Timestamp.fromDate(now),
          'skipReason': 'cancelled',
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      // ==========================================================
      // [إضافة]
      // تنظيف محطة الإنزال التابعة لنفس الراكب أيضاً
      // لأن الراكب الملغى لا يجب أن يبقى له dropoff داخل الخطة.
      // ==========================================================
      await _cleanupPassengerDropoffStop(
        tripId: tripId,
        passengerId: passengerId,
        tripStopStates: tripStopStates,
        now: now,
        skipReason: 'pickup_cancelled',
      );

      await _tripRepository.logTripEvent(
        tripId: tripId,
        eventType: TripEventTypes.passengerCancelled,
        phase: phase,
        planVersion: planVersion,
        passengerId: passengerId,
        stopId: stopDocId,
        extra: {'recordedAt': Timestamp.fromDate(now)},
      );

      await _passengerStatsRepository.updateStatsOnCancelled(
        passengerId: passengerId,
      );

      await _bookingRepository.updateBookingForPassenger(
        tripId: tripId,
        passengerId: passengerId,
        data: {
          'rideStatus': 'CANCELLED',
          'status': 'CANCELLED',
          'cancelledAt': Timestamp.fromDate(now),
          'cancelledBy': 'PASSENGER',
          'canTrackLive': false,
          'isCurrentTarget': false,
        },
      );

      replanningStatus = 'جاري إعادة التخطيط بعد إلغاء الراكب...';
      notifyListeners();

      final result = await _replanningService.replanFromOperationalEvent(
        tripId: tripId,
        currentPhase: phase,
        eventType: TripEventTypes.passengerCancelled,
        currentPlanVersion: planVersion,
        stopStates: tripStopStates,
      );

      replanningStatus = result.reason;
      notifyListeners();
      await onActionCompleted();
    } finally {
      _finishPassengerAction(actionKey);
    }
  }

  /*
  ======================================================================
  الدالة: markPassengerDroppedOff

  الهدف:
  تسجيل إنزال الراكب عند وجهته.

  [إضافة]
  قبل التنفيذ، نتحقق أن:
  - المرحلة الحالية dropoff
  - الحالة الحالية للراكب BOARDED

  لماذا؟
  لأن الإنزال لا يجوز:
  - في pickup
  - ولا لراكب لم يصعد أصلاً

  [التعديل هنا فقط]
  التحقق أصبح يقرأ حالة pickup للراكب بدل dropoff،
  لأن BOARDED موجودة على pickup stop وليس dropoff stop.
  ======================================================================
  */
  Future<void> markPassengerDroppedOff({
    required String tripId,
    required String phase,
    required int planVersion,
    required String passengerId,
    required List<ReplanningStopState> tripStopStates,
  }) async {
    final String actionKey = 'drop_$passengerId';
    if (!_tryBeginPassengerAction(actionKey)) return;

    try {
      final String? stopDocId = _findTripStopDocIdByPassengerId(
        passengerId: passengerId,
        stopType: 'dropoff',
        tripStopStates: tripStopStates,
      );

      if (stopDocId == null) {
        replanningStatus = 'تعذر العثور على محطة الإنزال الخاصة بالراكب';
        notifyListeners();
        return;
      }

      // ────────────────────────────────────────────────────────────────
      // التعديل الوحيد:
      // بدل ما نقرأ status من dropoff stop،
      // نقرأه من pickup stop لأن BOARDED تُسجل هناك.
      // ────────────────────────────────────────────────────────────────
      final String currentStatus = _findTripStopStatusByPassengerId(
            passengerId: passengerId,
            stopType: 'pickup',
            tripStopStates: tripStopStates,
          ) ??
          TripPassengerStatuses.pending;

      final validation = _validator.validateDropoff(
        tripPhase: phase,
        passengerStatus: currentStatus,
      );

      if (!validation.isValid) {
        replanningStatus = validation.message;
        notifyListeners();
        return;
      }

      final DateTime now = DateTime.now();

      await _tripRepository.updateTripStopDocument(
        tripId: tripId,
        stopDocId: stopDocId,
        data: {
          'status': TripPassengerStatuses.droppedOff,
          'droppedOffAt': Timestamp.fromDate(now),
          'isCompleted': true,
          'completedAt': Timestamp.fromDate(now),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      await _tripRepository.logTripEvent(
        tripId: tripId,
        eventType: TripEventTypes.passengerDroppedOff,
        phase: phase,
        planVersion: planVersion,
        passengerId: passengerId,
        stopId: stopDocId,
        extra: {'droppedOffAt': Timestamp.fromDate(now)},
      );

      await _bookingRepository.updateBookingForPassenger(
        tripId: tripId,
        passengerId: passengerId,
        data: {
          'rideStatus': 'COMPLETED',
          'status': 'COMPLETED',
          'droppedOffAt': Timestamp.fromDate(now),
          'canTrackLive': false,
          'isCurrentTarget': false,
          'ratingPending': true,
        },
      );

      replanningStatus = 'تم إنزال الراكب $passengerId بنجاح';
      notifyListeners();

      await onActionCompleted();
    } finally {
      _finishPassengerAction(actionKey);
    }
  }

  /*
  ======================================================================
  الدالة: completePickupAndBuildDropoff

  الهدف:
  إنهاء مرحلة pickup رسمياً ثم بناء dropoff route.

  [إضافة]
  قبل الانتقال إلى dropoff، نتحقق أن كل ركاب pickup
  تم التعامل معهم فعلاً:
  - BOARDED
  - NO_SHOW
  - CANCELLED

  لماذا؟
  حتى لا ننتقل إلى dropoff بينما لا يزال هناك راكب Pending أو Arrived.
  ======================================================================
  */
  Future<void> completePickupAndBuildDropoff({
    required String tripId,
    required String phase,
    required int planVersion,
    required List<ReplanningStopState> tripStopStates,
  }) async {
    final pickupStatuses = tripStopStates
        .where((s) => s.stopType == 'pickup')
        .map((s) => s.status)
        .toList();

    final validation = _validator.validatePhaseTransitionToDropoff(
      pickupStatuses: pickupStatuses,
    );

    if (!validation.isValid) {
      replanningStatus = validation.message;
      notifyListeners();
      return;
    }

    replanningStatus = 'جاري بناء مسار الإنزال للركاب الذين تم التقاطهم...';
    notifyListeners();

    await _tripRepository.logTripEvent(
      tripId: tripId,
      eventType: TripEventTypes.allPassengersPickedUp,
      phase: phase,
      planVersion: planVersion,
      extra: {'triggeredAt': FieldValue.serverTimestamp()},
    );

    final result = await _replanningService.replanFromOperationalEvent(
      tripId: tripId,
      currentPhase: phase,
      eventType: TripEventTypes.allPassengersPickedUp,
      currentPlanVersion: planVersion,
      stopStates: tripStopStates,
    );

    replanningStatus = result.reason;
    notifyListeners();

    await onPickupCompleted();
  }

  /*
  ======================================================================
  Private Helpers
  ======================================================================
  */

  bool _tryBeginPassengerAction(String key) {
    if (_processingPassengerActions.contains(key)) return false;
    _processingPassengerActions.add(key);
    return true;
  }

  void _finishPassengerAction(String key) {
    _processingPassengerActions.remove(key);
  }

  String? _findTripStopDocIdByPassengerId({
    required String passengerId,
    required String stopType,
    required List<ReplanningStopState> tripStopStates,
  }) {
    try {
      final match = tripStopStates.firstWhere(
        (stop) =>
            stop.passengerId == passengerId && stop.stopType == stopType,
      );
      return match.stopId;
    } catch (_) {
      return null;
    }
  }

  String? _findTripStopStatusByPassengerId({
    required String passengerId,
    required String stopType,
    required List<ReplanningStopState> tripStopStates,
  }) {
    try {
      final match = tripStopStates.firstWhere(
        (stop) =>
            stop.passengerId == passengerId && stop.stopType == stopType,
      );
      return match.status;
    } catch (_) {
      return null;
    }
  }

  /*
  ======================================================================
  الدالة: _cleanupPassengerDropoffStop

  الهدف:
  تنظيف محطة الإنزال التابعة لنفس الراكب عند خروجه من الرحلة
  في مرحلة pickup بسبب:
  - NO_SHOW
  - CANCELLED

  لماذا دالة منفصلة؟
  حتى نبقي markPassengerNoShowAndReplan و
  markPassengerCancelledAndReplan نظيفتين،
  ونضمن أن نفس السلوك يُستخدم في الحالتين بدون تكرار منطق كثير.

  ملاحظات:
  - إذا لم توجد محطة dropoff أصلًا → لا نفعل شيئًا
  - لا نرمي خطأ إذا لم نجدها
  - نستخدم status = CANCELLED لأنه أنسب حالة نهائية لإخراج
    محطة الإنزال من الخطة اللاحقة
  ======================================================================
  */
  Future<void> _cleanupPassengerDropoffStop({
    required String tripId,
    required String passengerId,
    required List<ReplanningStopState> tripStopStates,
    required DateTime now,
    required String skipReason,
  }) async {
    final String? dropoffStopDocId = _findTripStopDocIdByPassengerId(
      passengerId: passengerId,
      stopType: 'dropoff',
      tripStopStates: tripStopStates,
    );

    if (dropoffStopDocId == null) return;

    await _tripRepository.updateTripStopDocument(
      tripId: tripId,
      stopDocId: dropoffStopDocId,
      data: {
        'status': TripPassengerStatuses.cancelled,
        'isCompleted': true,
        'completedAt': Timestamp.fromDate(now),
        'skipReason': skipReason,
        'visibleToPassenger': false,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
  }
}