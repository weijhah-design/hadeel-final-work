/*
======================================================================
اسم الملف: trip_location_controller.dart

الطبقة: Presentation Layer / Driver / Trip Live / Controllers

الهدف:
إدارة التتبع الحي لموقع السائق عبر GPS وتحديث Firestore
بالموقع الحالي عند كل تحديث حقيقي.

المسؤوليات:
1- تشغيل/إيقاف stream الموقع الحي
2- فلترة jitter الصغير (حركة أقل من 5 متر)
3- تحديث موقع السائق الخام والمرئي
4- حفظ الموقع في Firestore عند كل تحديث حقيقي
5- إخبار الكنترولر الرئيسي عند الحركة الحقيقية عبر callbacks

مهم:
هذا الكنترولر لا يرسم الخريطة ولا يحسب ETA مباشرة.
يُخبر الكنترولر الرئيسي فقط عبر callbacks ليتولى هو القرار.

[التعديلات في هذه النسخة]
- إضافة حمايات بسيطة للـ tripId
- منع تشغيل التتبع مرتين
- حماية من crash عند فشل Firestore
- تحسين التعليقات بدون تغيير أي منطق
======================================================================
*/

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/services/live_location_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/repositories/trip_firestore_repository.dart';

class TripLocationController extends ChangeNotifier {
  /*
  ======================================================================
  الخدمات والـ repositories
  ======================================================================
  */
  final LiveLocationService _liveLocationService;
  final TripFirestoreRepository _tripRepository;

  /*
  ======================================================================
  Callbacks — يُخبر الكنترولر الرئيسي عند الأحداث المهمة
  ======================================================================
  */

  /// يُستدعى عند كل تحديث GPS حقيقي (بعد فلترة jitter)
  final Future<void> Function(LatLng newPosition) onLocationUpdated;

  /*
  ======================================================================
  بيانات الموقع
  ======================================================================
  */

  /// الموقع الخام الحقيقي القادم من GPS (Source of Truth)
  LatLng? currentDriverRawLatLng;

  /// الموقع المرئي المعروض على الخريطة (Smooth Animation)
  LatLng? currentDriverVisualLatLng;

  /// متغير متوافق مع الكود القديم (Backward Compatibility)
  LatLng? currentDriverLatLng;

  /*
  ======================================================================
  حالة التتبع
  ======================================================================
  */

  bool isLiveTrackingActive = false;

  StreamSubscription<Position>? _liveLocationSubscription;

  /*
  ======================================================================
  ثوابت الفلترة
  ======================================================================
  */

  /// أقل مسافة نعتبرها حركة حقيقية
  static const double _significantMovementMeters = 5;

  /*
  ======================================================================
  Constructor
  ======================================================================
  */
  TripLocationController({
    required this.onLocationUpdated,
    required TripFirestoreRepository tripRepository,
    LiveLocationService? liveLocationService,
  })  : _tripRepository = tripRepository,
        _liveLocationService = liveLocationService ?? LiveLocationService();

  /*
  ======================================================================
  refreshDriverLocation

  الهدف:
  تحديث الموقع مرة واحدة عند بداية الصفحة
  ======================================================================
  */
  Future<void> refreshDriverLocation({required String tripId}) async {
    try {
      final position = await _liveLocationService.getCurrentPositionOnce();
      final LatLng resolved = LatLng(position.latitude, position.longitude);

      currentDriverRawLatLng = resolved;
      currentDriverVisualLatLng ??= resolved;
      currentDriverLatLng = resolved;

      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ فشل تحميل موقع السائق: $e');
    }
  }

  /*
  ======================================================================
  startLiveDriverTracking

  الهدف:
  تشغيل التتبع الحي

  المنطق:
  - كل GPS tick → نحسب هل الحركة حقيقية
  - إذا نعم:
      - نحدث الموقع
      - نحفظ في Firestore
      - نبلغ الكنترولر الرئيسي
  ======================================================================
  */
  Future<void> startLiveDriverTracking({required String tripId}) async {
    try {
      // 🔒 حماية: لا تشغل التتبع بدون tripId
      if (tripId.trim().isEmpty) {
        debugPrint('⚠️ tripId فارغ');
        return;
      }

      await _liveLocationService.ensureLocationPermission();

      // 🔒 منع تشغيل stream مرتين
      await stopLiveDriverTracking();

      isLiveTrackingActive = true;
      notifyListeners();

      _liveLocationSubscription = _liveLocationService
          .getLivePositionStream()
          .listen((Position position) async {
        final LatLng nextRaw = LatLng(position.latitude, position.longitude);

        // =============================
        // فلترة jitter
        // =============================
        // إذا الحركة أقل من 5 متر → نتجاهلها
        // هذا يقلل:
        // - استهلاك الشبكة
        // - تحديثات الخريطة الزائدة
        // - إعادة حساب ETA بدون داعي
        if (currentDriverRawLatLng != null &&
            !_isSignificantMovement(currentDriverRawLatLng!, nextRaw)) {
          return;
        }

        // تحديث الموقع
        currentDriverRawLatLng = nextRaw;
        currentDriverLatLng = nextRaw;
        currentDriverVisualLatLng ??= nextRaw;

        // =============================
        // حفظ الموقع في Firestore
        // =============================
        try {
          await _tripRepository.saveDriverLocation(
            tripId: tripId,
            latitude: position.latitude,
            longitude: position.longitude,
          );
        } catch (e) {
          // لا نوقف التتبع بسبب خطأ في الشبكة
          debugPrint('⚠️ فشل حفظ الموقع: $e');
        }

        notifyListeners();

        // إبلاغ الكنترولر الرئيسي
        await onLocationUpdated(nextRaw);
      });
    } catch (e) {
      isLiveTrackingActive = false;
      debugPrint('⚠️ فشل تشغيل التتبع الحي: $e');
      notifyListeners();
    }
  }

  /*
  ======================================================================
  stopLiveDriverTracking
  ======================================================================
  */
  Future<void> stopLiveDriverTracking() async {
    await _liveLocationSubscription?.cancel();
    _liveLocationSubscription = null;
    isLiveTrackingActive = false;
    notifyListeners();
  }

  /*
  ======================================================================
  toggleLiveDriverTracking
  ======================================================================
  */
  Future<void> toggleLiveDriverTracking({required String tripId}) async {
    if (isLiveTrackingActive) {
      await stopLiveDriverTracking();
    } else {
      await startLiveDriverTracking(tripId: tripId);
    }
    notifyListeners();
  }

  /*
  ======================================================================
  updateVisualPosition

  الهدف:
  تحديث موقع الباص على الخريطة بشكل ناعم (animation)
  بدون إعادة رسم كامل
  ======================================================================
  */
  void updateVisualPosition(LatLng interpolatedLatLng) {
    currentDriverVisualLatLng = interpolatedLatLng;
    currentDriverLatLng = interpolatedLatLng;
    notifyListeners();
  }

  /*
  ======================================================================
  Helpers
  ======================================================================
  */

  bool _isSignificantMovement(LatLng oldPos, LatLng newPos) {
    return _distanceMeters(oldPos, newPos) >= _significantMovementMeters;
  }

  double _distanceMeters(LatLng a, LatLng b) {
    return Geolocator.distanceBetween(
      a.latitude,
      a.longitude,
      b.latitude,
      b.longitude,
    );
  }

  /*
  ======================================================================
  dispose
  ======================================================================
  */
  @override
  void dispose() {
    _liveLocationSubscription?.cancel();
    super.dispose();
  }
}

