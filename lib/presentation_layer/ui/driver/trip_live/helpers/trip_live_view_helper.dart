// =============================================================
// الملف: trip_live_view_helper.dart
// الطبقة: Presentation Layer / Driver / trip_live / helpers
//
// الهدف:
// Pure functions تحسب حالة العرض بناءً على بيانات الكنترولر.
// لا تحتوي على أي state أو ChangeNotifier.
// كل function تأخذ البيانات كـ parameters وتُعيد نتيجة.
//
// المسؤوليات:
// - فلترة محطات الالتقاط والإنزال
// - إيجاد المحطة الحالية والتالية
// - تجميع محطات الإنزال حسب الموقع
// - التحقق من اكتمال المراحل
// - تحويل labels إلى عربي
// - إيجاد حالة راكب بعينه
//
// [تعديل هذه النسخة]
// أصلحنا مشكلة بقاء الكارد السفلي على نفس الراكب بعد صعوده.
// السبب كان أن currentPickupStop كان يرجع currentStopId مباشرة
// حتى لو أصبحت حالة هذا الراكب منتهية (مثل BOARDED).
//
// الآن:
// - إذا كان currentStopId يشير إلى محطة pickup منتهية
//   فلن نرجعها كمحطة حالية
// - وسننتقل لأول محطة pickup غير منتهية
//
// [التعديل الإضافي المهم في هذه النسخة]
// أصلحنا مشكلة اختفاء زر "إنهاء الرحلة" بعد آخر محطة إنزال.
//
// السبب السابق:
// - allDropoffsDone كانت تعتمد على dropoffStopsList/stations فقط
// - وبعد إنزال آخر محطة قد تصبح القوائم المرئية فارغة
// - فتعتبر الصفحة أن الإنزال "غير مكتمل" رغم أنه اكتمل فعلياً
//
// الآن:
// - allDropoffsDone تعتمد على tripStopStates (الحقيقة التشغيلية)
// - وتتحقق فقط من ركاب الإنزال الفعليين الذين كانت
//   حالة pickup الخاصة بهم = BOARDED
//
// هذا التعديل لا يغير المنطق التشغيلي للرحلة.
// هو فقط يصحح قرار العرض النهائي في الواجهة.
// =============================================================

import 'package:flutter_weijhah_app/microservices/route_optimization_service/replanning_service.dart';
import 'package:characters/characters.dart';
import 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart'
    show TripPassengerStatuses;

abstract final class TripLiveViewHelper {
  // ============================================================
  // محطات الالتقاط المرئية الحالية
  // تعتمد على currentReplannedStops أولاً ثم optimizedStops
  // ============================================================
  static List<dynamic> pickupStops({
    required List<dynamic> currentReplannedStops,
    required List<dynamic> optimizedStops,
  }) {
    if (currentReplannedStops.isNotEmpty) {
      return currentReplannedStops.where((s) => s.stopType == 'pickup').toList();
    }

    if (optimizedStops.isNotEmpty) {
      return optimizedStops.where((s) => s.stopType == 'pickup').toList();
    }

    return [];
  }

  // ============================================================
  // محطات الإنزال المرئية الحالية
  // ============================================================
  static List<dynamic> dropoffStops({
    required List<dynamic> currentDropoffStops,
  }) {
    return currentDropoffStops.where((s) => s.stopType == 'dropoff').toList();
  }

  // ============================================================
  // كل حالات الالتقاط من tripStopStates
  // هي الحقيقة التشغيلية الكاملة حتى لو فرغت القوائم المرئية
  // ============================================================
  static List<ReplanningStopState> allPickupStates({
    required List<ReplanningStopState> tripStopStates,
  }) {
    return tripStopStates.where((s) => s.stopType == 'pickup').toList();
  }

  // ============================================================
  // هل كل ركاب الالتقاط تم التعامل معهم؟
  // ============================================================
  static bool allPickupsHandled({
    required List<ReplanningStopState> tripStopStates,
  }) {
    final states = allPickupStates(tripStopStates: tripStopStates);
    if (states.isEmpty) return false;

    return states.every(
      (s) =>
          s.status == TripPassengerStatuses.boarded ||
          s.status == TripPassengerStatuses.noShow ||
          s.status == TripPassengerStatuses.cancelled,
    );
  }

  // ============================================================
  // هل الحالة منتهية؟
  // ============================================================
  static bool isDone(String status) {
    return status == TripPassengerStatuses.boarded ||
        status == TripPassengerStatuses.noShow ||
        status == TripPassengerStatuses.cancelled;
  }

  // ============================================================
  // حالة راكب بعينه من tripStopStates
  // ============================================================
  static ReplanningStopState? stateOf({
    required List<ReplanningStopState> tripStopStates,
    required String passengerId,
    String stopType = 'pickup',
  }) {
    try {
      return tripStopStates.firstWhere(
        (s) => s.passengerId == passengerId && s.stopType == stopType,
      );
    } catch (_) {
      try {
        return tripStopStates.firstWhere(
          (s) => s.passengerId == passengerId,
        );
      } catch (_) {
        return null;
      }
    }
  }

  // ============================================================
  // المحطة الحالية في مرحلة الالتقاط
  // ============================================================
  static dynamic currentPickupStop({
    required List<dynamic> pickupStopsList,
    required List<ReplanningStopState> tripStopStates,
    required String currentStopId,
  }) {
    if (pickupStopsList.isEmpty) return null;

    // نحاول أولًا استخدام currentStopId لكن فقط إذا كانت حالته
    // التشغيلية ما زالت غير منتهية.
    if (currentStopId.isNotEmpty) {
      for (final stop in pickupStopsList) {
        if (stop.stopId == currentStopId) {
          final status = stateOf(
                tripStopStates: tripStopStates,
                passengerId: stop.passengerId,
                stopType: 'pickup',
              )?.status ??
              TripPassengerStatuses.pending;

          if (!isDone(status)) {
            return stop;
          }

          // إذا كانت المحطة الحالية منتهية لا نرجعها
          // ونكمل للبحث عن أول محطة غير منتهية.
          break;
        }
      }
    }

    // fallback الصحيح:
    // أول محطة pickup لم تنتهِ بعد
    for (final stop in pickupStopsList) {
      final status = stateOf(
            tripStopStates: tripStopStates,
            passengerId: stop.passengerId,
            stopType: 'pickup',
          )?.status ??
          TripPassengerStatuses.pending;

      if (!isDone(status)) return stop;
    }

    return null;
  }

  // ============================================================
  // المحطة التالية في مرحلة الالتقاط
  // ============================================================
  static dynamic nextPickupStop({
    required List<dynamic> pickupStopsList,
    required List<ReplanningStopState> tripStopStates,
    required String currentStopId,
  }) {
    final current = currentPickupStop(
      pickupStopsList: pickupStopsList,
      tripStopStates: tripStopStates,
      currentStopId: currentStopId,
    );

    bool foundCurrent = false;

    for (final stop in pickupStopsList) {
      if (foundCurrent) {
        final status = stateOf(
              tripStopStates: tripStopStates,
              passengerId: stop.passengerId,
              stopType: 'pickup',
            )?.status ??
            TripPassengerStatuses.pending;

        if (!isDone(status)) return stop;
      }

      if (stop == current) {
        foundCurrent = true;
      }
    }

    return null;
  }

  // ============================================================
  // تجميع محطات الإنزال حسب الموقع (label)
  // كل محطة ترجع: { label, stops, isDone }
  // ============================================================
  static List<Map<String, dynamic>> groupedDropoffStations({
    required List<dynamic> dropoffStopsList,
    required List<ReplanningStopState> tripStopStates,
  }) {
    final Map<String, List<dynamic>> grouped = {};

    for (final stop in dropoffStopsList) {
      final String key = (stop.label ?? '').toString();
      grouped.putIfAbsent(key, () => []).add(stop);
    }

    return grouped.entries.map((entry) {
      final bool allDone = entry.value.every((stop) {
        final status = stateOf(
              tripStopStates: tripStopStates,
              passengerId: stop.passengerId,
              stopType: 'dropoff',
            )?.status ??
            TripPassengerStatuses.pending;

        return status == TripPassengerStatuses.droppedOff;
      });

      return {
        'label': entry.key,
        'stops': entry.value,
        'isDone': allDone,
      };
    }).toList();
  }

  // ============================================================
  // ركاب محطة الإنزال الحالية
  // ============================================================
  static List<dynamic> currentDropoffStationPassengers({
    required List<Map<String, dynamic>> stations,
    required String currentStopId,
  }) {
    if (stations.isEmpty) return [];

    if (currentStopId.isNotEmpty) {
      for (final station in stations) {
        final List<dynamic> stops = station['stops'] as List<dynamic>;
        if (stops.any((s) => s.stopId == currentStopId)) {
          return stops;
        }
      }
    }

    for (final station in stations) {
      if (station['isDone'] != true) {
        return station['stops'] as List<dynamic>;
      }
    }

    return [];
  }

  // ============================================================
  // هل اكتملت كل محطات الإنزال؟
  //
  // [التعديل المهم]
  // بدل الاعتماد على القوائم المرئية الحالية فقط، نعتمد هنا على
  // tripStopStates لأنها الحقيقة التشغيلية حتى بعد أن تفرغ
  // currentDropoffStops من الذاكرة المرئية.
  //
  // المنطق:
  // 1) نحدد الركاب الذين صعدوا فعلياً (pickup = BOARDED)
  // 2) نأخذ محطات dropoff التابعة لهم فقط
  // 3) إذا أصبحت كلها DROPPED_OFF → الإنزال مكتمل
  //
  // هذا يمنع المشكلة التي كانت تحدث بعد آخر إنزال، حيث تختفي
  // المحطات المرئية وتفشل الصفحة في إظهار زر إنهاء الرحلة.
  // ============================================================
  static bool allDropoffsDone({
    required List<ReplanningStopState> tripStopStates,
  }) {
    // نحدد أولاً الركاب الذين دخلوا الإنزال فعلياً
    final boardedPassengerIds = tripStopStates
        .where(
          (s) =>
              s.stopType == 'pickup' &&
              s.status == TripPassengerStatuses.boarded,
        )
        .map((s) => s.passengerId)
        .where((id) => id.trim().isNotEmpty)
        .toSet();

    // إذا لم يوجد أحد صعد أصلًا فلا معنى لاكتمال dropoff
    if (boardedPassengerIds.isEmpty) return false;

    // نأخذ فقط محطات الإنزال الخاصة بالركاب الذين صعدوا
    final boardedDropoffStates = tripStopStates.where(
      (s) =>
          s.stopType == 'dropoff' &&
          boardedPassengerIds.contains(s.passengerId),
    );

    // حماية إضافية: إذا لم نجد dropoff فعلية لهؤلاء نرجع false
    if (boardedDropoffStates.isEmpty) return false;

    // يعتبر الإنزال مكتملاً فقط إذا أصبحت كل هذه المحطات DROPPED_OFF
    return boardedDropoffStates.every(
      (s) => s.status == TripPassengerStatuses.droppedOff,
    );
  }

  // ============================================================
  // عدد الركاب الذين صعدوا
  // ============================================================
  static int boardedCount({
    required List<ReplanningStopState> tripStopStates,
  }) {
    return tripStopStates
        .where(
          (s) =>
              s.status == TripPassengerStatuses.boarded &&
              s.stopType == 'pickup',
        )
        .length;
  }

  // ============================================================
  // عدد الركاب الذين لم يصعدوا أو ألغوا
  // ============================================================
  static int noShowCount({
    required List<ReplanningStopState> tripStopStates,
  }) {
    return tripStopStates
        .where(
          (s) =>
              (s.status == TripPassengerStatuses.noShow ||
                  s.status == TripPassengerStatuses.cancelled) &&
              s.stopType == 'pickup',
        )
        .length;
  }

  // ============================================================
  // الحرف الأول من اسم الراكب
  // ============================================================
  static String initialFromPassenger({
    required String passengerId,
    required Map<String, String> passengerNames,
  }) {
    final name = passengerNames[passengerId]?.trim() ?? '';
    if (name.isEmpty) return '؟';
    return name.characters.first;
  }

  // ============================================================
  // الاسم الكامل للراكب
  // ============================================================
  static String passengerName({
    required String passengerId,
    required Map<String, String> passengerNames,
  }) {
    return passengerNames[passengerId]?.trim().isNotEmpty == true
        ? passengerNames[passengerId]!.trim()
        : passengerId;
  }

  // ============================================================
  // تحويل label إلى عربي مقروء
  // ============================================================
  static String arabicLabel({
    required dynamic stop,
    required List<dynamic> pickupStopsList,
    required List<dynamic> dropoffStopsList,
  }) {
    final label = (stop?.label ?? '').toString().trim();

    if (label.isNotEmpty) return label;

    final isPickup = pickupStopsList.any((s) => s.stopId == stop?.stopId);
    final isDropoff = dropoffStopsList.any((s) => s.stopId == stop?.stopId);

    if (isPickup) return 'نقطة الالتقاط';
    if (isDropoff) return 'نقطة الإنزال';

    return 'محطة';
  }
}