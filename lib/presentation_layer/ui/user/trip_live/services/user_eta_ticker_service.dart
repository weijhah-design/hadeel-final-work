/*
======================================================================
اسم الملف: user_eta_ticker_service.dart

المسار المقترح:
lib/presentation_layer/ui/user/trip_live/services/user_eta_ticker_service.dart

الطبقة:
Presentation Layer / User / Trip Live / Services

الهدف من الملف:
عزل منطق ETA countdown الخاص بالراكب في خدمة مستقلة.

الفلسفة:
Firestore لا يُرسل تحديثاً كل ثانية (مكلف جداً).
لكننا نريد أن يرى الراكب الوقت يمشي بسلاسة.
الحل:
1. نتلقى ETA من Firestore كلما وصل تحديث
2. نخزنه محلياً في _remainingEtaSeconds
3. نُنقصه ثانية بثانية محلياً بين كل تحديثين

لماذا هنا وليس في DriverTripLiveController؟
السائق لا يحتاج هذا المنطق — هو لا يرى "متى يصل الباص إليه".
هذا منظور خاص بالراكب يتعلق بسؤال:
"كم دقيقة حتى يصل الباص إليّ؟"

المستخدم:
UserLiveTripController فقط
======================================================================
*/

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_weijhah_app/data/models/user_live_trip_models.dart';

class UserEtaTickerService extends ChangeNotifier {

  // ──────────────────────────────────────────────────────────────────────
  // المتغيرات الداخلية
  // ──────────────────────────────────────────────────────────────────────

  /// عدد الثواني المتبقية الحالية (يُنقص ثانية بثانية محلياً)
  int _remainingEtaSeconds = 0;

  /// آخر وقت تحديث موقع السائق — نتوقف عن التناقص إذا توقف الباص
  DateTime? _lastDriverLocationUpdate;

  /// الحد الأقصى للتوقف — إذا لم يتحرك الباص أكثر من هذا → نجمّد ETA
  static const Duration _maxStaleLocationAge = Duration(seconds: 45);

  /// آخر قيمة ETA وصلت من Firestore
  /// نحتفظ بها لمقارنة القيمة الجديدة بها:
  /// - لو تغيرت → حدّث _remainingEtaSeconds وأعد الضبط
  /// - لو نفس القيمة → تجاهل (العداد يعمل بشكل طبيعي)
  int _lastSyncedEtaSeconds = 0;

  /// المؤقت الذي يُشغّل كل ثانية لتقليص ETA بمقدار 1
  Timer? _etaTicker;

  // ──────────────────────────────────────────────────────────────────────
  // Getters العامة — يقرأها الكنترولر ويمررها للواجهة
  // ──────────────────────────────────────────────────────────────────────

  /// ETA الحالي بالثواني (لا يذهب للسالب)
  int get displayedEtaSeconds {
    return _remainingEtaSeconds < 0 ? 0 : _remainingEtaSeconds;
  }

  /// ETA محوّلاً من ثوانٍ إلى دقائق
  /// .ceil() = تقريب للأعلى (301 ثانية = 6 دقائق وليس 5)
  int get displayedEtaMinutes {
    if (displayedEtaSeconds <= 0) return 0;
    return (displayedEtaSeconds / 60).ceil();
  }

  /// النص الجاهز للعرض في الواجهة — أسلوب "حوالي X دقيقة"
  ///
  /// لماذا "حوالي" وليس رقم دقيق؟
  /// ETA من Google Directions + dwell + bias ليس دقيقاً 100%،
  /// والباص قد يتوقف عند إشارات أو زحام.
  /// إظهار "حوالي ٨ دقائق" أصدق من "٧:٤٣" الذي يوهم بدقة غير موجودة.
  ///
  /// النطاقات:
  ///   0           → 'جاري الحساب'
  ///   1 دقيقة     → 'أقل من دقيقتين'
  ///   2-4 دقائق   → 'حوالي X دقائق'
  ///   5-10 دقائق  → 'حوالي X دقائق'
  ///   11-20       → 'حوالي X دقيقة' (مقرّب لأقرب 5)
  ///   أكثر من 20  → 'حوالي X دقيقة' (مقرّب لأقرب 5)
  String get displayedEtaText {
    if (displayedEtaSeconds <= 0) return 'جاري الحساب';

    final minutes = (displayedEtaSeconds / 60).ceil();

    if (minutes <= 1) return 'أقل من دقيقتين';
    if (minutes <= 4) return 'حوالي $minutes دقائق';

    // تقريب لأقرب 5 دقائق لإخفاء وهم الدقة
    final rounded = (minutes / 5).round() * 5;
    final display = rounded < 5 ? 5 : rounded;

    if (display <= 10) return 'حوالي $display دقائق';
    return 'حوالي $display دقيقة';
  }

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: start
  //
  // الهدف:
  // تشغيل مؤقت ETA الذي يُنقص ثانية بثانية.
  // تُستدعى من الكنترولر عند بدء initialize().
  // ──────────────────────────────────────────────────────────────────────
  void start() {
    _stop(); // أوقف القديم أولاً لو كان شغّالاً

    _etaTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remainingEtaSeconds <= 0) return;

      // ── تحقق: هل الباص يتحرك فعلاً؟ ──────────────────────────────
      // لو لم يصل أي تحديث موقع بعد → جمّد (لا نعرف إن كان الباص يتحرك)
      // لو وصل تحديث لكن منذ أكثر من _maxStaleLocationAge → جمّد
      if (_lastDriverLocationUpdate == null) return;
      final age = DateTime.now().difference(_lastDriverLocationUpdate!);
      if (age > _maxStaleLocationAge) return; // الباص واقف → جمّد

      _remainingEtaSeconds--;
      notifyListeners();
    });
  }

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: updateDriverLocationTime
  //
  // تُستدعى من الكنترولر عند كل تحديث يصل من stream الرحلة.
  // نستخرج lastLocationUpdatedAt من trip ونحفظه هنا.
  // ──────────────────────────────────────────────────────────────────────
  void updateDriverLocationTime(DateTime? updatedAt) {
    if (updatedAt == null) return;
    // تجاهل إذا القيمة الجديدة أقدم من المحفوظة
    if (_lastDriverLocationUpdate != null &&
        updatedAt.isBefore(_lastDriverLocationUpdate!)) return;
    _lastDriverLocationUpdate = updatedAt;
  }

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: syncFromTrip
  //
  // الهدف:
  // مزامنة قيمة ETA بالبيانات الجديدة القادمة من Firestore.
  // تُستدعى في كل مرة يصل فيها تحديث على Stream الرحلة.
  //
  // منطق الأولوية:
  // ─────────────────
  // الحالة 1: dropoff phase أو الراكب صعد
  //   → نقرأ livePassengerEtas[userId] حيث stopType='dropoff'
  //   ETA الوجهة — لا معنى لـ pickup ETA بعد الصعود
  //
  // الحالة 2: الراكب هو الهدف الحالي
  //   → نقرأ userLiveView.etaSeconds (الأدق والأحدث)
  //   يُحدَّث مع كل تحديث GPS للسائق
  //
  // الحالة 3: الراكب ينتظر (ليس الهدف)
  //   → نقرأ livePassengerEtas[userId] حيث stopType='pickup' (تراكمي)
  //   السائق سيتوقف عند محطات قبله — ETA مباشر سيكون أقل من الحقيقي
  //
  // قاعدة منع القفزة للأعلى:
  //   إذا كانت القيمة الجديدة أكبر من العداد المحلي → لا نُعيد الضبط
  //   نتركه يكمل تناقصه الطبيعي حتى تأتي قيمة أصغر أو مساوية
  //   هذا يمنع القفزة عند التحول من cumulative إلى direct ETA
  // ──────────────────────────────────────────────────────────────────────
  void syncFromTrip({
    required UserTripModel? trip,
    required String? userId,
    required bool isCurrentTarget,
    required RideStatus? rideStatus,
    required String? routePhase,
  }) {
    if (trip == null || userId == null) return;

    int newEtaSeconds = 0;

    final isBoarded      = rideStatus == RideStatus.boarded ||
                           rideStatus == RideStatus.dropoffInProgress;
    final isDropoffPhase = routePhase == 'dropoff';

    // ── حالة 1: بعد الصعود أو في dropoff → ETA الوجهة ───────────────
    if (isBoarded || isDropoffPhase) {
      final etaModel = trip.livePassengerEtas[userId];
      if (etaModel != null && etaModel.stopType == 'dropoff') {
        newEtaSeconds = etaModel.etaSeconds;
      }
      if (newEtaSeconds > 0) _applyIfChanged(newEtaSeconds);
      return;
    }

    // ── حالة 2: الراكب هو الهدف الحالي → ETA مباشر وحي ─────────────
    if (isCurrentTarget &&
        trip.userLiveView != null &&
        trip.userLiveView!.targetPassengerId == userId) {
      newEtaSeconds = trip.userLiveView!.etaSeconds;
      _applyIfChanged(newEtaSeconds);
      return;
    }

    // ── حالة 3: الراكب ينتظر → ETA تراكمي (pickup) ──────────────────
    final etaModel = trip.livePassengerEtas[userId];
    if (etaModel != null && etaModel.stopType == 'pickup') {
      newEtaSeconds = etaModel.etaSeconds;
    }

    _applyIfChanged(newEtaSeconds);
  }

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: _applyIfChanged (private)
  //
  // تطبق قيمة ETA جديدة مع حمايتين:
  //
  // 1. تجاهل القيمة إذا كانت نفس آخر قيمة مزامنة
  //    → العداد يعمل بشكل طبيعي بين التحديثات
  //
  // 2. تجاهل القيمة إذا كانت أكبر من العداد المحلي الحالي
  //    → منع القفزة للأعلى عند التحول من cumulative إلى direct ETA
  //    مثال: العداد عند 280s، القيمة الجديدة 480s → نتجاهلها
  //    نتركه يتناقص حتى تأتي قيمة أصغر منطقية
  // ──────────────────────────────────────────────────────────────────────
  void _applyIfChanged(int newEtaSeconds) {
    if (newEtaSeconds <= 0) return;

    // منع القفزة للأعلى
    if (_remainingEtaSeconds > 0 && newEtaSeconds > _remainingEtaSeconds) {
      _lastSyncedEtaSeconds = newEtaSeconds; // حفظ كمرجع فقط
      return;
    }

    if (newEtaSeconds != _lastSyncedEtaSeconds) {
      _lastSyncedEtaSeconds = newEtaSeconds;
      _remainingEtaSeconds  = newEtaSeconds;
      notifyListeners();
    }
  }

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: _stop (private)
  //
  // الهدف:
  // إيقاف المؤقت المحلي. تُستدعى قبل إعادة التشغيل أو عند dispose.
  // ──────────────────────────────────────────────────────────────────────
  void _stop() {
    _etaTicker?.cancel();
    _etaTicker = null;
  }

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: reset
  //
  // الهدف:
  // إعادة ضبط العداد لـ 0. مفيدة عند تغيير الرحلة.
  // ──────────────────────────────────────────────────────────────────────
  void reset() {
    _remainingEtaSeconds      = 0;
    _lastSyncedEtaSeconds     = 0;
    _lastDriverLocationUpdate = null;
    notifyListeners();
  }

  // ──────────────────────────────────────────────────────────────────────
  // @override dispose
  //
  // مهم: يوقف المؤقت قبل تنظيف ChangeNotifier
  // ──────────────────────────────────────────────────────────────────────
  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}