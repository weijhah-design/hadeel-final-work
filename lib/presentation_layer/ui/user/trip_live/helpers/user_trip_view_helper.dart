/*
======================================================================
اسم الملف: user_trip_view_helper.dart

المسار المقترح:
lib/presentation_layer/ui/user/trip_live/helpers/user_trip_view_helper.dart

الطبقة:
Presentation Layer / User / Trip Live / Helpers

الهدف من الملف:
Pure static functions لحساب حالة العرض الخاصة بواجهة الراكب.

لا تحتوي على أي state أو ChangeNotifier أو Firestore calls.
كل دالة تأخذ بياناتها كـ parameters وتُعيد نتيجة.

مبدأ الفصل:
الكنترولر الرئيسي (UserLiveTripController) يحتوي على البيانات.
هذا الملف يحتوي على منطق تحويل البيانات إلى view state.

لماذا ليست في driver side؟
هذا المنطق مرتبط تماماً بمنظور الراكب:
- خطوات timeline الراكب
- رسائل خاصة بتجربة الراكب
- شروط إظهار الخريطة للراكب
- منطق الخصوصية قبل/بعد دور الراكب

من يستخدم هذا الملف؟
- UserLiveTripController فقط

مهم جداً:
هذا الملف لا يكتب في Firestore ولا يطلق streams
ولا يغيّر أي state تشغيلية. دوره قراءة-only فقط.

[ملاحظة تصميمية مهمة]
في النسخة السابقة كان قرار:
"هل السائق متجه لهذا الراكب الآن؟"
يعتمد على اجتماع أكثر من مصدر بشكل صارم:
- trip.currentTargetPassengerId
- booking.isCurrentTarget
- booking.canTrackLive
- booking.rideStatus == driverOnTheWay

وهذا كان يسبب حساسية عالية جداً لأي تأخر مزامنة بين trip و booking.

في هذه النسخة:
- نجعل trip هو المصدر الأساسي للهدف الحالي
- ونستخدم booking فقط كـ guard خفيف لاستبعاد الحالات النهائية
  أو غير الصالحة للعرض الحي
- بدون كسر المنطق العام للصفحات
======================================================================
*/

import 'package:flutter_weijhah_app/data/models/user_live_trip_models.dart';

abstract final class UserTripViewHelper {
  // ====================================================================
  // Timeline / Stepper
  // ====================================================================

  static int currentStepIndex({
    required UserBookingModel? booking,
    required String? routePhase,
  }) {
    if (booking == null) return 0;

    switch (booking.rideStatus) {
      case RideStatus.waiting:
        return 1;

      case RideStatus.driverOnTheWay:
        return 2;

      case RideStatus.arrived:
        return 3;

      case RideStatus.boarded:
        if (routePhase == 'pickup') {
          return 4;
        }
        return 5;

      case RideStatus.dropoffInProgress:
        return 5;

      case RideStatus.completed:
        return 6;

      case RideStatus.cancelled:
        return 0;

      case RideStatus.unknown:
        return 0;
    }
  }

  static String currentStepLabel({
    required UserBookingModel? booking,
    required String? routePhase,
  }) {
    final step = currentStepIndex(
      booking: booking,
      routePhase: routePhase,
    );

    switch (step) {
      case 1:
        return 'تم تأكيد الحجز';
      case 2:
        return 'السائق في طريقه إليك';
      case 3:
        return 'وصل السائق إلى نقطة الالتقاط';
      case 4:
        return 'تم الصعود';
      case 5:
        return 'في الطريق إلى الوجهة';
      case 6:
        return 'تم الوصول';
      default:
        return 'بانتظار الرحلة';
    }
  }

  // ====================================================================
  // رسائل العرض
  // ====================================================================

  static String mapMessage({
    required bool isBookingCancelled,
    required bool showLiveMap,
    required bool driverPickingOthersBeforeUser,
    required bool driverPickingOthersAfterUser,
  }) {
    if (isBookingCancelled) return 'تم إلغاء الحجز';

    if (showLiveMap) {
      return 'السائق في طريقه إليك الآن';
    }

    if (driverPickingOthersBeforeUser || driverPickingOthersAfterUser) {
      return 'يمكنك رؤية موقع الباص على الخريطة أثناء التقاط الركاب الآخرين';
    }

    return 'يمكنك متابعة موقع الباص على الخريطة';
  }

  static String waitingMessage({
    required bool showLiveMap,
    required LivePassengerEtaModel? currentUserEtaModel,
    required String displayedEtaText,
    required RideStatus? rideStatus,
    required String? routePhase,
    required bool driverPickingOthersBeforeUser,
    required bool driverPickingOthersAfterUser,
  }) {
    // إذا التتبع الحي ظاهر فعلاً، فالرسالة الأساسية تكون مباشرة.
if (showLiveMap) {
  if (displayedEtaText != 'جاري الحساب') {
    return 'الوقت المتوقع لوصول السائق إليك: $displayedEtaText';
  }
  return 'السائق متجه إليك الآن';
}
    // ─────────────────────────────────────────────────────────────
    // مرحلة الإنزال:
    // هنا نسمح بإظهار ETA الخاص بالوجهة.
    // ─────────────────────────────────────────────────────────────
    if (routePhase == 'dropoff') {
      if (displayedEtaText == 'جاري الحساب') {
        return 'في طريقك إلى وجهتك';
      }
      return 'ستصل إلى وجهتك خلال $displayedEtaText';
    }

    // ─────────────────────────────────────────────────────────────
    // إذا كان الراكب قد صعد بالفعل وما زالت الرحلة في pickup
    // فهذا يعني أن السائق يلتقط ركابًا آخرين.
    // لا نعرض ETA هنا حتى لا نعطي معنى غير دقيق.
    // ─────────────────────────────────────────────────────────────
    if (rideStatus == RideStatus.boarded && routePhase == 'pickup') {
      return 'السائق يلتقط ركابًا آخرين';
    }

    // احتياط إضافي:
    if (rideStatus == RideStatus.boarded) {
      return 'السائق يلتقط ركابًا آخرين';
    }

    // ─────────────────────────────────────────────────────────────
    // السائق يلتقط قبلي:
    // لا تظهر الخريطة حفاظًا على خصوصية الركاب الآخرين
    // لكن يمكن إظهار ETA تقريبي لوصوله إليّ.
    // ─────────────────────────────────────────────────────────────
    if (driverPickingOthersBeforeUser) {
      if (displayedEtaText == 'جاري الحساب') {
        return 'السائق يلتقط ركابًا آخرين قبل الوصول إليك';
      }
      //return 'الوقت المتوقع لوصول السائق إليك: $displayedEtaText';
            return 'السائق يلتقط ركابًا آخرين';

    }

    // ─────────────────────────────────────────────────────────────
    // السائق يلتقط بعدي:
    // هنا المقصود أن الهدف الحالي ليس أنا، ولا نعرض ETA حتى لا
    // نعطي إيحاء غير صحيح أو نكشف تتبعًا لا يجب كشفه.
    // ─────────────────────────────────────────────────────────────
    if (driverPickingOthersAfterUser) {
      return 'السائق يلتقط ركابًا آخرين';
    }

    // ─────────────────────────────────────────────────────────────
    // احتياط:
    // لو كانت هناك ETA لي لكنها ليست حالة تتبع مباشر
    // نعرضها كنص فقط.
    // ─────────────────────────────────────────────────────────────
    if (currentUserEtaModel != null) {
      if (displayedEtaText == 'جاري الحساب') {
        return 'بانتظار تحديث وقت الوصول';
      }
      return 'الوقت المتوقع لوصول السائق إليك: $displayedEtaText';
    }

    return 'بانتظار تحديث الرحلة';
  }

  // ====================================================================
  // محطات الراكب
  // ====================================================================

  static TripStopModel? resolvePickupStop({
    required UserBookingModel? booking,
    required List<TripStopModel> tripStops,
  }) {
    if (booking == null) return null;

    try {
      return tripStops.firstWhere((s) => s.stopId == booking.pickupStopId);
    } catch (_) {
      return null;
    }
  }

  static TripStopModel? resolveDropoffStop({
    required UserBookingModel? booking,
    required List<TripStopModel> tripStops,
  }) {
    if (booking == null) return null;

    try {
      return tripStops.firstWhere((s) => s.stopId == booking.dropoffStopId);
    } catch (_) {
      return null;
    }
  }

  // ====================================================================
  // Live Map Decision
  // ====================================================================

  static bool shouldShowLiveMap({
    required bool isTripActive,
    required bool isBookingConfirmed,
    required bool isDriverHeadingToUser,
  }) {
    return isTripActive && isBookingConfirmed && isDriverHeadingToUser;
  }

  // ====================================================================
  // Guard Helpers
  // ====================================================================

  /// هل هذه حالة نهائية أو غير صالحة لإظهار التتبع الحي نحو الراكب؟
  ///
  /// نستخدمها كـ guard خفيف فقط.
  /// الفكرة هنا:
  /// - إذا كان الحجز ملغيًا أو مكتملًا أو دخل مرحلة إنزال
  ///   فلا معنى لاعتباره "السائق متجه إليّ الآن" في pickup tracking.
  static bool _isBookingExcludedFromPickupTracking(UserBookingModel booking) {
    if (booking.status == BookingStatus.cancelled) return true;

    switch (booking.rideStatus) {
      case RideStatus.boarded:
      case RideStatus.dropoffInProgress:
      case RideStatus.completed:
      case RideStatus.cancelled:
        return true;

      case RideStatus.waiting:
      case RideStatus.driverOnTheWay:
      case RideStatus.arrived:
      case RideStatus.unknown:
        return false;
    }
  }

  // ====================================================================
  // هل السائق متجه لهذا الراكب الآن؟
  // ====================================================================

  static bool isDriverHeadingToUser({
    required UserTripModel? trip,
    required UserBookingModel? booking,
    required String? userId,
  }) {
    if (trip == null || booking == null || userId == null) return false;

    // لا نعتبر dropoff كتتبع pickup للراكب.
    if (trip.routePhase == 'dropoff') return false;

    // إذا الحجز غير مؤكد/ملغي لا نسمح بالتتبع الحي.
    if (booking.status != BookingStatus.confirmed) return false;

    // استبعاد الحالات النهائية أو غير المناسبة للالتقاط الحي.
    if (_isBookingExcludedFromPickupTracking(booking)) return false;

    // المصدر الأساسي للحقيقة هنا هو trip:
    // إذا كان هذا الراكب هو الهدف الحالي للرحلة في pickup
    // نعتبر السائق متجهًا إليه الآن.
    //
    // تعمدنا عدم اشتراط:
    // - booking.isCurrentTarget
    // - booking.canTrackLive
    // - booking.rideStatus == driverOnTheWay
    //
    // لأن هذه الحقول قد تتأخر لحظيًا في المزامنة مقارنةً بـ trip،
    // وكان هذا سببًا رئيسيًا في اختفاء الخريطة أو ETA رغم صحة الرحلة.
    if (trip.currentTargetPassengerId != userId) return false;

    // احتياط إضافي:
    // وجود target passenger فقط يكفي عادة، لكن لو لم يكن هناك
    // currentTargetStopId إطلاقًا فالأفضل اعتبار الحالة غير جاهزة.
    final targetStopId = trip.currentTargetStopId ?? '';
    if (targetStopId.isEmpty) return false;

    return true;
  }

  // ====================================================================
  // Privacy / Before-After Helpers
  // ====================================================================

  /// هل السائق الآن في pickup ويأخذ ركابًا قبل هذا الراكب؟
  ///
  /// عند هذه الحالة:
  /// - لا تظهر الخريطة
  /// - لكن يمكن إظهار ETA تقريبي لوصوله لهذا الراكب
  ///
  /// هذا خاص بالعرض فقط ولا يغير workflow الرحلة.
  static bool isDriverPickingOthersBeforeUser({
    required UserTripModel? trip,
    required UserBookingModel? booking,
    required TripStopModel? pickupStop,
    required TripStopModel? currentTargetStop,
    required bool isDriverHeadingToUser,
  }) {
    if (trip?.routePhase != 'pickup') return false;
    if (booking == null) return false;
    if (pickupStop == null || currentTargetStop == null) return false;

    // هذا المنطق خاص بحالة الانتظار قبل الصعود.
    if (booking.rideStatus != RideStatus.waiting &&
        booking.rideStatus != RideStatus.driverOnTheWay &&
        booking.rideStatus != RideStatus.arrived &&
        booking.rideStatus != RideStatus.unknown) {
      return false;
    }

    // إذا السائق أصلًا متجه إليّ الآن، فليست حالة "قبلي".
    if (isDriverHeadingToUser) return false;

    return currentTargetStop.sequence < pickupStop.sequence;
  }

  /// هل السائق في pickup لكنه ليس متجهًا لهذا الراكب الآن
  /// والهدف الحالي متأخر عنه في الترتيب؟
  ///
  /// عند هذه الحالة:
  /// - لا تظهر الخريطة
  /// - لا يظهر ETA
  /// - تظهر فقط رسالة: السائق يلتقط ركابًا آخرين
  ///
  /// هذا خاص بالعرض فقط.
  static bool isDriverPickingOthersAfterUser({
    required UserTripModel? trip,
    required UserBookingModel? booking,
    required TripStopModel? pickupStop,
    required TripStopModel? currentTargetStop,
    required bool isDriverHeadingToUser,
  }) {
    if (trip?.routePhase != 'pickup') return false;
    if (booking == null) return false;
    if (pickupStop == null || currentTargetStop == null) return false;

    if (booking.rideStatus != RideStatus.waiting &&
        booking.rideStatus != RideStatus.driverOnTheWay &&
        booking.rideStatus != RideStatus.arrived &&
        booking.rideStatus != RideStatus.unknown) {
      return false;
    }

    if (isDriverHeadingToUser) return false;

    return currentTargetStop.sequence > pickupStop.sequence;
  }
}