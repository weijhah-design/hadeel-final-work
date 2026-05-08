
/*
======================================================================
اسم الملف:
replanning_service.dart

الطبقة:
Microservices / Route Optimization Service

الهدف من الملف:
هذا الملف مسؤول عن إعادة التخطيط الديناميكي لمسار الرحلة
أثناء التشغيل، مع مراعاة الفرق بين:

1- مرحلة الالتقاط pickup
2- مرحلة الإنزال dropoff

المنطق التشغيلي الذي يطبقه الملف:

أثناء pickup:
- إذا ألغى الراكب الحجز
- أو لم يحضر عند وصول الباص إليه

فإن النظام:
- يحذف هذا الراكب من remaining pickup stops
- ويستبعده لاحقًا من dropoff route
- ثم يعيد ترتيب التوقفات المتبقية

عند انتهاء pickup:
- إذا تم التقاط جميع الركاب
فإن النظام:
- يبني dropoff route
- لكن فقط للركاب الذين حالتهم BOARDED

مهم جدًا:
هذا الملف لا يحسب ETA بنفسه.
ولا يحسب DVRP score بنفسه.

بل يعتمد على:
- RouteOptimizerService
- بيانات الحالة الحالية للرحلة
- الحدث الجديد

ماذا لا يفعل هذا الملف؟
- لا يرسم خرائط
- لا يبني Widgets
- لا يكتب مباشرة على Firestore في هذه النسخة
======================================================================
*/

import 'package:flutter_weijhah_app/microservices/route_optimization_service/route_optimizer_service.dart';
// يُصدِّر TripPassengerStatuses و TripEventTypes من المصدر الموحد
// حتى لا تحتاج ملفات السائق تغيير imports
import 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart'
    show TripPassengerStatuses, TripEventTypes;


/// ====================================================================
/// نموذج مبسط يمثل stop الحالية داخل منطق إعادة التخطيط
///
/// الهدف:
/// تمرير قائمة التوقفات الحالية إلى خدمة إعادة التخطيط
/// بشكل واضح ومنظم، بدون ربط مباشر بواجهة المستخدم.
///
/// الحقول:
/// - stopId: معرف التوقف
/// - passengerId: معرف الراكب
/// - stopType: pickup أو dropoff
/// - status: الحالة التشغيلية الحالية للتوقف / الراكب
/// ====================================================================
class ReplanningStopState {
  final String stopId;
  final String passengerId;
  final String stopType;
  final String status;

  const ReplanningStopState({
    required this.stopId,
    required this.passengerId,
    required this.stopType,
    required this.status,
  });
}

/// ====================================================================
/// نتيجة إعادة التخطيط
///
/// الهدف:
/// إعادة نتيجة واضحة بعد فحص الحدث وتنفيذ المنطق.
///
/// الحقول:
/// - shouldReplan:
///   هل يجب إعادة التخطيط؟
///
/// - nextPhase:
///   ما المرحلة التالية بعد الحدث؟
///   غالبًا تبقى pickup، أو تتحول إلى dropoff
///
/// - reason:
///   شرح نصي مختصر للقرار
///
/// - excludedPassengerIds:
///   الركاب الذين يجب استبعادهم من الخطة
///
/// - optimizedStops:
///   القائمة الجديدة المرتبة بعد إعادة التخطيط
///
/// - planVersion:
///   رقم نسخة الخطة الجديدة
/// ====================================================================
class ReplanningResult {
  final bool shouldReplan;
  final String nextPhase;
  final String reason;
  final List<String> excludedPassengerIds;
  final List<OptimizedStopResult> optimizedStops;
  final int planVersion;

  const ReplanningResult({
    required this.shouldReplan,
    required this.nextPhase,
    required this.reason,
    required this.excludedPassengerIds,
    required this.optimizedStops,
    required this.planVersion,
  });
}

/// ====================================================================
/// خدمة إعادة التخطيط الديناميكي
///
/// الهدف:
/// اتخاذ قرار إعادة التخطيط بناءً على:
/// - المرحلة الحالية
/// - الحدث الجديد
/// - حالة الركاب / التوقفات
///
/// ثم إعادة:
/// - remaining pickup route
/// أو
/// - boarded-only dropoff route
/// ====================================================================
class ReplanningService {
  /// خدمة ترتيب التوقفات الذكية
  final RouteOptimizerService _routeOptimizerService;

  /*
  ======================================================================
  المُنشئ

  الهدف:
  إنشاء الخدمة مع إمكانية حقن RouteOptimizerService أثناء الاختبار.

  Input:
  - routeOptimizerService: اختياري

  Output:
  - كائن جاهز للتعامل مع إعادة التخطيط
  ======================================================================
  */
  ReplanningService({
    RouteOptimizerService? routeOptimizerService,
  }) : _routeOptimizerService =
            routeOptimizerService ?? RouteOptimizerService();

  /*
  ======================================================================
  الدالة: computeNextPlanVersion

  الهدف:
  رفع رقم نسخة الخطة الحالية.

  Input:
  - currentPlanVersion: رقم الخطة الحالية

  Output:
  - int: رقم الخطة الجديدة
  ======================================================================
  */
  int computeNextPlanVersion({
    required int currentPlanVersion,
  }) {
    return currentPlanVersion + 1;
  }

  /*
  ======================================================================
  الدالة: shouldReplanDuringPickup

  الهدف:
  تحديد هل الحدث الحالي أثناء مرحلة pickup
  يستدعي إعادة تخطيط أم لا.

  Input:
  - eventType: نوع الحدث

  Output:
  - bool

  القاعدة:
  أثناء pickup، هذه الأحداث تستدعي إعادة التخطيط:
  - PASSENGER_CANCELLED
  - PASSENGER_NO_SHOW
  - TRAFFIC_DELAY
  ======================================================================
  */
  bool shouldReplanDuringPickup({
    required String eventType,
  }) {
    return eventType == TripEventTypes.passengerCancelled ||
        eventType == TripEventTypes.passengerNoShow ||
        eventType == TripEventTypes.trafficDelay;
  }

  /*
  ======================================================================
  الدالة: shouldGenerateDropoffPlan

  الهدف:
  تحديد هل الحدث الحالي يعني الانتقال من pickup إلى dropoff.

  Input:
  - eventType: نوع الحدث

  Output:
  - bool

  القاعدة:
  إذا ضغط السائق زر:
  ALL_PASSENGERS_PICKED_UP
  فهذا يعني:
  - انتهت pickup
  - يجب بناء dropoff route
  ======================================================================
  */
  bool shouldGenerateDropoffPlan({
    required String eventType,
  }) {
    return eventType == TripEventTypes.allPassengersPickedUp;
  }

  /*
  ======================================================================
  الدالة: collectExcludedPassengerIds

  الهدف:
  استخراج جميع الركاب الذين يجب استبعادهم من الخطة القادمة.

  من هم المستبعدون؟
  - CANCELLED
  - NO_SHOW

  Input:
  - stopStates: قائمة التوقفات الحالية

  Output:
  - List<String>: قائمة passengerIds المستبعدين
  ======================================================================
  */
  List<String> collectExcludedPassengerIds({
    required List<ReplanningStopState> stopStates,
  }) {
    final excluded = <String>{};

    for (final stop in stopStates) {
      if (stop.status == TripPassengerStatuses.cancelled ||
          stop.status == TripPassengerStatuses.noShow) {
        excluded.add(stop.passengerId);
      }
    }

    return excluded.toList();
  }

  /*
  ======================================================================
  الدالة: collectBoardedPassengerIds

  الهدف:
  استخراج الركاب الذين تم التقاطهم فعليًا
  ويجب أن يدخلوا في dropoff route.

  Input:
  - stopStates: قائمة الحالات الحالية

  Output:
  - List<String>: قائمة الركاب boarded فقط
  ======================================================================
  */
  List<String> collectBoardedPassengerIds({
    required List<ReplanningStopState> stopStates,
  }) {
    final boarded = <String>{};

    for (final stop in stopStates) {
      if (stop.status == TripPassengerStatuses.boarded) {
        boarded.add(stop.passengerId);
      }
    }

    return boarded.toList();
  }

  /*
  ======================================================================
  الدالة: filterRemainingPickupPassengerIds

  الهدف:
  تحديد الركاب الذين ما زالوا ضمن remaining pickup route.

  من يدخل هنا؟
  - PENDING
  - ARRIVED

  من لا يدخل؟
  - BOARDED
  - NO_SHOW
  - CANCELLED

  Input:
  - stopStates: قائمة الحالات الحالية

  Output:
  - List<String>: ركاب الالتقاط المتبقون
  ======================================================================
  */
  List<String> filterRemainingPickupPassengerIds({
    required List<ReplanningStopState> stopStates,
  }) {
    final remaining = <String>{};

    for (final stop in stopStates) {
      if (stop.stopType != 'pickup') continue;

      if (stop.status == TripPassengerStatuses.pending ||
          stop.status == TripPassengerStatuses.arrived) {
        remaining.add(stop.passengerId);
      }
    }

    return remaining.toList();
  }

  /*
  ======================================================================
  الدالة: replanPickupRoute

  الهدف:
  إعادة ترتيب remaining pickup stops فقط.

  Input:
  - tripId: رقم الرحلة
  - currentPlanVersion: رقم الخطة الحالية
  - stopStates: الحالات الحالية للتوقفات
  - eventType: الحدث الجديد

  Output:
  - ReplanningResult

  ماذا تفعل؟
  1- تحدد هل هذا الحدث يستدعي إعادة تخطيط أثناء pickup
  2- تستخرج excluded passengers
  3- تعيد ترتيب pickup stops
  4- لكن تستبعد من النتيجة:
     - cancelled
     - no-show
     - boarded
  ======================================================================
  */
  Future<ReplanningResult> replanPickupRoute({
    required String tripId,
    required int currentPlanVersion,
    required List<ReplanningStopState> stopStates,
    required String eventType,
  }) async {
    final bool shouldReplan = shouldReplanDuringPickup(
      eventType: eventType,
    );

    if (!shouldReplan) {
      return ReplanningResult(
        shouldReplan: false,
        nextPhase: 'pickup',
        reason: 'الحدث الحالي لا يستدعي إعادة تخطيط لمسار الالتقاط',
        excludedPassengerIds: collectExcludedPassengerIds(
          stopStates: stopStates,
        ),
        optimizedStops: const [],
        planVersion: currentPlanVersion,
      );
    }

    final excludedPassengerIds = collectExcludedPassengerIds(
      stopStates: stopStates,
    );

    final remainingPickupPassengerIds = filterRemainingPickupPassengerIds(
      stopStates: stopStates,
    );

    /// نطلب الخطة العامة لـ pickup من optimizer
    final optimized = await _routeOptimizerService.optimizeTripStops(
      tripId: tripId,
      phase: 'pickup',
    );

    /// ثم نحتفظ فقط بالركاب المتبقين فعلًا في pickup
    final filtered = optimized.where((stop) {
      return remainingPickupPassengerIds.contains(stop.passengerId) &&
          !excludedPassengerIds.contains(stop.passengerId);
    }).toList();

    return ReplanningResult(
      shouldReplan: true,
      nextPhase: 'pickup',
      reason: 'تمت إعادة تخطيط مسار الالتقاط بسبب الحدث: \$eventType',
      excludedPassengerIds: excludedPassengerIds,
      optimizedStops: filtered,
      planVersion: computeNextPlanVersion(
        currentPlanVersion: currentPlanVersion,
      ),
    );
  }

  /*
  ======================================================================
  الدالة: buildDropoffRouteFromBoardedPassengers

  الهدف:
  بناء dropoff route فقط للركاب الذين تم تسجيلهم BOARDED.

  هذه الدالة تطبق منطقك التشغيلي الصحيح:
  dropoff route لا يجب أن يبنى لكل الرحلة الأصلية،
  بل فقط للركاب الموجودين فعليًا داخل الباص.

  Input:
  - tripId: رقم الرحلة
  - currentPlanVersion: رقم الخطة الحالية
  - stopStates: حالات الركاب/التوقفات الحالية

  Output:
  - ReplanningResult

  ماذا تفعل؟
  1- تجمع boarded passengers
  2- تجمع excluded passengers
  3- تطلب dropoff plan من optimizer
  4- تحتفظ فقط بالتوقفات التي passengerId فيها ضمن boarded
  ======================================================================
  */
  Future<ReplanningResult> buildDropoffRouteFromBoardedPassengers({
    required String tripId,
    required int currentPlanVersion,
    required List<ReplanningStopState> stopStates,
  }) async {
    final excludedPassengerIds = collectExcludedPassengerIds(
      stopStates: stopStates,
    );

    final boardedPassengerIds = collectBoardedPassengerIds(
      stopStates: stopStates,
    );

    final optimizedDropoff = await _routeOptimizerService.optimizeTripStops(
      tripId: tripId,
      phase: 'dropoff',
    );

    final filteredDropoff = optimizedDropoff.where((stop) {
      return boardedPassengerIds.contains(stop.passengerId) &&
          !excludedPassengerIds.contains(stop.passengerId);
    }).toList();

    return ReplanningResult(
      shouldReplan: true,
      nextPhase: 'dropoff',
      reason: 'تم بناء مسار الإنزال للركاب الذين تم التقاطهم فقط',
      excludedPassengerIds: excludedPassengerIds,
      optimizedStops: filteredDropoff,
      planVersion: computeNextPlanVersion(
        currentPlanVersion: currentPlanVersion,
      ),
    );
  }

  /*
  ======================================================================
  الدالة: replanFromOperationalEvent

  الهدف:
  نقطة الدخول الرئيسية لخدمة إعادة التخطيط.

  هذه الدالة تفحص:
  - المرحلة الحالية
  - الحدث الجديد

  ثم تقرر:
  - هل نعيد تخطيط pickup؟
  - أم نبني dropoff route؟
  - أم لا نفعل شيئًا؟

  Input:
  - tripId: رقم الرحلة
  - currentPhase: المرحلة الحالية
  - eventType: الحدث الجديد
  - currentPlanVersion: رقم الخطة الحالية
  - stopStates: الحالة الحالية لجميع التوقفات / الركاب

  Output:
  - ReplanningResult
  ======================================================================
  */
  Future<ReplanningResult> replanFromOperationalEvent({
    required String tripId,
    required String currentPhase,
    required String eventType,
    required int currentPlanVersion,
    required List<ReplanningStopState> stopStates,
  }) async {
    /// إذا كنا في pickup وجاء حدث إلغاء أو غياب أو تأخير
    if (currentPhase == 'pickup' &&
        shouldReplanDuringPickup(eventType: eventType)) {
      return replanPickupRoute(
        tripId: tripId,
        currentPlanVersion: currentPlanVersion,
        stopStates: stopStates,
        eventType: eventType,
      );
    }

    /// إذا انتهت pickup بالكامل
    if (currentPhase == 'pickup' &&
        shouldGenerateDropoffPlan(eventType: eventType)) {
      return buildDropoffRouteFromBoardedPassengers(
        tripId: tripId,
        currentPlanVersion: currentPlanVersion,
        stopStates: stopStates,
      );
    }

    /// في هذه النسخة لا نعيد تخطيط dropoff ديناميكيًا بعد
    return ReplanningResult(
      shouldReplan: false,
      nextPhase: currentPhase,
      reason: 'لا يوجد منطق إعادة تخطيط مناسب لهذا الحدث في المرحلة الحالية',
      excludedPassengerIds: collectExcludedPassengerIds(
        stopStates: stopStates,
      ),
      optimizedStops: const [],
      planVersion: currentPlanVersion,
    );
  }
}