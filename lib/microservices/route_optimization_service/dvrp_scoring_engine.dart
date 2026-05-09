/*
======================================================================
اسم الملف:
dvrp_scoring_engine.dart

الطبقة:
Microservices / Route Optimization Service

الاختصار:
DVRP = Dynamic Vehicle Routing Problem

الهدف من الملف:
حساب score ذكي لكل stop حتى نستطيع ترتيب التوقفات
بطريقة تراعي:
- ETA
- سلوك الراكب
- المرحلة الحالية
- القرب المكاني المحلي
- منع القفز إلى نقاط بعيدة جدًا

مهم جدًا:
هذا الملف لا يحسب ETA بنفسه.
بل يعتمد على نواتج ETA Engine:
- driveSeconds
- dwellSeconds
- biasSeconds

ثم يضيف فوقها منطق اتخاذ القرار.

التحسين الجديد في هذه النسخة:
- Neighborhood / Area Awareness
- Spatial Outlier Penalty
- Local Cluster Preference

ماذا لا يفعل هذا الملف؟
- لا يقرأ من Firestore
- لا يرسم خرائط
- لا يرتب القائمة النهائية
======================================================================
*/

/// ====================================================================
/// نموذج النتيجة المفصلة للـ score
///
/// الهدف:
/// إرجاع تفسير كامل لقرار DVRP، وليس فقط رقم نهائي.
///
/// هذا يفيدنا في:
/// - شرح القرار في صفحة السائق
/// - التقرير
/// - العرض النهائي
/// - Explainable AI
///
/// الحقول:
/// - finalScore: الدرجة النهائية
/// - serviceCost: الكلفة الأساسية القادمة من ETA
/// - noShowPenalty: عقوبة الغياب
/// - cancelPenalty: عقوبة الإلغاء
/// - riskPenalty: عقوبة المخاطر
/// - phasePenalty: عقوبة اختلاف المرحلة
/// - distancePenalty: عقوبة البعد مقارنة بأقرب stop
/// - clusterPenalty: عقوبة الخروج عن النطاق المحلي
/// - readinessBonus: خصم إذا كان الراكب موثوقًا
/// ====================================================================
class DvrpScoreBreakdown {
  final double finalScore;
  final double serviceCost;
  final double noShowPenalty;
  final double cancelPenalty;
  final double riskPenalty;
  final double phasePenalty;
  final double distancePenalty;
  final double clusterPenalty;
  final double readinessBonus;

  const DvrpScoreBreakdown({
    required this.finalScore,
    required this.serviceCost,
    required this.noShowPenalty,
    required this.cancelPenalty,
    required this.riskPenalty,
    required this.phasePenalty,
    required this.distancePenalty,
    required this.clusterPenalty,
    required this.readinessBonus,
  });
}

/// ====================================================================
/// محرك تقييم التوقفات DVRP
///
/// الهدف:
/// حساب درجة كل stop بالاعتماد على:
/// 1- الزمن القادم من ETA
/// 2- سلوك الراكب
/// 3- منطق المرحلة
/// 4- القرب المحلي وعدم القفز بين الأحياء
///
/// القاعدة:
/// كلما كانت الدرجة أقل → كانت stop أفضل.
/// ====================================================================
class DvrpScoringEngine {
  /*
  ======================================================================
  الدالة: calculateStopScoreBreakdown

  الهدف:
  حساب breakdown كامل لدرجة stop واحدة.

  Input:
  - driveSeconds:
    زمن القيادة من موقع السائق الحالي إلى stop
    وهو قادم من ETA Engine

  - dwellSeconds:
    وقت الخدمة أو التوقف عند stop
    مثل وقت صعود الراكب

  - biasSeconds:
    تصحيح تاريخي مبني على سلوك سابق

  - noShowCount:
    عدد مرات غياب الراكب

  - cancelCount:
    عدد مرات إلغاء الراكب

  - riskScore:
    درجة المخاطرة العامة للراكب
    مثال:
    0.0 = منخفض جدًا
    1.0 = مرتفع

  - phase:
    المرحلة الحالية للرحلة
    pickup أو dropoff

  - stopType:
    نوع stop
    pickup أو dropoff

  - nearestDriveSeconds:
    أقل زمن قيادة بين جميع stops المرشحة

  - localClusterDriveThresholdSeconds:
    الحد الزمني الذي نعتبر ما تحته "ضمن النطاق المحلي"
    مثال:
    240 ثانية = 4 دقائق تقريبًا

  Output:
  - DvrpScoreBreakdown

  ماذا تفعل الدالة؟
  1- تبني serviceCost من ETA
  2- تضيف عقوبات السلوك
  3- تضيف phase penalty إذا stop لا تطابق المرحلة
  4- تضيف distance penalty إذا stop أبعد كثيرًا من الأقرب
  5- تضيف cluster penalty إذا stop خارج النطاق المحلي
  6- تعطي readiness bonus إذا الراكب موثوق
  ======================================================================
  */
  DvrpScoreBreakdown calculateStopScoreBreakdown({
    required int driveSeconds,
    required int dwellSeconds,
    required int biasSeconds,
    required int noShowCount,
    required int cancelCount,
    required double riskScore,
    required String phase,
    required String stopType,
    required int nearestDriveSeconds,
    required int localClusterDriveThresholdSeconds,
  }) {
    /*
    ==============================================================
    1) SERVICE COST
    ==============================================================

    الكلفة الأساسية القادمة من ETA Engine:
    - زمن القيادة
    - زمن التوقف
    - التصحيح التاريخي
    */
    final double serviceCost =
        (driveSeconds + dwellSeconds + biasSeconds).toDouble();

    /*
    ==============================================================
    2) NO SHOW PENALTY
    ==============================================================

    عقوبة للراكب الذي يغيب كثيرًا.
    */
    final double noShowPenalty = noShowCount * 30.0;

    /*
    ==============================================================
    3) CANCEL PENALTY
    ==============================================================

    عقوبة للراكب الذي يلغي كثيرًا.
    */
    final double cancelPenalty = cancelCount * 20.0;

    /*
    ==============================================================
    4) RISK PENALTY
    ==============================================================

    عقوبة عامة مبنية على riskScore.
    */
    final double riskPenalty = riskScore * 40.0;

    /*
    ==============================================================
    5) PHASE PENALTY
    ==============================================================

    إذا كانت الرحلة في pickup
    وstop الحالية dropoff
    نضيف عقوبة كبيرة لمنع الاختيار غير المنطقي.
    */
    double phasePenalty = 0.0;

    if (phase != stopType) {
      phasePenalty = 300.0;
    }

    /*
    ==============================================================
    6) DISTANCE PENALTY
    ==============================================================

    هذه العقوبة تعالج الفرق الكبير بين هذه stop
    وبين أقرب stop زمنيًا.

    مثال:
    أقرب stop = 60 ثانية
    هذه stop = 220 ثانية
    الفرق = 160 ثانية
    إذن هذه stop أبعد بشكل ملحوظ.
    */
    final int distanceDifference = driveSeconds - nearestDriveSeconds;

    double distancePenalty = 0.0;

    // [تعديل] خُفِّض حد التفعيل من 120 إلى 60 ثانية
    // لأن فرق 60 ث كافٍ ليُعدّ بُعداً ملموساً في بيئة حضرية.
    // رُفع المعامل من 1.5 إلى 2.5 لضمان أن هذه العقوبة
    // تتجاوز readinessBonus وتمنع اختيار محطة بعيدة أولاً.
    if (distanceDifference > 60) {
      distancePenalty = distanceDifference * 2.5;
    }

    /*
    ==============================================================
    7) CLUSTER PENALTY
    ==============================================================

    هذه العقوبة الجديدة تمنع القفز بين الأحياء أو المناطق البعيدة.

    الفكرة:
    إذا كانت stop خارج "النطاق المحلي" حول السائق الحالي،
    نضيف عقوبة إضافية فوق distancePenalty.

    localClusterDriveThresholdSeconds:
    هو الحد الذي نعتبر ما تحته قريبًا ومنطقيًا.

    مثال:
    إذا كان threshold = 240 ثانية
    وأحد التوقفات driveSeconds = 420
    إذن هذه stop خارج النطاق المحلي.
    */
    double clusterPenalty = 0.0;

    if (driveSeconds > localClusterDriveThresholdSeconds) {
      final int clusterOutlierSeconds =
          driveSeconds - localClusterDriveThresholdSeconds;

      // [تعديل] رُفع المعامل من 1.2 إلى 2.0
      // لجعل العقوبة أكثر تأثيراً على المحطات
      // الخارجة عن النطاق المحلي للسائق.
      clusterPenalty = clusterOutlierSeconds * 2.0;
    }

    /*
    ==============================================================
    8) READINESS BONUS
    ==============================================================

    خصم من الدرجة إذا كان الراكب:
    - لا يغيب
    - لا يلغي
    - risk منخفضة

    readinessBonus يقلل finalScore
    وبالتالي يعطي أولوية لهذه stop.
    */
    double readinessBonus = 0.0;

    if (noShowCount == 0 && cancelCount == 0 && riskScore < 0.3) {
      // [تعديل] المكافأة الكاملة (-40) تُمنح فقط إذا كانت المحطة
      // ضمن 90 ثانية من أقرب محطة.
      // إذا كانت المحطة أبعد من ذلك يُخفَّض الخصم إلى 15 ثانية
      // حتى لا يتمكن راكب موثوق بعيد من تجاوز راكب أقرب منه.
      final int proximityDiff = driveSeconds - nearestDriveSeconds;

      // [FIX] إذا كانت المحطة خارج النطاق المحلي بالكامل (فوق الحد)،
      // نُلغي المكافأة كلياً. Cluster-First يمنع هذه المحطة من أن
      // تكون Stop 1 أصلاً، لكن هذه طبقة أمان إضافية على مستوى الـ score.
      if (proximityDiff > localClusterDriveThresholdSeconds) {
        readinessBonus = 0.0;
      } else {
        readinessBonus = proximityDiff <= 90 ? 40.0 : 15.0;
      }
    }

    /*
    ==============================================================
    FINAL SCORE
    ==============================================================

    score الأقل = الأفضل
    */
    final double finalScore =
        serviceCost +
        noShowPenalty +
        cancelPenalty +
        riskPenalty +
        phasePenalty +
        distancePenalty +
        clusterPenalty -
        readinessBonus;

    return DvrpScoreBreakdown(
      finalScore: finalScore,
      serviceCost: serviceCost,
      noShowPenalty: noShowPenalty,
      cancelPenalty: cancelPenalty,
      riskPenalty: riskPenalty,
      phasePenalty: phasePenalty,
      distancePenalty: distancePenalty,
      clusterPenalty: clusterPenalty,
      readinessBonus: readinessBonus,
    );
  }

  /*
  ======================================================================
  الدالة: calculateStopScore

  الهدف:
  إرجاع الرقم النهائي فقط إذا لم نحتج breakdown كامل.

  Input:
  نفس مدخلات calculateStopScoreBreakdown

  Output:
  - double finalScore
  ======================================================================
  */
  double calculateStopScore({
    required int driveSeconds,
    required int dwellSeconds,
    required int biasSeconds,
    required int noShowCount,
    required int cancelCount,
    required double riskScore,
    required String phase,
    required String stopType,
    required int nearestDriveSeconds,
    required int localClusterDriveThresholdSeconds,
  }) {
    final result = calculateStopScoreBreakdown(
      driveSeconds: driveSeconds,
      dwellSeconds: dwellSeconds,
      biasSeconds: biasSeconds,
      noShowCount: noShowCount,
      cancelCount: cancelCount,
      riskScore: riskScore,
      phase: phase,
      stopType: stopType,
      nearestDriveSeconds: nearestDriveSeconds,
      localClusterDriveThresholdSeconds:
          localClusterDriveThresholdSeconds,
    );

    return result.finalScore;
  }
}