// ╔══════════════════════════════════════════════════════════════════════╗
// ║  صفحة تتبع الرحلة الحية للراكب (Tracking Page)                     ║
// ║  ─────────────────────────────────────────────────────────────────── ║
// ║  هذه الصفحة هي المسؤولة عن عرض واجهة التتبع للراكب أثناء الرحلة. ║
// ║                                                                    ║
// ║  الغرض من الصفحة:                                                  ║
// ║    1) عرض الخريطة الحية (Google Maps) لموقع السائق ومسار الرحلة. ║
// ║    2) التزامن اللحظي للبيانات عبر (UserLiveTripController).        ║
// ║    3) عرض إشعارات ورسائل داخلية (BottomSheet) للدردشة مع السائق.   ║
// ║    4) إدارة حالة الرحلة (مقبولة، جارية، مكتملة) للراكب الحالي.     ║
// ║                                                                    ║
// ║  المكونات الرئيسية:                                                ║
// ║    - TrackingMapController: يدير حركة الخريطة والعلامات (Markers)║
// ║    - BottomSheet: واجهة تفاعلية منزلقة لعرض التفاصيل               ║
// ║    - Chat Integration: مراقبة الرسائل غير المقروءة للتنبيه       ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/controllers/user_live_trip_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/helpers/tracking_overlay_presenter.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/helpers/map_display_state.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/services/tracking_map_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/widgets/passenger_trip_widgets.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/pages/live_trip_chat_page.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/live_trip_map_view.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/live_trip_shared_widgets.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/live_trip_notifications_widget.dart';
import 'package:flutter_weijhah_app/data/models/user_live_trip_models.dart';

// ======================================================================
// الصفحة الرئيسية
// ======================================================================
class TrackingPage extends StatefulWidget {
  final String tripId;
  final String bookingId;
  final String userId;

  const TrackingPage({
    super.key,
    required this.tripId,
    required this.bookingId,
    required this.userId,
  });

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage>
    with SingleTickerProviderStateMixin {
  // ──────────────────────────────────────────────────────────────────────
  // الكنترولرات
  // ──────────────────────────────────────────────────────────────────────

  /// مصدر الحقيقة لبيانات الرحلة
  late final UserLiveTripController _ctrl;

  /// مسؤول عن الخريطة والـ animation
  late final TrackingMapController _mapCtrl;

  // ──────────────────────────────────────────────────────────────────────
  // حماية dialog الإلغاء من التكرار
  // ──────────────────────────────────────────────────────────────────────
  bool _isConfirmingCancel = false;

  // ──────────────────────────────────────────────────────────────────────
  // عداد الرسائل غير المقروءة من السائق
  // ──────────────────────────────────────────────────────────────────────
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _driverUnreadSub;
  int _driverUnreadCount = 0;

  @override
  void initState() {
    super.initState();

    // تهيئة كنترولر البيانات
    _ctrl = UserLiveTripController();
    _ctrl.initialize(
      tripId: widget.tripId,
      bookingId: widget.bookingId,
      userId: widget.userId,
    );

    // تهيئة كنترولر الخريطة
    _mapCtrl = TrackingMapController(
      onMapUpdated: () {
        if (mounted) setState(() {});
      },
    );
    _mapCtrl.initAnimation(this);

    // ربط: عند كل تحديث من الكنترولر → حدّث الخريطة
    _ctrl.addListener(_onControllerChanged);

    // بدء الاستماع للرسائل غير المقروءة من السائق
    _listenToDriverUnreadMessages();
  }

  @override
  void dispose() {
    _driverUnreadSub?.cancel();
    _ctrl.removeListener(_onControllerChanged);
    _ctrl.dispose();
    _mapCtrl.dispose();
    super.dispose();
  }

  // ──────────────────────────────────────────────────────────────────────
  // مزامنة الخريطة مع الكنترولر
  // ──────────────────────────────────────────────────────────────────────
  void _onControllerChanged() {
    _mapCtrl.sync(_ctrl);
  }

  // ──────────────────────────────────────────────────────────────────────
  // الاستماع لعدد الرسائل غير المقروءة من السائق
  //
  // مهم:
  // المسار الصحيح للشات حسب LiveTripChatPage هو:
  // trips/{tripId}/chats/{passengerId}/messages
  // والراكب الحالي = widget.userId
  // ──────────────────────────────────────────────────────────────────────
  void _listenToDriverUnreadMessages() {
    _driverUnreadSub?.cancel();

    _driverUnreadSub = FirebaseFirestore.instance
        .collection('trips')
        .doc(widget.tripId)
        .collection('chats')
        .doc(widget.userId)
        .collection('messages')
        .where('senderRole', isEqualTo: 'DRIVER')
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;

      int count = 0;
      for (final doc in snap.docs) {
        final data = doc.data();
        final deletedFor = List<String>.from(data['deletedFor'] ?? const []);
        if (!deletedFor.contains(widget.userId)) {
          count++;
        }
      }

      setState(() => _driverUnreadCount = count);
    });
  }

  // ──────────────────────────────────────────────────────────────────────
  // تصفير unread للرسائل القادمة من السائق بعد فتح الشات
  // ──────────────────────────────────────────────────────────────────────
  Future<void> _clearDriverUnreadMessages() async {
    try {
      final db = FirebaseFirestore.instance;

      // 1) تعليم رسائل السائق كمقروءة داخل مسار الشات الصحيح
      final snap = await db
          .collection('trips')
          .doc(widget.tripId)
          .collection('chats')
          .doc(widget.userId)
          .collection('messages')
          .where('senderRole', isEqualTo: 'DRIVER')
          .where('isRead', isEqualTo: false)
          .get();

      final batch = db.batch();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'isRead': true});
      }

      // 2) حذف إشعارات chatMessage الخاصة بهذه الرحلة
      final notifSnap = await db
          .collection('notifications')
          .where('userId', isEqualTo: widget.userId)
          .where('type', isEqualTo: 'chatMessage')
          .where('referenceId', isEqualTo: widget.tripId)
          .get();

      for (final doc in notifSnap.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
    } catch (_) {}
  }

  // ──────────────────────────────────────────────────────────────────────
  // فتح صفحة الدردشة
  // ──────────────────────────────────────────────────────────────────────
  void _openChat() {
    final trip = _ctrl.trip;
    if (trip == null) return;

    if (!_ctrl.isDriverHeadingToUser) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ستظهر الدردشة عندما يصبح السائق متجهاً إليك.'),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (ctx, a1, a2) => LiveTripChatPage(
          tripId: trip.tripId,
          currentUserId: widget.userId,
          targetId: trip.driverId,
          role: ChatRole.passenger,
          canChatStream: _ctrl.isDriverHeadingToUserStream,
          initialCanChat: _ctrl.isDriverHeadingToUser,
          targetPhone: _ctrl.driverPhone,
        ),
        transitionsBuilder: (ctx, anim, _, child) => SlideTransition(
          position:
              Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
                  .animate(
            CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    ).then((_) async {
      await _clearDriverUnreadMessages();
      if (mounted) setState(() => _driverUnreadCount = 0);
    });
  }

  // ──────────────────────────────────────────────────────────────────────
  // الاتصال بالسائق
  // ──────────────────────────────────────────────────────────────────────
  Future<void> _callDriver() async {
    final phone = _ctrl.driverPhone;
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم السائق غير متوفر حالياً')),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  // ──────────────────────────────────────────────────────────────────────
  // إلغاء الحجز — Dialog تأكيد ثم Dialog نجاح
  // ──────────────────────────────────────────────────────────────────────
  Future<void> _onCancelTap() async {
    if (_isConfirmingCancel) return;
    setState(() => _isConfirmingCancel = true);

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _CancelConfirmDialog(),
    );

    if (!mounted) return;
    setState(() => _isConfirmingCancel = false);
    if (confirmed != true) return;

    final success = await _ctrl.cancelCurrentBooking();
    if (!mounted) return;

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر إلغاء الحجز، حاول مرة أخرى.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _CancelSuccessDialog(),
    );

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return LiveTripNotificationsWidget(
      type: LiveTripNotificationsWidgetType.passengerTracking,
      userId: widget.userId,
      tripId: widget.tripId,
      bookingId: widget.bookingId,

      // نترك معظم الأنواع على السلوك الافتراضي الموحد القادم من:
      // NotificationCatalog + LiveTripNotificationsWidget
      //
      // ونضيف فقط السلوك المحلي الذي تحتاجه الصفحة نفسها
      // بعد اكتمال العرض، مثل الخروج من الصفحة عند:
      // - إلغاء الحجز
      // - تسجيل عدم الحضور
      callbacks: LiveTripNotificationsWidgetCallbacks(
        onBookingCancelled: (event) async {
          if (mounted) {
            Navigator.pop(context, true);
          }
        },
        onPickupSkippedNoShow: (event) async {
          if (mounted) {
            Navigator.pop(context, true);
          }
        },
      ),

      child: Directionality(
        textDirection: TextDirection.rtl,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            if (_ctrl.isLoading) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (_ctrl.errorMessage != null) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _ctrl.errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFC62828)),
                    ),
                  ),
                ),
              );
            }

            final mapState = MapDisplayResolver.resolve(_ctrl);
            final overlayData = TrackingOverlayPresenter.resolve(_ctrl);
            final initialTarget = _mapCtrl.resolveInitialCameraTarget(_ctrl);

            return Scaffold(
              body: Stack(
                children: [
                  LiveTripMapView(
                    initialTarget: initialTarget,
                    markers: _mapCtrl.markers,
                    polylines: _mapCtrl.polylines,
                    onMapCreated: _mapCtrl.onMapCreated,
                    bottomReservedFraction: 0.2,
                  ),

                  if (MapDisplayResolver.showOverlay(mapState))
                    _OverlayLayer(data: overlayData),

                  LiveTripTopNav(
                    title: 'تتبع الرحلة',
                    onBack: () => Navigator.pop(context),
                  ),

                  _BottomSheet(
                    ctrl: _ctrl,
                    isConfirmingCancel: _isConfirmingCancel,
                    onCancelTap: _onCancelTap,
                    onChatTap: _openChat,
                    onCallTap: _callDriver,
                    driverUnreadCount: _driverUnreadCount,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}


class _OverlayLayer extends StatelessWidget {
  final TrackingOverlayData data;

  const _OverlayLayer({required this.data});

  @override
  Widget build(BuildContext context) {
    final mapAreaBottom = MediaQuery.of(context).size.height * 0.2;

    return Stack(
      children: [
        Positioned.fill(
          bottom: mapAreaBottom,
          child: IgnorePointer(
            child: Container(
              color: Colors.black.withOpacity(0.35),
            ),
          ),
        ),
        Positioned.fill(
          bottom: mapAreaBottom,
          child: MapDimOverlay(
            icon: data.icon,
            iconColor: data.iconColor,
            title: data.title,
            description: data.description,
            dimBackground: false,
          ),
        ),
      ],
    );
  }
}

class _BottomSheet extends StatelessWidget {
  final UserLiveTripController ctrl;
  final bool isConfirmingCancel;
  final VoidCallback onCancelTap;
  final VoidCallback onChatTap;
  final VoidCallback onCallTap;
  final int driverUnreadCount;

  const _BottomSheet({
    required this.ctrl,
    required this.isConfirmingCancel,
    required this.onCancelTap,
    required this.onChatTap,
    required this.onCallTap,
    required this.driverUnreadCount,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.2,
      maxChildSize: 0.88,
      snap: true,
      snapSizes: const [0.2, 0.55, 0.88],
      builder: (context, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 20,
                offset: Offset(0, -5),
              ),
            ],
          ),
          child: SingleChildScrollView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
            child: Column(
              children: [
                const LiveTripDragHandle(),

                if (!(ctrl.booking?.rideStatus == RideStatus.boarded &&
                    ctrl.trip?.routePhase == 'pickup'))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LiveTripEtaPill(etaText: ctrl.displayedEtaText),
                  ),

                const SizedBox(height: 12),

                PassengerStatusBanner(
                  message: ctrl.isTripActive
                      ? (ctrl.showLiveMap
                          ? ctrl.currentStepLabel
                          : ctrl.waitingMessage)
                      : 'الرحلة لم تبدأ بعد',
                  isActive: ctrl.isTripActive && ctrl.showLiveMap,
                ),

                const SizedBox(height: 24),
                const Divider(color: AppColors.divider),
                const SizedBox(height: 16),

                PassengerDriverCard(
                  driverName: ctrl.driver?.fullName.trim().isNotEmpty == true
                      ? ctrl.driver!.fullName
                      : 'السائق',
                  rating: ctrl.driver?.ratingAverage ?? 0.0,
                  canChat: ctrl.isDriverHeadingToUser,
                  hasUnreadMessage: driverUnreadCount > 0,
                  unreadCount: driverUnreadCount,
                  onChatTap: onChatTap,
                  onCallTap: onCallTap,
                ),

                const SizedBox(height: 24),

                if (ctrl.isBookingConfirmed)
                  PassengerCancelButton(
                    isLoading: ctrl.isCancelling || isConfirmingCancel,
                    onTap: (ctrl.isCancelling || isConfirmingCancel)
                        ? null
                        : onCancelTap,
                  ),

                if (ctrl.isBookingCancelled)
                  const PassengerCancelledBanner(),

                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CancelConfirmDialog extends StatelessWidget {
  const _CancelConfirmDialog();

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFFFEF2F2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_rounded,
                  color: Color(0xFFDC2626),
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'إلغاء الحجز',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'هل أنت متأكد من رغبتك في إلغاء الحجز؟\nلا يمكن التراجع عن هذا الإجراء.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF64748B),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'نعم، إلغاء الحجز',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF64748B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'لا، تراجع',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CancelSuccessDialog extends StatelessWidget {
  const _CancelSuccessDialog();

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F172A),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 42,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'تم إلغاء الحجز',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'تم إلغاء حجزك بنجاح.\nسيتم تحديث بيانات الرحلة تلقائياً.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF64748B),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'العودة إلى رحلاتي',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}