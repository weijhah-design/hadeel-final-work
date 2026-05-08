/*
======================================================================
اسم الملف: map_display_state.dart

المسار:
lib/presentation_layer/ui/user/trip_live/helpers/map_display_state.dart

الطبقة:
Presentation Layer / User / Trip Live / Helpers

الهدف:
فصل منطق القرار الخاص بحالة عرض الخريطة في صفحة الرحلة الحية
عن بقية منطق الصفحة.

المسؤوليات:
──────────────────────────────
1. تعريف الحالات الممكنة لعرض الخريطة (MapDisplayState)
2. حساب الحالة الصحيحة من بيانات الكنترولر (MapDisplayResolver)

ما لا يفعله هذا الملف:
──────────────────────────────
- لا يعرض أي UI
- لا يتحكم في ألوان الخريطة أو الـ markers
- لا يحسب ETA أو منطق الرحلة العام
- لا يعدّل أي حالة (pure read-only logic)

الاستخدام:
──────────────────────────────
  final mapState = MapDisplayResolver.resolve(ctrl);
  switch (mapState) {
    case MapDisplayState.trackingVisible:        // تتبع مباشر نظيف
    case MapDisplayState.blockedWithOverlay:     // overlay رمادي + بطاقة
    case MapDisplayState.dropoffRouteVisible:    // مرحلة الإنزال، خريطة كاملة
  }
======================================================================
*/

import 'package:flutter_weijhah_app/presentation_layer/ui/user/controllers/user_live_trip_controller.dart';

// ======================================================================
// MapDisplayState — الحالات الممكنة لعرض الخريطة
// ======================================================================

/// يصف بدقة ما يجب أن تعرضه الخريطة في أي لحظة من لحظات الرحلة.
enum MapDisplayState {

  /// السائق متجه فعلياً لهذا الراكب.
  ///
  /// - الخريطة طبيعية بالكامل
  /// - يظهر مسار التتبع الحي
  /// - لا overlay، لا بطاقة
  trackingVisible,

  /// التتبع غير متاح حالياً لهذا الراكب.
  ///
  /// يحدث في:
  /// - قبل أن يتجه السائق لهذا الراكب
  /// - بعد صعود هذا الراكب والسائق يتجه لراكب آخر
  /// - الرحلة ملغاة أو منتهية
  ///
  /// - الخريطة موجودة في الخلفية بشكلها الطبيعي
  /// - فوقها overlay رمادي شفاف
  /// - فوقه بطاقة توضيحية
  /// - لا يظهر مسار التتبع
  blockedWithOverlay,

  /// الرحلة في مرحلة الإنزال (dropoff).
  ///
  /// - الخريطة طبيعية بالكامل بدون أي حجب
  /// - يظهر المسار الكامل للرحلة
  /// - لا overlay، لا بطاقة
  dropoffRouteVisible,
}

// ======================================================================
// MapDisplayResolver — محلّل حالة الخريطة
//
// دالة واحدة تستقبل الكنترولر وتُعيد الحالة الصحيحة.
// المنطق مركزي هنا ولا يتكرر في أي مكان آخر.
// ======================================================================
abstract final class MapDisplayResolver {

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: resolve
  //
  // ترتيب الأولوية:
  // 1. dropoff phase       → dropoffRouteVisible  (دائماً، بغض النظر عن أي شيء)
  // 2. السائق متجه للراكب → trackingVisible
  // 3. كل حالة أخرى       → blockedWithOverlay
  // ──────────────────────────────────────────────────────────────────────
  static MapDisplayState resolve(UserLiveTripController ctrl) {

    // ── القرار 1: مرحلة الإنزال ─────────────────────────────────────────
    // في dropoff: لا حجب نهائياً بغض النظر عن أي حالة أخرى.
    if (ctrl.trip?.routePhase == 'dropoff') {
      return MapDisplayState.dropoffRouteVisible;
    }

    // ── القرار 2: السائق متجه فعلياً لهذا الراكب ──────────────────────
    // showLiveMap يُعيد true فقط عندما:
    //   - الرحلة نشطة
    //   - الحجز مؤكد
    //   - السائق هدفه الحالي هذا الراكب تحديداً
    if (ctrl.showLiveMap) {
      return MapDisplayState.trackingVisible;
    }

    // ── القرار 3: كل الحالات الأخرى ─────────────────────────────────────
    // تشمل:
    //   - السائق لم يصل بعد / يتجه لراكب آخر
    //   - الراكب صعد والسائق يجمع بقية الركاب
    //   - الحجز ملغي
    //   - الرحلة انتهت
    return MapDisplayState.blockedWithOverlay;
  }

  // ──────────────────────────────────────────────────────────────────────
  // Helpers — أسئلة مشتقة من الحالة
  //
  // تُستخدم داخل الصفحة وداخل TrackingOverlayPresenter
  // لتجنب if/else المتكررة.
  // ──────────────────────────────────────────────────────────────────────

  /// هل يجب إظهار مسار التتبع الحي؟
  static bool showTracking(MapDisplayState state) =>
      state == MapDisplayState.trackingVisible;

  /// هل يجب إظهار الـ overlay الرمادي والبطاقة؟
  static bool showOverlay(MapDisplayState state) =>
      state == MapDisplayState.blockedWithOverlay;

  /// هل الخريطة مفتوحة بالكامل بدون أي حجب؟
  static bool isMapFullyVisible(MapDisplayState state) =>
      state == MapDisplayState.trackingVisible ||
      state == MapDisplayState.dropoffRouteVisible;
}