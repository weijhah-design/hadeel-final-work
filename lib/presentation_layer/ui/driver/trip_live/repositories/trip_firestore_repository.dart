/*
======================================================================
اسم الملف: trip_firestore_repository.dart

الطبقة: Presentation Layer / Driver / Trip Live / Repositories

الهدف:
مركزة جميع عمليات القراءة والكتابة على Firestore المتعلقة بـ:
- trips (الحالة الرئيسية للرحلة)
- tripstops (محطات الرحلة)
- trips/events (سجل الأحداث)
- users (أسماء وأرقام الركاب)

مهم:
هذا الملف لا يحتوي على أي منطق عرض أو حالة UI.
كل دالة هنا مسؤولة عن عملية بيانات واحدة فقط.

[مهم في هذه النسخة]
لم يتم إضافة Validation Layer التشغيلية هنا،
لأن هذه الطبقة ليست مكان قواعد الـ State Machine.

لكن أُضيفت حمايات خفيفة على مستوى البيانات فقط مثل:
- منع الكتابة بمعرّفات فارغة
- منع حفظ polyline فارغ
- تقليل احتمالية الكتابات غير المكتملة
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart'
    show TripPassengerStatuses;
import 'package:flutter_weijhah_app/microservices/route_optimization_service/replanning_service.dart';

class TripFirestoreRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /*
  ======================================================================
  الدالة: loadTripStopStates

  الهدف:
  قراءة جميع محطات الرحلة من Firestore وتحويلها إلى
  قائمة ReplanningStopState للاستخدام في الكنترولر.

  ملاحظة:
  هذه الدالة تقرأ فقط ولا تطبق أي validation تشغيلي.
  ======================================================================
  */
  Future<List<ReplanningStopState>> loadTripStopStates({
    required String tripId,
  }) async {
    // ────────────────────────────────────────────────────────────────
    // حماية بسيطة: إذا كان tripId فارغاً نرجع قائمة فارغة بدل طلب خاطئ
    // ────────────────────────────────────────────────────────────────
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ loadTripStopStates: tripId فارغ');
      return [];
    }

    final snap = await _db
        .collection('trips')
        .doc(tripId)
        .collection('tripstops')
        .get();

    return snap.docs.map((doc) {
      final data = doc.data();
      return ReplanningStopState(
        stopId: doc.id,
        passengerId: data['passengerId'] ?? '',
        stopType: data['stopType'] ?? 'pickup',
        status: data['status'] ?? TripPassengerStatuses.pending,
      );
    }).toList();
  }

  /*
  ======================================================================
  الدالة: loadPassengerNames

  الهدف:
  تحميل أسماء وأرقام جوال الركاب من مجموعة users في Firestore.
  تُستدعى مرة واحدة فقط عند التهيئة.

  الإرجاع:
  Map يحتوي على:
  - names: passengerId → fullName
  - phones: passengerId → phoneNumber
  ======================================================================
  */
  Future<({Map<String, String> names, Map<String, String> phones})>
      loadPassengerNames({
    required List<String> passengerIds,
  }) async {
    final Map<String, String> names = {};
    final Map<String, String> phones = {};

    // ────────────────────────────────────────────────────────────────
    // إزالة المعرّفات الفارغة والمكررة قبل القراءة
    // ────────────────────────────────────────────────────────────────
    final uniqueIds = passengerIds
        .where((id) => id.trim().isNotEmpty)
        .toSet()
        .toList();

    for (final id in uniqueIds) {
      try {
        final doc = await _db.collection('users').doc(id).get();
        if (doc.exists) {
          final data = doc.data();
          final name =
              data?['fullName'] as String? ?? data?['name'] as String? ?? '';
          final phone = data?['phoneNumber'] as String? ?? '';

          if (name.isNotEmpty) names[id] = name;
          if (phone.isNotEmpty) phones[id] = phone;
        }
      } catch (e) {
        debugPrint('⚠️ فشل تحميل بيانات الراكب $id: $e');
      }
    }

    return (names: names, phones: phones);
  }

  /*
  ======================================================================
  الدالة: updateTripStopDocument

  الهدف:
  تحديث بيانات محطة معينة داخل subcollection tripstops.

  ملاحظة:
  التحقق من صحة الـ transition نفسه يجب أن يتم قبل الوصول هنا
  داخل الكنترولر أو Validation Layer.
  هنا فقط ننفذ الكتابة.
  ======================================================================
  */
  Future<void> updateTripStopDocument({
    required String tripId,
    required String stopDocId,
    required Map<String, dynamic> data,
  }) async {
    // ────────────────────────────────────────────────────────────────
    // حمايات بيانات فقط — لا نكمل إذا كانت المعرفات فارغة
    // ────────────────────────────────────────────────────────────────
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ updateTripStopDocument: tripId فارغ');
      return;
    }

    if (stopDocId.trim().isEmpty) {
      debugPrint('⚠️ updateTripStopDocument: stopDocId فارغ');
      return;
    }

    if (data.isEmpty) {
      debugPrint('⚠️ updateTripStopDocument: data فارغة');
      return;
    }

    await _db
        .collection('trips')
        .doc(tripId)
        .collection('tripstops')
        .doc(stopDocId)
        .update(data);
  }

  /*
  ======================================================================
  الدالة: logTripEvent

  الهدف:
  تسجيل حدث تشغيلي في subcollection events الخاصة بالرحلة.

  أمثلة على eventType:
  - ARRIVED_STOP
  - PASSENGER_BOARDED
  - PASSENGER_NO_SHOW
  - PASSENGER_CANCELLED
  - ALL_PASSENGERS_PICKED_UP
  ======================================================================
  */
  Future<void> logTripEvent({
    required String tripId,
    required String eventType,
    required String phase,
    required int planVersion,
    String? passengerId,
    String? stopId,
    Map<String, dynamic>? extra,
  }) async {
    // ────────────────────────────────────────────────────────────────
    // حماية بسيطة: لا نسجل event بدون tripId أو eventType
    // ────────────────────────────────────────────────────────────────
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ logTripEvent: tripId فارغ');
      return;
    }

    if (eventType.trim().isEmpty) {
      debugPrint('⚠️ logTripEvent: eventType فارغ');
      return;
    }

    await _db.collection('trips').doc(tripId).collection('events').add({
      'type': eventType,
      'tripId': tripId,
      'phase': phase,
      'planVersion': planVersion,
      'passengerId': passengerId,
      'stopId': stopId,
      'createdAt': FieldValue.serverTimestamp(),
      ...?extra,
    });
  }

  /*
  ======================================================================
  الدالة: saveCurrentTargetSnapshot

  الهدف:
  حفظ snapshot الهدف الحالي للسائق في Firestore حتى يعرف
  كل راكب من هو الهدف الحالي للباص.

  يُستدعى بعد كل:
  - تغيير في المسار
  - إعادة تخطيط
  - انتقال بين المحطات

  ملاحظة:
  إذا لم يوجد هدف حالي يمكن أن تصلنا قيم فارغة،
  وفي هذه الحالة لن نمنع الحفظ بالكامل لأن النظام قد يكون
  في حالة "لا توجد محطة حالية".
  ======================================================================
  */
  Future<void> saveCurrentTargetSnapshot({
    required String tripId,
    required String phase,
    required int planVersion,
    required String targetPassengerId,
    required String targetStopId,
  }) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ saveCurrentTargetSnapshot: tripId فارغ');
      return;
    }

    await _db.collection('trips').doc(tripId).set({
      'currentTargetPassengerId': targetPassengerId,
      'currentTargetStopId': targetStopId,
      'routePhase': phase,
      'planVersion': planVersion,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /*
  ======================================================================
  الدالة: saveCurrentTargetLiveRoute

  الهدف:
  حفظ المسار الحي الحالي (polyline) في Firestore داخل userLiveView
  حتى يتمكن الراكب من رؤية حركة الباص نحوه بشكل حي.

  [إضافة]
  لن نحفظ route حي إذا:
  - tripId فارغ
  - targetPassengerId فارغ
  - targetStopId فارغ
  - polylinePoints فارغة

  لماذا؟
  لأن userLiveView يفترض أن يمثل هدفاً حالياً حقيقياً ومساراً فعلياً.
  حفظ بيانات ناقصة هنا قد يربك واجهة الراكب.
  ======================================================================
  */
  Future<void> saveCurrentTargetLiveRoute({
    required String tripId,
    required String phase,
    required int planVersion,
    required String targetPassengerId,
    required String targetStopId,
    required int etaSeconds,
    required List<LatLng> polylinePoints,
  }) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ saveCurrentTargetLiveRoute: tripId فارغ');
      return;
    }

    if (targetPassengerId.trim().isEmpty) {
      debugPrint('⚠️ saveCurrentTargetLiveRoute: targetPassengerId فارغ');
      return;
    }

    if (targetStopId.trim().isEmpty) {
      debugPrint('⚠️ saveCurrentTargetLiveRoute: targetStopId فارغ');
      return;
    }

    if (polylinePoints.isEmpty) {
      // [FIX 2] لا نُوقف الكتابة عند فشل Directions API
      //
      // المشكلة السابقة:
      // كانت الدالة تُرجع return مباشرة عند polylinePoints.isEmpty،
      // مما يعني أن userLiveView لم يُكتب أبداً في Firestore
      // إذا فشل Google Directions API.
      //
      // النتيجة:
      // trip.userLiveView.targetPassengerId لا يتطابق مع userId الراكب
      // → userLivePolylinePoints = [] دائماً (حتى بعد نجاح Directions لاحقاً)
      //
      // الإصلاح:
      // نكتب userLiveView دائماً بـ targetPassengerId و etaSeconds الصحيحين
      // حتى لو polylinePoints فارغة.
      // الراكب سيستخدم الـ straight-line fallback في هذه الحالة.
      //
      // لماذا آمن؟
      // - لا يغير منطق السائق أو حسابات ETA
      // - polylinePoints: [] على جهة الراكب سيُفعّل الـ fallback الموجود
      // - الكتابة التالية (عند نجاح Directions) ستُحدّث polylinePoints بالقيم الحقيقية
      debugPrint('⚠️ saveCurrentTargetLiveRoute: polylinePoints فارغة — سيُكتب userLiveView بـ polylinePoints: []');
      debugPrint('🔴 [VALIDATE-DIRECTIONS-FAILURE] Directions API فشل — userLiveView سيُكتب بقائمة فارغة');
    }

    await _db.collection('trips').doc(tripId).set({
      'userLiveView': {
        'targetPassengerId': targetPassengerId,
        'targetStopId': targetStopId,
        'routePhase': phase,
        'routeVersion': planVersion,
        'etaSeconds': etaSeconds,
        'polylinePoints': _latLngListToFirestoreMapList(polylinePoints),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /*
  ======================================================================
  الدالة: saveDropoffFullRoute

  الهدف:
  حفظ المسار الكامل لمرحلة الإنزال في Firestore تحت حقل:
  trip.dropoffFullRoutePoints

  لماذا هذا الحقل موجود؟
  userLiveView.polylinePoints يحتوي فقط على المسار نحو الراكب المستهدف
  الحالي (مثلاً الراكب A). الركاب الآخرون (B, C...) لا يرون أي مسار حقيقي.

  هذا الحقل يحتوي على المسار الكامل:
    bus → stop A → stop B → stop C → ...
  يقرأه كل راكب صاعد غير مستهدف ويقتطعه عند محطته الخاصة
  دون الكشف عن وجهات الآخرين.

  مهم:
  - يُستدعى فقط عندما phase == 'dropoff' (مُقيَّد في trip_map_builder)
  - لا يُغيِّر منطق الالتقاط ولا ترتيب المسار
  - لا يؤثر على saveCurrentTargetLiveRoute أو userLiveView
  ======================================================================
  */
  Future<void> saveDropoffFullRoute({
    required String tripId,
    required List<LatLng> polylinePoints,
  }) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ saveDropoffFullRoute: tripId فارغ');
      return;
    }

    if (polylinePoints.isEmpty) {
      debugPrint('⚠️ saveDropoffFullRoute: polylinePoints فارغة — لا شيء يُحفظ');
      return;
    }

    await _db.collection('trips').doc(tripId).set({
      'dropoffFullRoutePoints': _latLngListToFirestoreMapList(polylinePoints),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /*
  ======================================================================
  الدالة: saveDriverLocation

  الهدف:
  حفظ موقع السائق الحي في Firestore عند كل تحديث GPS.
  هذا هو مصدر الحقيقة لموقع الباص لدى الركاب.
  ======================================================================
  */
  Future<void> saveDriverLocation({
    required String tripId,
    required double latitude,
    required double longitude,
  }) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ saveDriverLocation: tripId فارغ');
      return;
    }

    await _db.collection('trips').doc(tripId).set({
      'currentDriverLocation': GeoPoint(latitude, longitude),
      'lastLocationUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /*
  ======================================================================
  الدالة: savePassengerEtas

  الهدف:
  حفظ ETA التراكمي لجميع الركاب المتبقين في Firestore.
  يُستخدم من صفحة الراكب لعرض وقت وصول الباص إليه.

  ملاحظة:
  لو etaMap فارغة فهذا مسموح ومنطقي أحياناً:
  - قد لا توجد محطات متبقية
  - أو انتهت المرحلة الحالية
  لذلك لا نمنع الحفظ هنا.
  ======================================================================
  */
  Future<void> savePassengerEtas({
    required String tripId,
    required Map<String, dynamic> etaMap,
  }) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ savePassengerEtas: tripId فارغ');
      return;
    }

    await _db.collection('trips').doc(tripId).set({
      'livePassengerEtas': etaMap,
      'etaUpdatedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /*
  ======================================================================
  الدالة: startTrip

  الهدف:
  تحديث حالة الرحلة إلى ACTIVE عند ضغط السائق "بدء الرحلة".

  لماذا مهمة؟
  لأن هذه هي الإشارة الرسمية لكل:
  - الراكب
  - صفحة التتبع
  - ETA
  أن الرحلة بدأت فعلياً.
  ======================================================================
  */
  Future<void> startTrip({required String tripId}) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ startTrip: tripId فارغ');
      return;
    }

    await _db.collection('trips').doc(tripId).set({
      'status': 'ACTIVE',
      'startedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /*
  ======================================================================
  الدالة: completeTrip

  الهدف:
  تحديث حالة الرحلة إلى COMPLETED في Firestore عند انتهاء الرحلة.

  مهم:
  التحقق من أن الإنهاء مسموح تشغيلياً يتم قبل استدعاء هذه الدالة
  في الكنترولر الرئيسي، وليس هنا.
  ======================================================================
  */
  Future<void> completeTrip({required String tripId}) async {
    if (tripId.trim().isEmpty) {
      debugPrint('⚠️ completeTrip: tripId فارغ');
      return;
    }

    await _db.collection('trips').doc(tripId).set({
      'status': 'COMPLETED',
      'completedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /*
  ======================================================================
  الدالة: _latLngListToFirestoreMapList (private helper)

  الهدف:
  تحويل قائمة LatLng إلى الصيغة المناسبة للحفظ في Firestore.
  ======================================================================
  */
  List<Map<String, double>> _latLngListToFirestoreMapList(
    List<LatLng> points,
  ) {
    return points
        .map((p) => {
              'lat': p.latitude,
              'lng': p.longitude,
            })
        .toList();
  }
}