/*
========================================================
اسم الملف: eta_service.dart
المسار: lib/microservices/eta_service/eta_service.dart

الهدف من الملف:
خدمة ETA المركزية والموحدة في نظام Weijhah.

فلسفة ETA في Weijhah — اقرأ هذا أولاً:
──────────────────────────────────────────────────────
ETA في Weijhah ليس مجرد "زمن Google Directions".

Google يُعطيك زمن القيادة الخام (raw drive time) من نقطة A إلى B.
لكن الزمن الحقيقي يتأثر بعوامل أخرى:

  1. dwell time = الوقت الذي يستغرقه الراكب للصعود أو النزول.
     هذا الوقت يختلف من شخص لآخر ومن موقف لآخر.
     مثلاً: شخص عجوز يحتاج وقتاً أطول للصعود.

  2. historical bias = التأخير التاريخي المعتاد لهذا الراكب.
     مبني على سلوكه في رحلات سابقة.
     مثلاً: راكب معتاد يتأخر 2 دقيقة عن موعده في نقطة الالتقاط.

  3. cumulative stops = في Weijhah، السائق يلتقط ركاباً متعددين.
     ETA الراكب الثاني يشمل وقت التوقف عند الراكب الأول قبله.
     هذا هو الفرق الجوهري بين "direct ETA" و"cumulative ETA".

  4. phase awareness = ETA يتغير معناه حسب مرحلة الرحلة.
     قبل صعود الراكب: نحسب متى يصل السائق إليه (Pickup ETA).
     بعد صعوده:       نحسب متى يصل إلى وجهته (Destination ETA).
     في dropoff:       نحسب بناءً على ترتيبه في الإنزال.

──────────────────────────────────────────────────────
لماذا ETA السائق وETA الراكب مختلفان؟
──────────────────────────────────────────────────────
السائق يحتاج: كم دقيقة حتى أصل إلى المحطة التالية؟
              هذا دائماً direct ETA للمحطة أمامه.

الراكب يحتاج شيئاً مختلفاً حسب وضعه:
  - إذا لم يصعد بعد: متى سيصل السائق إليه؟ (قد يكون محطات بعيدة)
  - إذا صعد: متى سيصل إلى وجهته؟ (يشمل بقية الركاب قبله)

──────────────────────────────────────────────────────
متى نستخدم biasSeconds ومتى نتجاهله؟
──────────────────────────────────────────────────────
biasSeconds = التأخير التاريخي لهذا الراكب عند الصعود.

✅ نستخدمه في:
   - Pickup ETA (قبل أن يصعد الراكب)
   - حساب الـ dwell عند محطته في مرحلة pickup

❌ لا نستخدمه في:
   - Destination ETA بعد الصعود
   - حساب dropoff ETA
   السبب: بعد الصعود، الراكب موجود في الباص.
   تأخيره التاريخي في الصعود لا علاقة له بمتى سيصل إلى وجهته.
   استخدامه هنا سيعطي ETA مضللاً أكبر من الحقيقي.

──────────────────────────────────────────────────────
أنواع ETA المدعومة:
──────────────────────────────────────────────────────
1. driverToCurrentTarget   → للسائق فقط، المحطة التالية مباشرة
2. passengerPickupCumulative → للراكب قبل أن يصبح هدفاً، تراكمي
3. passengerPickupDirect   → للراكب عندما يتجه السائق إليه، مباشر
4. passengerDestinationDuringPickup → بعد صعوده والرحلة في pickup
5. passengerDestinationDuringDropoff → في مرحلة الإنزال، تراكمي
========================================================
*/

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import 'package:flutter_weijhah_app/data/models/eta_result_model.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/constants/app_constants.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/constants/firestore_paths.dart';

// ======================================================================
// EtaType — أنواع ETA المدعومة في النظام
//
// كل نوع يمثل سيناريو مختلفاً تماماً في الحساب.
// لا يجوز خلط الأنواع — كل نوع له مدخلاته ومنطقه.
// ======================================================================
enum EtaType {
  /// السائق → المحطة التالية مباشرة.
  /// يُستخدم من طرف السائق فقط.
  /// = drive time + dwell + bias للراكب في تلك المحطة.
  driverToCurrentTarget,

  /// الراكب ليس الهدف الحالي — يوجد ركاب قبله لم يُلتقطوا بعد.
  /// = مجموع (drive + dwell + bias) لكل المحطات قبله + محطته.
  /// لا يُستخدم direct ETA هنا لأن السائق لم يتجه للراكب بعد.
  passengerPickupCumulative,

  /// الراكب أصبح الهدف الحالي — السائق متجه إليه الآن.
  /// = drive time مباشر من موقع السائق إلى موقع الراكب.
  /// + dwell + bias لهذا الراكب تحديداً.
  passengerPickupDirect,

  /// الراكب صعد — لكن الرحلة ما زالت في pickup phase.
  /// لا يجوز استخدام pickup ETA بعد الآن.
  /// = ما تبقى من التقاط بقية الركاب (تراكمي) + drive إلى وجهته.
  /// biasSeconds لهذا الراكب لا تُضاف هنا لأنه صعد بالفعل.
  passengerDestinationDuringPickup,

  /// الرحلة انتقلت إلى dropoff phase.
  /// = مجموع drive لمن قبله في ترتيب الإنزال + dwell لكل واحد + drive إليه.
  /// لا bias هنا — bias مرتبط بسلوك الصعود وليس بالإنزال.
  passengerDestinationDuringDropoff,
}

// ======================================================================
// EtaRequest — نموذج مدخلات الحساب
//
// بدلاً من تمرير بارامترات متفرقة إلى دوال مختلفة،
// نجمع كل السياق المطلوب في نموذج واحد.
// هذا يجعل كل دالة حساب تعرف بالضبط ما تحتاجه.
// ======================================================================
class EtaRequest {
  /// نوع ETA المطلوب حسابه
  final EtaType type;

  /// موقع السائق الحالي
  final GeoPoint driverLocation;

  /// معرف الراكب — لجلب dwell وbias من قاعدة البيانات
  final String passengerId;

  /// موقع محطة هذا الراكب (pickup أو dropoff حسب النوع)
  final GeoPoint targetStopLocation;

  /// المحطات الوسيطة التي يجب المرور عليها قبل الوصول.
  /// مطلوبة في الأنواع التراكمية (cumulative / destination during pickup).
  /// ترتيبها يعكس ترتيب Weijhah وليس Google.
  final List<CumulativeStopInput> precedingStops;

  const EtaRequest({
    required this.type,
    required this.driverLocation,
    required this.passengerId,
    required this.targetStopLocation,
    this.precedingStops = const [],
  });
}

// ======================================================================
// CumulativeStopInput — محطة وسيطة في الحساب التراكمي
//
// تُستخدم لتمثيل كل محطة قبل الراكب في حساب ETA التراكمي.
// تحتوي على المعلومات الكافية لحساب (drive + dwell + bias) لكل محطة.
// ======================================================================
class CumulativeStopInput {
  /// معرف الراكب في هذه المحطة — لجلب dwell وbias
  final String passengerId;

  /// موقع هذه المحطة
  final GeoPoint location;

  /// نوع هذه المحطة: pickup أو dropoff
  final String stopType;

  const CumulativeStopInput({
    required this.passengerId,
    required this.location,
    required this.stopType,
  });
}

// ======================================================================
// EtaService — الخدمة الرئيسية
// ======================================================================
class EtaService {
  final FirebaseFirestore _db;

  EtaService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  // ====================================================================
  // القسم الأول: الدالة المركزية للحساب
  //
  // هذه هي نقطة الدخول الوحيدة لحساب أي نوع من أنواع ETA.
  // تستقبل EtaRequest وتُفوّض للدالة المناسبة حسب النوع.
  // ====================================================================

  /*
  ======================================================================
  الدالة: calculate
  
  الدالة المركزية الموحدة.
  استقبل EtaRequest وأعد EtaResultModel.
  
  كيف تستخدم هذه الدالة؟
  
  للسائق:
    final result = await etaService.calculate(EtaRequest(
      type: EtaType.driverToCurrentTarget,
      driverLocation: currentGeo,
      passengerId: currentStopPassengerId,
      targetStopLocation: currentStopGeo,
    ));
  
  للراكب (قبل أن يصبح هدفاً):
    final result = await etaService.calculate(EtaRequest(
      type: EtaType.passengerPickupCumulative,
      driverLocation: driverGeo,
      passengerId: myUserId,
      targetStopLocation: myPickupGeo,
      precedingStops: stopsBeforeMe,
    ));
  ======================================================================
  */
  Future<EtaResultModel> calculate(EtaRequest request) {
    switch (request.type) {
      case EtaType.driverToCurrentTarget:
        return _calculateDriverToCurrentTarget(request);

      case EtaType.passengerPickupCumulative:
        return _calculatePassengerPickupCumulative(request);

      case EtaType.passengerPickupDirect:
        return _calculatePassengerPickupDirect(request);

      case EtaType.passengerDestinationDuringPickup:
        return _calculatePassengerDestinationDuringPickup(request);

      case EtaType.passengerDestinationDuringDropoff:
        return _calculatePassengerDestinationDuringDropoff(request);
    }
  }

  // ====================================================================
  // القسم الثاني: دوال الحساب لكل نوع ETA
  // ====================================================================

  /*
  ======================================================================
  الدالة: _calculateDriverToCurrentTarget
  
  للسائق — المحطة التالية مباشرة.
  
  المعادلة:
    total = drive(driver → stop) + dwell(stop) + bias(passenger)
  
  لماذا نضيف bias هنا؟
  لأن السائق يحتاج معرفة الوقت الحقيقي الذي سيستغرقه عند المحطة،
  بما في ذلك احتمال تأخر الراكب عن الموعد.
  هذا يساعده في التخطيط الزمني الدقيق.
  ======================================================================
  */
  Future<EtaResultModel> _calculateDriverToCurrentTarget(
    EtaRequest request,
  ) async {
    final driveSeconds = await getGoogleDriveSeconds(
      origin     : request.driverLocation,
      destination: request.targetStopLocation,
    );

    final dwellSeconds = await getPassengerAverageDwellSeconds(
      passengerId: request.passengerId,
      stopType   : 'pickup',
    );

    final biasSeconds = await getPassengerHistoricalBiasSeconds(
      passengerId: request.passengerId,
    );

    return _buildResult(
      driveSeconds: driveSeconds,
      dwellSeconds: dwellSeconds,
      biasSeconds : biasSeconds,
    );
  }

  /*
  ======================================================================
  الدالة: _calculatePassengerPickupCumulative
  
  للراكب الذي لم يصبح الهدف الحالي بعد.
  
  يحدث هذا عندما:
  - يوجد ركاب آخرون قبله لم يُلتقطوا بعد
  - السائق يتجه لشخص آخر وليس لهذا الراكب
  
  المعادلة:
    total = Σ [drive(i→i+1) + dwell(i) + bias(i)] لكل محطة قبله
            + drive(last → passenger) + dwell(passenger) + bias(passenger)
  
  لماذا هذا مختلف عن direct ETA؟
  لأنه لا يمكن القول "السائق سيصل إليك في 10 دقائق"
  إذا كان السائق سيتوقف عند شخصين آخرين قبله.
  الـ 10 دقائق ستصبح 20 أو 25 دقيقة في الواقع.
  هذا هو الدقة الحقيقية التي يقدمها Weijhah.
  ======================================================================
  */
  Future<EtaResultModel> _calculatePassengerPickupCumulative(
    EtaRequest request,
  ) async {
    int totalDriveSeconds = 0;
    int totalDwellSeconds = 0;
    int totalBiasSeconds  = 0;

    GeoPoint currentOrigin = request.driverLocation;

    // ── المرور على جميع المحطات السابقة بالترتيب ─────────────────────
    // ترتيب precedingStops يعكس ترتيب Weijhah بعد DVRP وليس Google.
    // كل محطة تصبح نقطة البداية للمحطة التالية.
    for (final stop in request.precedingStops) {
      final drive = await getGoogleDriveSeconds(
        origin     : currentOrigin,
        destination: stop.location,
      );
      final dwell = await getPassengerAverageDwellSeconds(
        passengerId: stop.passengerId,
        stopType   : stop.stopType,
      );
      final bias = await getPassengerHistoricalBiasSeconds(
        passengerId: stop.passengerId,
      );

      totalDriveSeconds += drive;
      totalDwellSeconds += dwell;
      totalBiasSeconds  += bias;

      currentOrigin = stop.location;
    }

    // ── إضافة المحطة الأخيرة (محطة هذا الراكب) ──────────────────────
    final finalDrive = await getGoogleDriveSeconds(
      origin     : currentOrigin,
      destination: request.targetStopLocation,
    );
    final finalDwell = await getPassengerAverageDwellSeconds(
      passengerId: request.passengerId,
      stopType   : 'pickup',
    );
    final finalBias = await getPassengerHistoricalBiasSeconds(
      passengerId: request.passengerId,
    );

    return _buildResult(
      driveSeconds: totalDriveSeconds + finalDrive,
      dwellSeconds: totalDwellSeconds + finalDwell,
      biasSeconds : totalBiasSeconds  + finalBias,
    );
  }

  /*
  ======================================================================
  الدالة: _calculatePassengerPickupDirect
  
  للراكب الذي أصبح الهدف الحالي.
  
  يحدث هذا عندما:
  - currentTargetPassengerId في Firestore == userId
  - السائق متجه لهذا الراكب الآن مباشرةً
  
  المعادلة:
    total = drive(driver → passenger) + dwell + bias
  
  لماذا مختلف عن Cumulative؟
  لا توجد محطات وسيطة — السائق في طريقه إليه مباشرة.
  هذا هو الـ ETA الأكثر دقة ومباشرة.
  ======================================================================
  */
  Future<EtaResultModel> _calculatePassengerPickupDirect(
    EtaRequest request,
  ) async {
    final driveSeconds = await getGoogleDriveSeconds(
      origin     : request.driverLocation,
      destination: request.targetStopLocation,
    );

    final dwellSeconds = await getPassengerAverageDwellSeconds(
      passengerId: request.passengerId,
      stopType   : 'pickup',
    );

    // biasSeconds تُضاف هنا لأن الراكب لم يصعد بعد.
    // قد يتأخر عن موقعه مثل عادته التاريخية.
    final biasSeconds = await getPassengerHistoricalBiasSeconds(
      passengerId: request.passengerId,
    );

    return _buildResult(
      driveSeconds: driveSeconds,
      dwellSeconds: dwellSeconds,
      biasSeconds : biasSeconds,
    );
  }

  /*
  ======================================================================
  الدالة: _calculatePassengerDestinationDuringPickup
  
  للراكب الذي صعد لكن الرحلة ما زالت في pickup phase.
  
  يحدث هذا عندما:
  - rideStatus == onboard (أو ما يعادله في النظام)
  - routePhase == 'pickup'
  - ما زال هناك ركاب لم يُلتقطوا
  
  المعادلة:
    total = Σ [drive(i→i+1) + dwell(i)] للمحطات المتبقية في pickup
            + drive(last pickup → dropoff location)
  
  ملاحظات مهمة:
  1. لا نستخدم biasSeconds لهذا الراكب هنا.
     السبب: هو صعد بالفعل — تأخيره التاريخي في الصعود غير ذي صلة الآن.
     استخدام bias هنا سيجعل ETA وجهته يبدو أطول مما هو في الواقع.
  
  2. precedingStops = بقية محطات الالتقاط المتبقية قبل بدء الإنزال.
     نحسب dwell لكل راكب فيها (بدون bias لهذا الراكب، لكن بـ bias لكل واحد منهم).
  
  3. targetStopLocation = موقع وجهة هذا الراكب (dropoff location).
  ======================================================================
  */
  Future<EtaResultModel> _calculatePassengerDestinationDuringPickup(
    EtaRequest request,
  ) async {
    int totalDriveSeconds = 0;
    int totalDwellSeconds = 0;

    GeoPoint currentOrigin = request.driverLocation;

    // ── المرور على بقية محطات الالتقاط المتبقية ──────────────────────
    // هذه المحطات موجودة في precedingStops بترتيب Weijhah.
    // نضيف dwell + bias لكل راكب فيها (لأنهم لم يصعدوا بعد).
    // لكن لا نضيف bias للراكب الحالي (صعد بالفعل).
    for (final stop in request.precedingStops) {
      final drive = await getGoogleDriveSeconds(
        origin     : currentOrigin,
        destination: stop.location,
      );

      final dwell = await getPassengerAverageDwellSeconds(
        passengerId: stop.passengerId,
        stopType   : stop.stopType,
      );

      // نضيف bias لهؤلاء الركاب لأنهم لم يصعدوا بعد
      final bias = await getPassengerHistoricalBiasSeconds(
        passengerId: stop.passengerId,
      );

      totalDriveSeconds += drive;
      totalDwellSeconds += dwell + bias; // bias = جزء من الـ dwell الفعلي لهم

      currentOrigin = stop.location;
    }

    // ── drive إلى وجهة الراكب الحالي ────────────────────────────────
    // بدون dwell وبدون bias — هو سينزل وهذا drop، لا نضيف شيئاً إضافياً
    // لأن ETA هنا يعني "متى يصل الباص إلى وجهتك"
    final finalDrive = await getGoogleDriveSeconds(
      origin     : currentOrigin,
      destination: request.targetStopLocation,
    );

    return _buildResult(
      driveSeconds: totalDriveSeconds + finalDrive,
      dwellSeconds: totalDwellSeconds,
      biasSeconds : 0, // ← لا bias للراكب بعد صعوده
    );
  }

  /*
  ======================================================================
  الدالة: _calculatePassengerDestinationDuringDropoff
  
  للراكب في مرحلة الإنزال (routePhase == 'dropoff').
  
  المعادلة:
    total = Σ [drive(i→i+1) + dropoffDwell(i)] لمن قبله في ترتيب الإنزال
            + drive(last → this passenger dropoff)
  
  ملاحظات مهمة:
  1. لا نستخدم pickup bias على الإطلاق في هذه المرحلة.
     bias = تأخير تاريخي في نقطة الصعود.
     في dropoff phase لا يوجد صعود — هذا الـ bias غير ذي صلة.
     استخدامه هنا سيعطي ETA مضلل.
  
  2. نستخدم dropoff dwell فقط لمن قبله (وقت نزولهم من الباص).
     هذا وقت قصير عادةً (30-60 ثانية).
  
  3. precedingStops = من قبله في ترتيب الإنزال (DVRP dropoff order).
  ======================================================================
  */
  Future<EtaResultModel> _calculatePassengerDestinationDuringDropoff(
    EtaRequest request,
  ) async {
    int totalDriveSeconds = 0;
    int totalDwellSeconds = 0;

    GeoPoint currentOrigin = request.driverLocation;

    // ── المرور على من قبله في ترتيب الإنزال ─────────────────────────
    for (final stop in request.precedingStops) {
      final drive = await getGoogleDriveSeconds(
        origin     : currentOrigin,
        destination: stop.location,
      );

      // dwell فقط — لا bias في مرحلة الإنزال
      final dwell = await getPassengerAverageDwellSeconds(
        passengerId: stop.passengerId,
        stopType   : 'dropoff',
      );

      totalDriveSeconds += drive;
      totalDwellSeconds += dwell;

      currentOrigin = stop.location;
    }

    // ── drive إلى وجهة هذا الراكب ────────────────────────────────────
    final finalDrive = await getGoogleDriveSeconds(
      origin     : currentOrigin,
      destination: request.targetStopLocation,
    );

    return _buildResult(
      driveSeconds: totalDriveSeconds + finalDrive,
      dwellSeconds: totalDwellSeconds,
      biasSeconds : 0, // ← لا bias في dropoff phase نهائياً
    );
  }

  // ====================================================================
  // القسم الثالث: أدوات مساعدة للـ raw data
  // ====================================================================

  /*
  ======================================================================
  الدالة: getGoogleDriveSeconds

  جلب زمن القيادة الخام بين نقطتين من Google Directions API.
  هذا فقط raw drive time — ليس ETA النهائي.
  ======================================================================
  */
  Future<int> getGoogleDriveSeconds({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async {
    final uri = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json'
      '?origin=${origin.latitude},${origin.longitude}'
      '&destination=${destination.latitude},${destination.longitude}'
      '&key=${AppConstants.googleMapsApiKey}',
    );

    final response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('فشل الاتصال بـ Google Directions API');
    }

    final data   = jsonDecode(response.body);
    final routes = data['routes'] as List<dynamic>;

    if (routes.isEmpty) throw Exception('لم يتم العثور على مسار من Google');

    final legs     = routes[0]['legs'] as List<dynamic>;
    final duration = legs[0]['duration'];

    return duration['value'] as int;
  }

  /*
  ======================================================================
  الدالة: getGoogleRoutePolylinePoints

  جلب نقاط Polyline الحقيقية من Google Directions API.
  تُستخدم لرسم المسار على الخريطة.

  orderedStops = نقاط التوقف بترتيب Weijhah (وليس Google optimize).
  آخر نقطة = destination، ما قبلها = waypoints.
  ======================================================================
  */
  Future<List<LatLng>> getGoogleRoutePolylinePoints({
    required GeoPoint origin,
    required List<GeoPoint> orderedStops,
  }) async {
    if (orderedStops.isEmpty) return [];

    final GeoPoint destination = orderedStops.last;

    String waypointsParam = '';
    if (orderedStops.length > 1) {
      final waypoints = orderedStops
          .sublist(0, orderedStops.length - 1)
          .map((p) => '${p.latitude},${p.longitude}')
          .toList();
      waypointsParam = '&waypoints=${waypoints.join('|')}';
    }

    final uri = Uri.parse(
      'https://maps.googleapis.com/maps/api/directions/json'
      '?origin=${origin.latitude},${origin.longitude}'
      '&destination=${destination.latitude},${destination.longitude}'
      '$waypointsParam'
      '&key=${AppConstants.googleMapsApiKey}',
    );

    final response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('فشل الاتصال بـ Google Directions API أثناء تحميل المسار');
    }

    final data   = jsonDecode(response.body);
    final routes = data['routes'] as List<dynamic>;

    if (routes.isEmpty) throw Exception('لم يتم العثور على route polyline من Google');

    final overviewPolyline = routes.first['overview_polyline'] as Map<String, dynamic>;
    final encodedPoints    = overviewPolyline['points'] as String;

    return _decodeGoogleEncodedPolyline(encodedPoints);
  }

  /*
  ======================================================================
  الدالة: getDriverCurrentPosition

  جلب موقع السائق الحالي من GPS الجهاز.
  ======================================================================
  */
  Future<Position> getDriverCurrentPosition() async {
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
    }

    return Geolocator.getCurrentPosition();
  }

  /*
  ======================================================================
  الدالة: getTripCurrentDriverLocation

  جلب موقع السائق المحفوظ في مستند الرحلة في Firestore.
  ======================================================================
  */
  Future<GeoPoint?> getTripCurrentDriverLocation({
    required String tripId,
  }) async {
    final doc = await _db
        .collection(FirestorePaths.trips)
        .doc(tripId)
        .get();

    if (!doc.exists) return null;
    final value = (doc.data() ?? {})['currentDriverLocation'];
    return value is GeoPoint ? value : null;
  }

  /*
  ======================================================================
  الدالة: getPassengerAverageDwellSeconds

  قراءة متوسط زمن التوقف للراكب من Firestore.
  
  stopType:
  - 'pickup'  → الوقت عند نقطة الصعود
  - 'dropoff' → الوقت عند نقطة النزول (عادةً أقل)
  ======================================================================
  */
  Future<int> getPassengerAverageDwellSeconds({
    required String passengerId,
    required String stopType,
  }) async {
    final doc = await _db
        .collection(FirestorePaths.passengers)
        .doc(passengerId)
        .get();

    if (!doc.exists) return _defaultDwellSeconds(stopType);

    final data     = doc.data() ?? {};
    final avgDwell = data['avgDwellSec'];

    if (avgDwell is int && avgDwell > 0) return avgDwell;

    return _defaultDwellSeconds(stopType);
  }

  /*
  ======================================================================
  الدالة: getPassengerHistoricalBiasSeconds

  قراءة التأخير التاريخي المعتاد للراكب من Firestore.
  
  تذكير مهم — متى تستخدم هذه الدالة؟
  ✅ في pickup ETA (قبل صعود الراكب)
  ❌ لا تستخدمها بعد صعود الراكب
  ❌ لا تستخدمها في dropoff phase
  ======================================================================
  */
  Future<int> getPassengerHistoricalBiasSeconds({
    required String passengerId,
  }) async {
    final doc = await _db
        .collection(FirestorePaths.passengers)
        .doc(passengerId)
        .get();

    if (!doc.exists) return 0;

    final data = doc.data() ?? {};
    final bias = data['avgBoardingDelaySec'];

    if (bias is int && bias > 0) {
      return bias > AppConstants.maxHistoricalBiasSeconds
          ? AppConstants.maxHistoricalBiasSeconds
          : bias;
    }

    return 0;
  }

  /*
  ======================================================================
  الدالة: getTripStopData

  قراءة بيانات stop واحدة من Firestore.
  ======================================================================
  */
  Future<Map<String, dynamic>> getTripStopData({
    required String tripId,
    required String stopId,
  }) async {
    final doc = await _db
        .collection(FirestorePaths.trips)
        .doc(tripId)
        .collection(FirestorePaths.tripStops)
        .doc(stopId)
        .get();

    if (!doc.exists) throw Exception('لم يتم العثور على stop: $stopId');

    return doc.data() ?? {};
  }

  /*
  ======================================================================
  الدالة: getFirstActiveTripStop

  جلب أول stop فعّال بالترتيب داخل الرحلة.
  ======================================================================
  */
  Future<Map<String, dynamic>> getFirstActiveTripStop({
    required String tripId,
  }) async {
    final snap = await _db
        .collection(FirestorePaths.trips)
        .doc(tripId)
        .collection(FirestorePaths.tripStops)
        .orderBy('sequence')
        .limit(1)
        .get();

    if (snap.docs.isEmpty) {
      throw Exception('لا توجد tripstops داخل الرحلة $tripId');
    }

    final doc  = snap.docs.first;
    final data = doc.data();
    data['stopId'] = doc.id;
    return data;
  }

  // ====================================================================
  // القسم الرابع: أدوات داخلية
  // ====================================================================

  /*
  ======================================================================
  الدالة: calculateSmartEta — Compatibility Wrapper
  
  تحافظ على التوافق مع الكود الموجود في route_optimizer_service
  وأي مكان آخر يستدعي الدالة القديمة مباشرة.
  
  تُفوّض داخلياً إلى calculate() مع النوع المناسب:
  - pickup  → driverToCurrentTarget (driver-side usage)
  - dropoff → driverToCurrentTarget بدون bias
  
  للاستخدامات الجديدة يُفضّل استدعاء calculate(EtaRequest) مباشرة
  لأنه أكثر وضوحاً ودقة.
  ======================================================================
  */
  Future<EtaResultModel> calculateSmartEta({
    required GeoPoint origin,
    required GeoPoint destination,
    required String passengerId,
    required String stopType,
  }) {
    return calculate(EtaRequest(
      type              : EtaType.driverToCurrentTarget,
      driverLocation    : origin,
      passengerId       : passengerId,
      targetStopLocation: destination,
    ));
  }

  /*
  ======================================================================
  الدالة: calculateSmartEtaForTripStop — Compatibility Wrapper
  
  تحافظ على التوافق مع الكود الذي يمرر tripId + stopId.
  تقرأ بيانات الـ stop من Firestore ثم تستدعي calculateSmartEta.
  ======================================================================
  */
  Future<EtaResultModel> calculateSmartEtaForTripStop({
    required String tripId,
    required String stopId,
    required GeoPoint origin,
  }) async {
    final stopData    = await getTripStopData(tripId: tripId, stopId: stopId);
    final passengerId = stopData['passengerId'] as String?;
    final stopType    = stopData['stopType']    as String?;
    final location    = stopData['location']    as GeoPoint?;

    if (passengerId == null || passengerId.isEmpty) {
      throw Exception('الحقل passengerId غير موجود داخل stop');
    }
    if (stopType == null || stopType.isEmpty) {
      throw Exception('الحقل stopType غير موجود داخل stop');
    }
    if (location == null) {
      throw Exception('الحقل location غير موجود داخل stop');
    }

    return calculateSmartEta(
      origin     : origin,
      destination: location,
      passengerId: passengerId,
      stopType   : stopType,
    );
  }


/*
  بناء EtaResultModel من المكونات الثلاثة.
  تُستدعى من نهاية كل دالة حساب.
  
  المعادلة النهائية دائماً:
    eta = now + drive + dwell + bias
  
  ملاحظة: عندما bias = 0 (مرحلة dropoff أو بعد الصعود)
  يُحسب بناءً على drive + dwell فقط.
  ======================================================================
  */
  EtaResultModel _buildResult({
    required int driveSeconds,
    required int dwellSeconds,
    required int biasSeconds,
  }) {
    final totalSeconds = driveSeconds + dwellSeconds + biasSeconds;
    return EtaResultModel(
      driveSeconds: driveSeconds,
      dwellSeconds: dwellSeconds,
      biasSeconds : biasSeconds,
      eta         : DateTime.now().add(Duration(seconds: totalSeconds)),
    );
  }

  /*
  ======================================================================
  الدالة: _defaultDwellSeconds (private)

  Fallback لزمن التوقف إذا لم توجد بيانات تاريخية.
  ======================================================================
  */
  int _defaultDwellSeconds(String stopType) {
    if (stopType == 'pickup')  return AppConstants.defaultPickupDwellSeconds;
    if (stopType == 'dropoff') return AppConstants.defaultDropoffDwellSeconds;
    return AppConstants.defaultFallbackDwellSeconds;
  }

  /*
  ======================================================================
  الدالة: _decodeGoogleEncodedPolyline (private)

  فك ترميز encoded polyline القادم من Google إلى List<LatLng>.
  ======================================================================
  */
  List<LatLng> _decodeGoogleEncodedPolyline(String encoded) {
    final List<LatLng> points = [];
    int index = 0, lat = 0, lng = 0;

    while (index < encoded.length) {
      int shift = 0, result = 0, byte;
      do {
        byte    = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1F) << shift;
        shift  += 5;
      } while (byte >= 0x20);
      lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      shift = 0; result = 0;
      do {
        byte    = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1F) << shift;
        shift  += 5;
      } while (byte >= 0x20);
      lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }

    return points;
  }
}