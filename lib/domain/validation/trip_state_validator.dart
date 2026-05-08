/*
======================================================================
اسم الملف:
trip_state_validator.dart

المسار المقترح:
lib/domain/validation/trip_state_validator.dart

الطبقة:
Domain Layer / Validation

الهدف من الملف:
تطبيق قواعد النظام الرسمية على أي action قبل تنفيذه فعليًا.

هذا الملف هو الطبقة التي تمنع:
- transitions غير المنطقية
- الكتابات الخاطئة في Firestore
- تضارب الحالات بين tripStop و booking
- الانتقال المبكر بين pickup و dropoff
- إنهاء الرحلة قبل اكتمالها فعليًا

كيف يُستخدم؟
قبل أي إجراء تشغيلي مهم:
- markStopArrived
- markPassengerBoarded
- markPassengerNoShow
- markPassengerCancelled
- markPassengerDroppedOff
- completePickupAndBuildDropoff
- completeTrip

نستدعي validator أولاً.
إذا كان التحقق مرفوضًا:
- نوقف العملية
- نعرض الرسالة
- لا نكمل أي كتابة على Firestore

مهم:
هذا الملف لا يقرأ Firestore
ولا يبني Widgets
ولا يحدث UI
هو فقط يطبّق قواعد النظام.
======================================================================
*/

import 'trip_validation_result.dart';
import 'trip_validation_rules.dart';

class TripStateValidator {
  const TripStateValidator();

  // ====================================================================
  // validateArrive
  //
  // الهدف:
  // التحقق من صحة تسجيل "وصل السائق للراكب".
  //
  // القاعدة:
  // - المرحلة يجب أن تكون pickup
  // - حالة الراكب يجب أن تكون PENDING
  // ====================================================================
  TripValidationResult validateArrive({
    required String tripPhase,
    required String passengerStatus,
  }) {
    if (tripPhase != TripValidationRules.pickup) {
      return TripValidationResult.invalid(
        code: 'ARRIVE_WRONG_PHASE',
        message: 'لا يمكن تسجيل الوصول خارج مرحلة الالتقاط',
      );
    }

    if (passengerStatus != TripValidationRules.pending) {
      return TripValidationResult.invalid(
        code: 'ARRIVE_INVALID_STATUS',
        message: 'يمكن تسجيل الوصول فقط إذا كانت حالة الراكب PENDING',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateBoard
  //
  // الهدف:
  // التحقق من صحة تسجيل صعود الراكب.
  //
  // القاعدة:
  // - المرحلة pickup
  // - حالة الراكب الحالية ARRIVED
  // ====================================================================
  TripValidationResult validateBoard({
    required String tripPhase,
    required String passengerStatus,
  }) {
    if (tripPhase != TripValidationRules.pickup) {
      return TripValidationResult.invalid(
        code: 'BOARD_WRONG_PHASE',
        message: 'لا يمكن تسجيل الصعود خارج مرحلة الالتقاط',
      );
    }

    if (passengerStatus != TripValidationRules.arrived) {
      return TripValidationResult.invalid(
        code: 'BOARD_INVALID_STATUS',
        message: 'لا يمكن تسجيل الصعود إلا بعد ARRIVED',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateNoShow
  //
  // الهدف:
  // التحقق من صحة تسجيل NO_SHOW.
  //
  // القاعدة:
  // - المرحلة pickup
  // - الحالة الحالية ARRIVED
  //
  // لماذا ليس من PENDING؟
  // لأن المنطق التشغيلي الأدق:
  // أولاً السائق يصل
  // ثم إذا لم يحضر الراكب → NO_SHOW
  // ====================================================================
  TripValidationResult validateNoShow({
    required String tripPhase,
    required String passengerStatus,
  }) {
    if (tripPhase != TripValidationRules.pickup) {
      return TripValidationResult.invalid(
        code: 'NOSHOW_WRONG_PHASE',
        message: 'لا يمكن تسجيل عدم الحضور خارج مرحلة الالتقاط',
      );
    }

    if (passengerStatus != TripValidationRules.arrived) {
      return TripValidationResult.invalid(
        code: 'NOSHOW_INVALID_STATUS',
        message: 'لا يمكن تسجيل NO_SHOW إلا بعد ARRIVED',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateCancel
  //
  // الهدف:
  // التحقق من صحة تسجيل إلغاء الراكب تشغيليًا.
  //
  // القاعدة:
  // - يتم في pickup فقط
  // - لا يجوز إذا كان الراكب:
  //   BOARDED / NO_SHOW / CANCELLED / DROPPED_OFF
  // ====================================================================
  TripValidationResult validateCancel({
    required String tripPhase,
    required String passengerStatus,
  }) {
    if (tripPhase != TripValidationRules.pickup) {
      return TripValidationResult.invalid(
        code: 'CANCEL_WRONG_PHASE',
        message: 'الإلغاء التشغيلي مسموح فقط أثناء الالتقاط',
      );
    }

    const forbidden = {
      TripValidationRules.boarded,
      TripValidationRules.noShow,
      TripValidationRules.cancelledStop,
      TripValidationRules.droppedOff,
    };

    if (forbidden.contains(passengerStatus)) {
      return TripValidationResult.invalid(
        code: 'CANCEL_INVALID_STATUS',
        message: 'لا يمكن إلغاء راكب تم التعامل معه بالفعل',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateDropoff
  //
  // الهدف:
  // التحقق من صحة تسجيل إنزال راكب.
  //
  // القاعدة:
  // - المرحلة dropoff
  // - الحالة الحالية BOARDED
  // ====================================================================
  TripValidationResult validateDropoff({
    required String tripPhase,
    required String passengerStatus,
  }) {
    if (tripPhase != TripValidationRules.dropoff) {
      return TripValidationResult.invalid(
        code: 'DROPOFF_WRONG_PHASE',
        message: 'لا يمكن تسجيل الإنزال خارج مرحلة الإنزال',
      );
    }

    if (passengerStatus != TripValidationRules.boarded) {
      return TripValidationResult.invalid(
        code: 'DROPOFF_INVALID_STATUS',
        message: 'لا يمكن إنزال راكب إلا إذا كانت حالته BOARDED',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validatePhaseTransitionToDropoff
  //
  // الهدف:
  // التحقق من صحة الانتقال من pickup إلى dropoff.
  //
  // القاعدة:
  // يجب أن تكون كل محطات pickup قد تم التعامل معها:
  // - BOARDED
  // - NO_SHOW
  // - CANCELLED
  // ====================================================================
  TripValidationResult validatePhaseTransitionToDropoff({
    required List<String> pickupStatuses,
  }) {
    if (pickupStatuses.isEmpty) {
      return TripValidationResult.invalid(
        code: 'NO_PICKUP_STOPS',
        message: 'لا يمكن الانتقال إلى مرحلة الإنزال بدون محطات التقاط',
      );
    }

    final allHandled = pickupStatuses.every(
      TripValidationRules.isPickupHandledStatus,
    );

    if (!allHandled) {
      return TripValidationResult.invalid(
        code: 'PICKUP_NOT_FINISHED',
        message: 'لا يمكن الانتقال إلى الإنزال قبل إنهاء جميع ركاب الالتقاط',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateTripCompletion
  //
  // الهدف:
  // التحقق من صحة إنهاء الرحلة.
  //
  // القاعدة:
  // كل الركاب الذين دخلوا dropoff فعلاً يجب أن يكونوا DROPPED_OFF
  // ====================================================================
  TripValidationResult validateTripCompletion({
    required List<String> boardedPassengerDropoffStatuses,
  }) {
    if (boardedPassengerDropoffStatuses.isEmpty) {
      return TripValidationResult.invalid(
        code: 'NO_DROPOFF_PASSENGERS',
        message: 'لا يمكن إنهاء الرحلة بدون ركاب إنزال فعليين',
      );
    }

    final allDropped = boardedPassengerDropoffStatuses.every(
      (status) => status == TripValidationRules.droppedOff,
    );

    if (!allDropped) {
      return TripValidationResult.invalid(
        code: 'DROPOFF_NOT_FINISHED',
        message: 'لا يمكن إنهاء الرحلة قبل إنزال جميع الركاب الذين صعدوا',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateMirrorConsistency
  //
  // الهدف:
  // التحقق من عدم وجود تعارض واضح بين tripStop و booking.
  //
  // ملاحظة:
  // tripStop هو المصدر الأساسي للحقيقة
  // و booking يجب أن يعكسه فقط
  // ====================================================================
  TripValidationResult validateMirrorConsistency({
    required String tripStopStatus,
    required String bookingRideStatus,
  }) {
    final Map<String, String> expectedMirror = {
      TripValidationRules.pending    : TripValidationRules.waiting,
      TripValidationRules.arrived    : TripValidationRules.rideArrived,
      TripValidationRules.boarded    : TripValidationRules.rideBoarded,
      TripValidationRules.noShow     : TripValidationRules.noShow,
      TripValidationRules.cancelledStop : TripValidationRules.rideCancelled,
      TripValidationRules.droppedOff : TripValidationRules.rideCompleted,
    };

    final expectedRideStatus = expectedMirror[tripStopStatus];

    if (expectedRideStatus == null) {
      return TripValidationResult.invalid(
        code: 'UNKNOWN_TRIPSTOP_STATUS',
        message: 'حالة tripStop غير معروفة: $tripStopStatus',
      );
    }

    if (bookingRideStatus != expectedRideStatus) {
      return TripValidationResult.invalid(
        code: 'MIRROR_MISMATCH',
        message:
            'يوجد تعارض بين tripStop ($tripStopStatus) و booking ($bookingRideStatus)',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateSingleCurrentTarget
  //
  // الهدف:
  // التحقق من أن عدد الأهداف الحالية لا يتجاوز واحدًا.
  //
  // يفيدك لاحقًا عند فحص bookings أو targets الحالية.
  // ====================================================================
  TripValidationResult validateSingleCurrentTarget({
    required int currentTargetsCount,
  }) {
    if (currentTargetsCount < 0) {
      return TripValidationResult.invalid(
        code: 'NEGATIVE_TARGET_COUNT',
        message: 'عدد الأهداف الحالية لا يمكن أن يكون سالبًا',
      );
    }

    if (currentTargetsCount > 1) {
      return TripValidationResult.invalid(
        code: 'MULTIPLE_CURRENT_TARGETS',
        message: 'يوجد أكثر من هدف حالي، وهذا غير مسموح في النظام',
      );
    }

    return TripValidationResult.valid();
  }

  // ====================================================================
  // validateDropoffPassengerEligibility
  //
  // الهدف:
  // التحقق من أن الراكب مسموح له أصلاً بالدخول في dropoff route.
  //
  // القاعدة:
  // فقط BOARDED يدخل إلى مسار الإنزال
  // ====================================================================
  TripValidationResult validateDropoffPassengerEligibility({
    required String pickupStatus,
  }) {
    if (!TripValidationRules.canEnterDropoff(pickupStatus)) {
      return TripValidationResult.invalid(
        code: 'INVALID_DROPOFF_ELIGIBILITY',
        message: 'لا يمكن إدخال راكب إلى مسار الإنزال ما لم يكن BOARDED',
      );
    }

    return TripValidationResult.valid();
  }
}