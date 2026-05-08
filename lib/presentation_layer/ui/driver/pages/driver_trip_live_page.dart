// =============================================================
// الملف: driver_trip_live_page.dart
// الطبقة: Presentation Layer / Driver / pages
//
// المسؤولية:
// صفحة الرحلة الحية للسائق — composition + wiring فقط.
//
// هذه الصفحة مسؤولة عن:
// ١. تهيئة الكنترولر والاستماع لتحديثاته
// ٢. إدارة animation controllers (بطاقة الراكب + حركة الباص)
// ٣. تجميع الـ widgets وتمرير البيانات والـ callbacks لها
// ٤. التنقل (Navigation) بين الصفحات
//
// ما ليس من مسؤوليتها:
// - حساب حالات المحطات     ← TripLiveViewHelper
// - حساب bounds الخريطة    ← TripLiveMapHelper
// - عرض شاشة التحميل       ← TripLiveLoadingScreen
// - dialog إنهاء الرحلة    ← TripCompletedDialog
// - ألوان الـ feature      ← TripLiveColors
//
// [تعديل هذه النسخة]
// ─────────────────────────────────────────────────────────────
// 1) إبقاء منطق الرحلة كما هو بدون تغيير
// 2) إضافة foreground reaction لإشعارات الشات داخل صفحة الرحلة الحية
// 3) تتبع unread messages للراكب الحالي فقط
// 4) تصفير unread عند فتح صفحة الشات ثم الرجوع
//
// مهم:
// - هذا التعديل لا يفتح الشات تلقائيًا
// - لا يغيّر Firestore structure
// - لا يغيّر Cloud Functions
// - لا يغيّر منطق التشغيل الأساسي للرحلة
//
// ملاحظة:
// إظهار badge حمراء على أيقونة الشات داخل بطاقة الراكب يحتاج أيضًا
// تعديل trip_live_passenger_card.dart لأن الأيقونة نفسها تُرسم هناك.
// =============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter_weijhah_app/microservices/route_optimization_service/replanning_service.dart';
import 'package:flutter_weijhah_app/microservices/notification_service/live_trip_notification_listener_service.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/controllers/driver_trip_live_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/helpers/trip_live_map_helper.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/helpers/trip_live_view_helper.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_completed_dialog.dart';
//import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_colors.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_complete_pickup_section.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_dropoff_section.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_end_trip_button.dart';
//import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_eta_pill.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_loading_screen.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_next_stop_card.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_panel_header.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_passenger_card.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_progress_bar.dart';
//import 'package:flutter_weijhah_app/presentation_layer/ui/driver/trip_live/widgets/trip_live_top_nav.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/pages/live_trip_chat_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/live_trip_map_view.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/live_trip_shared_widgets.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/trip_card.dart';

import 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart'
    show TripPassengerStatuses;
import 'package:cloud_firestore/cloud_firestore.dart';

// =============================================================
// StatefulWidget — يحمل tripId و tripName و callback الإنهاء
// =============================================================
class DriverTripLivePage extends StatefulWidget {
  final String tripId;
  final String tripName;
  final String driverId;

  /// callback يُستدعى بعد إنهاء الرحلة بنجاح (اختياري)
  final Future<void> Function()? onTripCompleted;

  const DriverTripLivePage({
    super.key,
    required this.tripId,
    required this.driverId,
    this.tripName = 'رحلة  ',
    this.onTripCompleted,
  });

  @override
  State<DriverTripLivePage> createState() => _DriverTripLivePageState();
}

class _DriverTripLivePageState extends State<DriverTripLivePage>
    with TickerProviderStateMixin {
  // =============================================================
  // الكنترولر الرئيسي للرحلة
  // =============================================================
  late final DriverTripLiveController _ctrl;

  /// Listener حي للإشعارات أثناء فتح صفحة الرحلة الحية للسائق
  late final LiveTripNotificationListenerService _notifService;

  /// مرجع لـ GoogleMapController لتحريك الكاميرا عند تغيير المرحلة
  GoogleMapController? _mapCtrl;

  // =============================================================
  // Animation — بطاقة الراكب (slide + fade عند تغيير الراكب النشط)
  // =============================================================
  late final AnimationController _cardAnimCtrl;
  late final Animation<double> _cardSlide;
  late final Animation<double> _cardFade;

  // =============================================================
  // Animation — حركة الباص على الخريطة بين تحديثين للموقع
  // =============================================================
  late final AnimationController _busAnimCtrl;
  late Animation<double> _busAnim;

  /// الموقع المحسوب حركياً للباص (نتيجة interpolation)
  LatLng? _animatedDriverLatLng;

  /// الموقع السابق للباص (نقطة البداية في الـ interpolation)
  LatLng? _previousDriverLatLng;

  /// آخر راكب نشط — لاكتشاف تغيير الراكب وإعادة تشغيل animation البطاقة
  String _lastActivePassenger = '';

  /// آخر مرحلة معروفة — لاكتشاف لحظة الانتقال من pickup إلى dropoff
  String _lastKnownPhase = 'pickup';

  // =============================================================
  // unread messages للراكب الحالي
  // =============================================================

  /// Subscription حي لرسائل الراكب الحالي غير المقروءة
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _passengerUnreadSub;

  /// عدد الرسائل غير المقروءة القادمة من الراكب الحالي
  int _passengerUnreadCount = 0;

  /// آخر passengerId نراقب له unread
  String _listeningPassengerId = '';

  // =============================================================
  // Follow Mode — UI/UX فقط ، خاص بصفحة السائق
  // true  = الكاميرا تتبع الباص تلقائياً عند كل تحديث
  // false = الكاميرا حرّة (السائق حرّك يدوياً)
  // =============================================================
  bool _followMode = false;

  // =============================================================
  // initState
  // =============================================================
  @override
  void initState() {
    super.initState();

    // ── تهيئة animation بطاقة الراكب ──────────────────────────
    _cardAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _cardSlide = Tween<double>(begin: 18, end: 0).animate(
      CurvedAnimation(parent: _cardAnimCtrl, curve: Curves.easeOutCubic),
    );
    _cardFade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _cardAnimCtrl, curve: Curves.easeOut),
    );
    _cardAnimCtrl.forward();

    // ── تهيئة animation حركة الباص ────────────────────────────
    _busAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _busAnim = const AlwaysStoppedAnimation(1.0);
    _busAnimCtrl.addListener(_onBusAnimTick);

    // ── تهيئة الكنترولر والبدء بتحميل بيانات الرحلة ──────────
    _ctrl = DriverTripLiveController();
    _ctrl.tripId = widget.tripId;

    // تمرير driverId إلى الكنترولر
    _ctrl.driverId = widget.driverId;

    _lastKnownPhase = _ctrl.phase;
    _ctrl.addListener(_onControllerUpdate);
    _ctrl.initialize();

    // ───────────────────────────────────────────────────────────
    // تشغيل الاستماع الحي للإشعارات الخاصة بالسائق أثناء
    // وجوده داخل صفحة الرحلة الحية
    // ───────────────────────────────────────────────────────────
    _notifService = LiveTripNotificationListenerService();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // بدء مراقبة unread للراكب الحالي بعد أول frame
      _listenToCurrentPassengerUnreadMessages();

      _notifService.start(
        context: context,
        userId: widget.driverId,
        contextType: LiveTripListenerContextType.driverTripLive,
        currentTripId: widget.tripId,
        replayExistingUnread: false,
        autoMarkNonActionAsRead: true,
        callbacks: LiveTripNotificationCallbacks(
          // ⏰ تذكير قبل الرحلة
          onDriverTripReminder: (context, event) async {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  event.body.isNotEmpty ? event.body : event.title,
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
              ),
            );
            return true;
          },

          // 🚀 حان وقت بدء الرحلة
          onDriverTripStartNow: (context, event) async {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  event.body.isNotEmpty ? event.body : event.title,
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
              ),
            );
            return true;
          },

          // ⚠️ تنبيه التأخر
          onDriverLateWarning: (context, event) async {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  event.body.isNotEmpty ? event.body : event.title,
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 5),
                backgroundColor: const Color(0xFFC62828),
              ),
            );
            return true;
          },

          // 🔁 إعادة التخطيط
          onReplanningDone: (context, event) async {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  event.body.isNotEmpty ? event.body : event.title,
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
              ),
            );
            return true;
          },

          // 💬 رسالة شات جديدة
          //
          // طالما السائق داخل صفحة الرحلة الحية:
          // - نظهر إشعارًا علويًا فقط
          // - لا نفتح الشات تلقائيًا
          onChatMessage: (context, event) async {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  event.title.isNotEmpty
                      ? event.title
                      : 'لديك رسالة جديدة من أحد الركاب',
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
            return true;
          },
        ),
      );
    });
  }

  // =============================================================
  // _onBusAnimTick
  // =============================================================
  void _onBusAnimTick() {
    if (!mounted) return;

    final t = _busAnim.value;
    final from = _previousDriverLatLng;
    final to = _ctrl.currentDriverLatLng;

    if (from == null || to == null) return;

    setState(() {
      _animatedDriverLatLng = TripLiveMapHelper.interpolatePosition(
        from: from,
        to: to,
        t: t,
      );
    });
  }

  // =============================================================
  // _onControllerUpdate
  // =============================================================
  void _onControllerUpdate() {
    if (!mounted) return;

    // ── تحديث موقع الباص ──────────────────────────────────────
    final newPos = _ctrl.currentDriverLatLng;

    if (newPos != null) {
      final currentShown = _animatedDriverLatLng ?? newPos;

      final hasMoved = _animatedDriverLatLng == null ||
          currentShown.latitude != newPos.latitude ||
          currentShown.longitude != newPos.longitude;

      if (hasMoved) {
        _previousDriverLatLng = currentShown;

        _busAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(parent: _busAnimCtrl, curve: Curves.easeInOutCubic),
        );

        _busAnimCtrl.forward(from: 0);

        // تحريك الكاميرا مشروط بـ followMode — UI/UX فقط
        if (_followMode) {
          _mapCtrl?.animateCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: newPos,
                zoom: 17,
                tilt: 50,
                bearing: _bearingToCurrentStop(newPos),
              ),
            ),
          );
        }
      }
    }

    // ── اكتشاف تغيير الراكب النشط → إعادة تشغيل animation البطاقة
    final activePassenger = _ctrl.phase == 'pickup'
        ? (_currentPickupStop?.passengerId ?? '')
        : (_currentDropoffStationPassengers.isNotEmpty
            ? (_currentDropoffStationPassengers.first.passengerId as String? ??
                '')
            : '');

    if (activePassenger != _lastActivePassenger && activePassenger.isNotEmpty) {
      _lastActivePassenger = activePassenger;
      _cardAnimCtrl.forward(from: 0);
    }

    // ── مراقبة unread للراكب الجاري عرضه
    if (activePassenger.isNotEmpty &&
        activePassenger != _listeningPassengerId) {
      _listeningPassengerId = activePassenger;
      _listenToCurrentPassengerUnreadMessages();
    }

    // ── اكتشاف الانتقال من pickup إلى dropoff → fit الخريطة ───
    if (_lastKnownPhase != _ctrl.phase) {
      _lastKnownPhase = _ctrl.phase;

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future.delayed(const Duration(milliseconds: 250));
        if (mounted) {
          await _fitMapToCurrentRoute();
        }
      });
    }
  }

  // =============================================================
  // مراقبة unread للراكب الحالي فقط
  //
  // مسار الشات الصحيح:
  // trips/{tripId}/chats/{passengerId}/messages
  // =============================================================
  void _listenToCurrentPassengerUnreadMessages() {
    _passengerUnreadSub?.cancel();

    final passengerId = _ctrl.phase == 'pickup'
        ? (_currentPickupStop?.passengerId ?? '')
        : (_currentDropoffStationPassengers.isNotEmpty
            ? (_currentDropoffStationPassengers.first.passengerId as String? ??
                '')
            : '');

    if (passengerId.isEmpty) {
      if (mounted) setState(() => _passengerUnreadCount = 0);
      return;
    }

    _passengerUnreadSub = FirebaseFirestore.instance
        .collection('trips')
        .doc(_ctrl.tripId)
        .collection('chats')
        .doc(passengerId)
        .collection('messages')
        .where('senderRole', isEqualTo: 'PASSENGER')
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      setState(() => _passengerUnreadCount = snap.docs.length);
    });
  }

  // =============================================================
  // تصفير unread للراكب بعد فتح صفحة الشات
  // =============================================================
  Future<void> _clearPassengerUnreadMessages(String passengerId) async {
    try {
      final db = FirebaseFirestore.instance;

      final snap = await db
          .collection('trips')
          .doc(_ctrl.tripId)
          .collection('chats')
          .doc(passengerId)
          .collection('messages')
          .where('senderRole', isEqualTo: 'PASSENGER')
          .where('isRead', isEqualTo: false)
          .get();

      final batch = db.batch();

      for (final doc in snap.docs) {
        batch.update(doc.reference, {'isRead': true});
      }

      // نحذف إشعارات chatMessage الخاصة بهذه الرحلة من notifications/
      // حتى يتزامن الجرس مع حالة الشات الفعلية بعد الفتح
      final notifSnap = await db
          .collection('notifications')
          .where('userId', isEqualTo: widget.driverId)
          .where('type', isEqualTo: 'chatMessage')
          .where('referenceId', isEqualTo: _ctrl.tripId)
          .get();

      for (final doc in notifSnap.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
    } catch (_) {}
  }

  // =============================================================
  // dispose
  // =============================================================
  @override
  void dispose() {
    _passengerUnreadSub?.cancel();
    _notifService.dispose();
    _ctrl.removeListener(_onControllerUpdate);
    _ctrl.dispose();
    _cardAnimCtrl.dispose();
    _busAnimCtrl.removeListener(_onBusAnimTick);
    _busAnimCtrl.dispose();
    super.dispose();
  }

  // =============================================================
  // Computed Properties
  // =============================================================

  List<dynamic> get _pickupStops => TripLiveViewHelper.pickupStops(
        currentReplannedStops: _ctrl.currentReplannedStops,
        optimizedStops: _ctrl.optimizedStops,
      );

  List<dynamic> get _dropoffStops => TripLiveViewHelper.dropoffStops(
        currentDropoffStops: _ctrl.currentDropoffStops,
      );

  List<ReplanningStopState> get _allPickupStates =>
      TripLiveViewHelper.allPickupStates(
        tripStopStates: _ctrl.tripStopStates,
      );

  int get _totalPickupCount => _allPickupStates.length;

  bool get _allPickupsHandled => TripLiveViewHelper.allPickupsHandled(
        tripStopStates: _ctrl.tripStopStates,
      );

  dynamic get _currentPickupStop => TripLiveViewHelper.currentPickupStop(
        pickupStopsList: _pickupStops,
        tripStopStates: _ctrl.tripStopStates,
        currentStopId: _ctrl.currentStopId,
      );

  dynamic get _nextPickupStop => TripLiveViewHelper.nextPickupStop(
        pickupStopsList: _pickupStops,
        tripStopStates: _ctrl.tripStopStates,
        currentStopId: _ctrl.currentStopId,
      );

  bool get _allPickupsDone => _allPickupsHandled;

  bool get _showCompletePickupBtn =>
      _ctrl.phase == 'pickup' &&
      _allPickupsHandled &&
      _ctrl.currentDropoffStops.isEmpty;

  List<Map<String, dynamic>> get _groupedDropoffStations =>
      TripLiveViewHelper.groupedDropoffStations(
        dropoffStopsList: _dropoffStops,
        tripStopStates: _ctrl.tripStopStates,
      );

  List<dynamic> get _currentDropoffStationPassengers =>
      TripLiveViewHelper.currentDropoffStationPassengers(
        stations: _groupedDropoffStations,
        currentStopId: _ctrl.currentStopId,
      );

  bool get _allDropoffsDone => TripLiveViewHelper.allDropoffsDone(
        tripStopStates: _ctrl.tripStopStates,
      );

  int get _boardedCount => TripLiveViewHelper.boardedCount(
        tripStopStates: _ctrl.tripStopStates,
      );

  int get _noShowCount => TripLiveViewHelper.noShowCount(
        tripStopStates: _ctrl.tripStopStates,
      );

  bool get _isBusy =>
      _ctrl.isLoading || _ctrl.isEtaRefreshing || _ctrl.isOptimizingRoute;

  // =============================================================
  // UI Helpers
  // =============================================================

  String _arabicLabel(dynamic stop) => TripLiveViewHelper.arabicLabel(
        stop: stop,
        pickupStopsList: _pickupStops,
        dropoffStopsList: _dropoffStops,
      );

  String _initialFromPassenger(String passengerId) =>
      TripLiveViewHelper.initialFromPassenger(
        passengerId: passengerId,
        passengerNames: _ctrl.passengerNames,
      );

  String _passengerName(String passengerId) => TripLiveViewHelper.passengerName(
        passengerId: passengerId,
        passengerNames: _ctrl.passengerNames,
      );

  ReplanningStopState? _stateOf(
    String passengerId, {
    String stopType = 'pickup',
  }) =>
      TripLiveViewHelper.stateOf(
        tripStopStates: _ctrl.tripStopStates,
        passengerId: passengerId,
        stopType: stopType,
      );

  // =============================================================
  // _fitMapToCurrentRoute
  // =============================================================
  Future<void> _fitMapToCurrentRoute() async {
    final stops = _ctrl.phase == 'dropoff'
        ? _ctrl.currentDropoffStops
            .where((s) => s.stopType == 'dropoff')
            .toList()
        : _ctrl.currentReplannedStops
            .where((s) => s.stopType == 'pickup')
            .toList();

    await TripLiveMapHelper.fitMapToCurrentRoute(
      mapCtrl: _mapCtrl,
      phase: _ctrl.phase,
      driverLatLng: _ctrl.currentDriverVisualLatLng ??
          _ctrl.currentDriverRawLatLng ??
          _ctrl.currentDriverLatLng,
      stops: stops,
    );
  }

  // =============================================================
  // Follow Mode Helpers — UI/UX فقط
  // =============================================================

  /// حساب اتجاه الباص نحو المحطة الحالية (بدرجات)
  /// إذا لم يتوفر موقع المحطة → bearing = 0
  double _bearingToCurrentStop(LatLng from) {
    final stopLatLng = _ctrl.currentStopLatLng;
    if (stopLatLng == null) return 0;
    final dLat = stopLatLng.latitude - from.latitude;
    final dLng = stopLatLng.longitude - from.longitude;
    if (dLat == 0 && dLng == 0) return 0;
    // atan2 باستخدام dart:math
    final angle = _atan2Deg(dLng, dLat);
    return (angle + 360) % 360;
  }

  double _atan2Deg(double y, double x) {
    const pi = 3.141592653589793;
    if (x == 0) return y > 0 ? 90 : -90;
    final rad = y / x;
    double deg = rad * (180 / pi);
    if (x < 0) deg += y >= 0 ? 180 : -180;
    return deg;
  }

  /// عند ضغط زر Follow: شغّل followMode وحرّك الكاميرا فوراً
  void _onDriverFollowTap() {
    setState(() => _followMode = true);
    final pos = _animatedDriverLatLng ??
        _ctrl.currentDriverVisualLatLng ??
        _ctrl.currentDriverLatLng;
    if (pos == null || _mapCtrl == null) return;
    _mapCtrl!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: pos,
          zoom: 17,
          tilt: 50,
          bearing: _bearingToCurrentStop(pos),
        ),
      ),
    );
  }

  /// عند تحريك الخريطة يدوياً: أوقف Follow Mode
  void _onDriverCameraMove(CameraPosition _) {
    if (_followMode) {
      setState(() => _followMode = false);
    }
  }

  // =============================================================
  // build
  // =============================================================
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        if (_ctrl.isLoading && _ctrl.currentStopId.isEmpty) {
          return TripLiveLoadingScreen(statusMessage: _ctrl.statusMessage);
        }

        final curStop = _currentPickupStop;
        final nxtStop = _nextPickupStop;

        final curStatus = curStop != null
            ? (_stateOf(curStop.passengerId, stopType: 'pickup')?.status ??
                TripPassengerStatuses.pending)
            : null;

        final bool isArrived = curStatus == TripPassengerStatuses.arrived;

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: TripLiveColors.white,
            body: Stack(
              children: [
                Positioned.fill(
                  child: LiveTripMapView(
                    initialTarget: _animatedDriverLatLng ??
                        _ctrl.currentDriverVisualLatLng ??
                        _ctrl.currentDriverRawLatLng ??
                        _ctrl.currentDriverLatLng ??
                        _ctrl.currentStopLatLng ??
                        const LatLng(21.543333, 39.172779), // Jeddah fallback
                    markers: _ctrl.mapService.markers,
                    polylines: _ctrl.mapService.polylines,
                    isOptimizingRoute: _ctrl.isOptimizingRoute,
                    onCameraMove: _onDriverCameraMove,
                    onMapCreated: (controller) {
                      _mapCtrl = controller;
                      WidgetsBinding.instance.addPostFrameCallback((_) async {
                        if (!mounted) return;
                        await Future.delayed(const Duration(milliseconds: 250));
                        await _fitMapToCurrentRoute();
                      });
                    },
                  ),
                ),

                // ── Follow Mode Button — خاص بالسائق فقط ────────────────
                Positioned(
                  bottom: MediaQuery.of(context).size.height * 0.45 + 12,
                  right: 16,
                  child: _DriverFollowModeButton(
                    isActive: _followMode,
                    onTap: _onDriverFollowTap,
                  ),
                ),

                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LiveTripTopNav(
                    title: widget.tripName,
                    subtitle: _ctrl.phase == 'pickup'
                        ? 'مرحلة الالتقاط'
                        : 'مرحلة الإنزال',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                ),

                Positioned(
                  top: MediaQuery.of(context).padding.top + 80,
                  left: 20,
                  right: 20,
                  child: LiveTripEtaPill(
                    etaText: _ctrl.currentEtaText,
                    stopName: _ctrl.phase == 'pickup'
                        ? (_currentPickupStop != null
                            ? _arabicLabel(_currentPickupStop)
                            : 'اكتمل الالتقاط')
                        : (_ctrl.currentStopLabel.isNotEmpty &&
                                _ctrl.currentStopLabel != 'لا توجد محطة حالية' &&
                                _ctrl.currentStopLabel !=
                                    'لم يتم تحميل المحطة بعد')
                            ? _ctrl.currentStopLabel
                            : (_ctrl.currentDropoffStops.isNotEmpty
                                ? _arabicLabel(_ctrl.currentDropoffStops.first)
                                : 'اكتمل الإنزال'),
                    isBusy: _isBusy,
                  ),
                ),

                DraggableScrollableSheet(
                  initialChildSize: 0.45,
                  minChildSize: 0.12,
                  maxChildSize: 0.88,
                  snap: true,
                  snapSizes: const [0.12, 0.45, 0.88],
                  builder: (context, scrollCtrl) {
                    return Container(
                      decoration: const BoxDecoration(
                        color: TripLiveColors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x1A000000),
                            blurRadius: 24,
                            offset: Offset(0, -4),
                          ),
                        ],
                      ),
                      child: ListView(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                        children: [
                          Center(
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 10),
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: TripLiveColors.border,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),

                          TripLiveProgressBar(
                            phase: _ctrl.phase,
                            pickupStops: _pickupStops,
                            dropoffStations: _groupedDropoffStations,
                            currentStopId: _ctrl.currentStopId,
                            currentPickupStop: _currentPickupStop,
                            tripStopStates: _ctrl.tripStopStates,
                          ),

                          const SizedBox(height: 14),

                          if (_ctrl.phase == 'pickup') ...[
                            TripLivePanelHeader(
                              phase: _ctrl.phase,
                              totalPickupCount: _totalPickupCount,
                              boardedCount: _boardedCount,
                              noShowCount: _noShowCount,
                            ),

                            const SizedBox(height: 12),

                            if (curStop != null && !_showCompletePickupBtn) ...[
                              TripLivePassengerCard(
                                stop: curStop,
                                isArrived: isArrived,
                                slideAnimation: _cardSlide,
                                fadeAnimation: _cardFade,
                                cardAnimCtrl: _cardAnimCtrl,
                                passengerName: _passengerName(curStop.passengerId),
                                passengerInitial:
                                    _initialFromPassenger(curStop.passengerId),
                                stopLabel: _arabicLabel(curStop),
                                onCall: () => _callPassenger(curStop.passengerId),
                                onChat: () => _openChatPage(curStop.passengerId),

                                // ملاحظة:
                                // إذا كان TripLivePassengerCard يدعم لاحقًا
                                // hasUnreadMessage / unreadCount
                                // مرري هنا:
                                // hasUnreadMessage: _passengerUnreadCount > 0,
                                // unreadCount: _passengerUnreadCount,
                                //
                                // لكن لم نضفها الآن حتى لا نكسر توقيع الودجت الحالي.
                                onArrived: () => _ctrl
                                    .passengerActionsController
                                    .markStopArrived(
                                  tripId: _ctrl.tripId,
                                  phase: _ctrl.phase,
                                  planVersion: _ctrl.planVersion,
                                  passengerId: curStop.passengerId,
                                  tripStopStates: _ctrl.tripStopStates,
                                ),
                                onBoarded: () => _ctrl
                                    .passengerActionsController
                                    .markPassengerBoarded(
                                  tripId: _ctrl.tripId,
                                  phase: _ctrl.phase,
                                  planVersion: _ctrl.planVersion,
                                  passengerId: curStop.passengerId,
                                  tripStopStates: _ctrl.tripStopStates,
                                ),
                                onNoShow: () => _ctrl
                                    .passengerActionsController
                                    .markPassengerNoShowAndReplan(
                                  tripId: _ctrl.tripId,
                                  phase: _ctrl.phase,
                                  planVersion: _ctrl.planVersion,
                                  passengerId: curStop.passengerId,
                                  tripStopStates: _ctrl.tripStopStates,
                                ),
                              ),

                              if (!isArrived &&
                                  nxtStop != null &&
                                  !_showCompletePickupBtn) ...[
                                const SizedBox(height: 10),
                                TripLiveNextStopCard(
                                  passengerInitial:
                                      _initialFromPassenger(nxtStop.passengerId),
                                  stopLabel: _arabicLabel(nxtStop),
                                ),
                              ],
                            ],

                            if (_showCompletePickupBtn) ...[
                              const SizedBox(height: 20),
                              TripLiveCompletePickupSection(
                                boardedCount: _boardedCount,
                                noShowCount: _noShowCount,
                                totalPickupCount: _totalPickupCount,
                                onCompletePickup: _onCompletePickup,
                              ),
                            ],
                          ],

                          if (_ctrl.phase == 'dropoff') ...[
                            if (_dropoffStops.isNotEmpty)
                              TripLiveDropoffSection(
                                stations: _groupedDropoffStations,
                                totalPassengers: _dropoffStops.length,
                                currentStopId: _ctrl.currentStopId,
                                getPassengerName: (id) => _passengerName(id),
                                getPassengerInitial: (id) =>
                                    _initialFromPassenger(id),
                                getStopLabel: (stop) => _arabicLabel(stop),
                                onStationArrived: _onDropoffStationArrived,
                              ),

                            if (_allDropoffsDone) ...[
                              const SizedBox(height: 20),
                              TripLiveEndTripButton(
                                onEndTrip: _onEndTrip,
                              ),
                            ],
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =============================================================
  // Actions
  // =============================================================

  Future<void> _onCompletePickup() async {
    await _ctrl.passengerActionsController.completePickupAndBuildDropoff(
      tripId: _ctrl.tripId,
      phase: _ctrl.phase,
      planVersion: _ctrl.planVersion,
      tripStopStates: _ctrl.tripStopStates,
    );
  }

  Future<void> _onDropoffStationArrived(List<dynamic> stops) async {
    for (final stop in stops) {
      await _ctrl.passengerActionsController.markPassengerDroppedOff(
        tripId: _ctrl.tripId,
        phase: _ctrl.phase,
        planVersion: _ctrl.planVersion,
        passengerId: stop.passengerId as String,
        tripStopStates: _ctrl.tripStopStates,
      );
    }
  }

  Future<void> _onEndTrip() async {
    await _ctrl.completeTripInFirestore();

    final bool didCompleteSuccessfully =
        _ctrl.statusMessage == 'تم إنهاء الرحلة';

    if (!didCompleteSuccessfully) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _ctrl.statusMessage.isNotEmpty
                ? _ctrl.statusMessage
                : 'تعذر إنهاء الرحلة حالياً',
          ),
          backgroundColor: const Color(0xFFC62828),
        ),
      );
      return;
    }

    await widget.onTripCompleted?.call();

    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const TripCompletedDialog(),
    );

    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  /// فتح صفحة الشات مع راكب بعينه
  void _openChatPage(String passengerId) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => LiveTripChatPage(
          tripId: _ctrl.tripId,
          currentUserId: widget.driverId,
          targetId: passengerId,
          role: ChatRole.driver,
          targetPhone: _ctrl.passengerPhones[passengerId],
        ),
        transitionsBuilder: (_, animation, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          )),
          child: child,
        ),
      ),
    ).then((_) async {
      await _clearPassengerUnreadMessages(passengerId);
      if (mounted) setState(() => _passengerUnreadCount = 0);
    });
  }

  Future<void> _callPassenger(String passengerId) async {
    final phone = _ctrl.passengerPhones[passengerId] ?? '';

    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الجوال غير متوفر')),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone);

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}

// =============================================================
// زر Follow Mode — خاص بصفحة السائق فقط
// يظهر فوق خريطة السائق في الزاوية اليمنى السفلى
// لا يحتوي على أي منطق أعمال — فقط setState + animateCamera
// =============================================================
class _DriverFollowModeButton extends StatelessWidget {
  final bool isActive;
  final VoidCallback onTap;

  const _DriverFollowModeButton({
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: anim,
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: GestureDetector(
        key: ValueKey(isActive),
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0xFF0F172A)
                : Colors.white.withOpacity(0.95),
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
            border: isActive
                ? null
                : Border.all(
                    color: const Color(0xFFE2E8F0),
                    width: 1.2,
                  ),
          ),
          child: Icon(
            isActive ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded,
            size: 22,
            color: isActive ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}
