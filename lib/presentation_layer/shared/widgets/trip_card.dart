


import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../../data/models/trip_item.dart';
import '../theme/app_theme.dart';
import '../pages/location_picker_page.dart';
import '../../ui/user/controllers/passenger_booking_controller.dart';
import '../../ui/user/models/booked_trip.dart' as booked_model;
import '../../ui/user/pages/tracking_page.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
// ======================================================================
// BookingTripCardData — موديل بيانات كرت الحجز في صفحة MyBookings
// ======================================================================
class BookingTripCardData {
  final String bookingId;
  final String tripId;
  final String userId;

  final String tripName;
  final String startTimeLabel;
  final String tripType;

  final String status;
  final String rideStatus;
  final bool canTrackLive;

  final String tripStatus;
  final String routePhase;
  final String currentTargetPassengerId;

  final DateTime? createdAt;
  final String? companyId;
final String? companyName;
final String? routeName;

final String? departureAddress;
final String? arrivalAddress;

final double? departureLat;
final double? departureLng;
final double? arrivalLat;
final double? arrivalLng;

  const BookingTripCardData({
    required this.bookingId,
    required this.tripId,
    required this.userId,
    required this.tripName,
    required this.startTimeLabel,
    required this.tripType,
    required this.status,
    required this.rideStatus,
    required this.canTrackLive,
    required this.tripStatus,
    required this.routePhase,
    required this.currentTargetPassengerId,
    this.createdAt,
    this.companyId,
this.companyName,
this.routeName,
this.departureAddress,
this.arrivalAddress,
this.departureLat,
this.departureLng,
this.arrivalLat,
this.arrivalLng,
  });

  bool get isReturn {
  final value = tripType.toLowerCase().trim();
  return value == 'return' || value == 'عودة';
}

bool get hasTripStarted =>
    tripStatus.toUpperCase().trim() == 'ACTIVE';

bool get isBookingConfirmed =>
    status.toUpperCase().trim() == 'CONFIRMED';

bool get isPickupPhase =>
    routePhase.toLowerCase().trim() == 'pickup';

bool get isDropoffPhase =>
    routePhase.toLowerCase().trim() == 'dropoff';

bool get isCurrentTarget =>
    currentTargetPassengerId.isNotEmpty &&
    currentTargetPassengerId == userId;

  /// منطق السماح بفتح صفحة التتبع
  bool get canOpenTracking {
    if (!isBookingConfirmed) return false;
    if (!hasTripStarted) return false;

    if (isDropoffPhase) {
      return rideStatus == 'BOARDED' ||
          rideStatus == 'DROPOFF_IN_PROGRESS' ||
          canTrackLive;
    }

    if (isPickupPhase) {
      if (rideStatus == 'ARRIVED') return true;
      if (rideStatus == 'BOARDED') return true;
      if (rideStatus == 'DRIVER_ON_THE_WAY') return true;
      if (isCurrentTarget) return true;
      return canTrackLive;
    }

    return canTrackLive;
  }

  /// النص المعروض داخل شارة الحالة
  String get statusLabel {
    if (tripStatus != 'ACTIVE') return 'الرحلة لم تبدأ بعد';

    if (rideStatus == 'ARRIVED') return 'السائق وصل';

    if (rideStatus == 'BOARDED' && isPickupPhase) return 'تم الصعود';

    if (isDropoffPhase || rideStatus == 'DROPOFF_IN_PROGRESS') {
      return 'في طريق الإنزال';
    }

    if (isPickupPhase && isCurrentTarget) return 'السائق في الطريق';

    if (isPickupPhase &&
        currentTargetPassengerId.isNotEmpty &&
        currentTargetPassengerId != userId) {
      return 'السائق يلتقط ركابًا آخرين';
    }

    switch (rideStatus) {
      case 'WAITING':
        return 'في الانتظار';
      case 'DRIVER_ON_THE_WAY':
        return 'السائق في الطريق';
      case 'ARRIVED':
        return 'السائق وصل';
      case 'BOARDED':
        return 'تم الصعود';
      case 'DROPOFF_IN_PROGRESS':
        return 'في طريق الإنزال';
      default:
        return 'مؤكد';
    }
  }

  Color get statusColor {
    switch (statusLabel) {
      case 'السائق في الطريق':
      case 'السائق وصل':
      case 'تم الصعود':
        return const Color(0xFF2563EB);
      case 'في طريق الإنزال':
        return const Color(0xFF16A34A);
      default:
        return const Color(0xFF64748B);
    }
  }

  Color get statusBg {
    switch (statusLabel) {
      case 'السائق في الطريق':
      case 'السائق وصل':
      case 'تم الصعود':
        return const Color(0xFFEFF6FF);
      case 'في طريق الإنزال':
        return const Color(0xFFF0FDF4);
      default:
        return const Color(0xFFF8FAFC);
    }
  }
}

// ======================================================================
// TripCard — ويدجت موحدة تدعم 3 أوضاع:
//   1) TripCard()          → وضع الراكب العام (حجز يدوي)
//   2) TripCard.driver()   → وضع السائق
//   3) TripCard.booking()  → وضع حجوزاتي (عرض حجز موجود)
// ======================================================================
class TripCard extends StatefulWidget {
  // ── وضع الراكب العام ──
  final String? tripId;
  final String? companyId;
  final String? title;
  final String? university;
  final String? time;
  final String? seats;
  final bool? isBooked;
  final String? departurePoint;
  final String? arrivalPoint;
  final VoidCallback? onCancel;

  // ── وضع السائق ──
  final TripItem? trip;
  final VoidCallback? onStartTrip;
  final VoidCallback? onToggle;
  final int enableBeforeMinutes;
  final bool? isStartEnabled;

  // ── وضع حجوزاتي ──
  final BookingTripCardData? bookingData;
  final VoidCallback? onBookingTrackTap;

  /// وضع الراكب العام
  const TripCard({
    super.key,
    required this.tripId,
    required this.companyId,
    required this.title,
    required this.university,
    required this.time,
    required this.seats,
    required this.isBooked,
    this.departurePoint,
    this.arrivalPoint,
    this.onCancel,
  })  : bookingData = null,
        onBookingTrackTap = null,
        trip = null,
        onStartTrip = null,
        onToggle = null,
        enableBeforeMinutes = 15,
        isStartEnabled = null;

  /// وضع السائق
  const TripCard.driver({
    super.key,
    required this.trip,
    required this.onStartTrip,
    required this.onToggle,
    this.enableBeforeMinutes = 15,
    this.isStartEnabled,
  })  : bookingData = null,
        onBookingTrackTap = null,
        tripId = null,
        companyId = null,
        title = null,
        university = null,
        time = null,
        seats = null,
        isBooked = null,
        departurePoint = null,
        arrivalPoint = null,
        onCancel = null;

  /// وضع حجوزاتي
  const TripCard.booking({
    super.key,
    required this.bookingData,
    required this.onBookingTrackTap,
      this.onCancel,

  })  : tripId = null,
        companyId = null,
        title = null,
        university = null,
        time = null,
        seats = null,
        isBooked = null,
        departurePoint = null,
        arrivalPoint = null,
        trip = null,
        onStartTrip = null,
        onToggle = null,
        enableBeforeMinutes = 15,
        isStartEnabled = null;

  @override
  State<TripCard> createState() => _TripCardState();
}

class _TripCardState extends State<TripCard> {
  // حالة الراكب
  String? _selectedDeparture;
  LatLng? _selectedDepartureLatLng;
  String? _selectedArrival;
  LatLng? _selectedArrivalLatLng;
  bool _isLoading = false;

  // حالة السائق
  Timer? _timer;
  Duration? _timeUntilStart;

  bool get _isBookingMode => widget.bookingData != null;
  bool get _isDriverMode => widget.trip != null;
  bool get _isPassengerMode => !_isBookingMode && !_isDriverMode;

  TripItem get _trip => widget.trip!;
  BookingTripCardData get _booking => widget.bookingData!;

  @override
  void initState() {
    super.initState();

    if (_isPassengerMode) {
      _selectedDeparture = widget.departurePoint;
      _selectedArrival = widget.arrivalPoint;
      PassengerBookingController().addListener(_onUserUpdate);
    }

    if (_isDriverMode) {
      final scheduled = _trip.startAt;
      if (scheduled != null) {
        _updateTimeUntilStart(scheduled);
        _timer = Timer.periodic(const Duration(seconds: 30), (_) {
          if (!mounted) return;
          _updateTimeUntilStart(scheduled);
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_isPassengerMode) {
      PassengerBookingController().removeListener(_onUserUpdate);
    }
    super.dispose();
  }

  void _onUserUpdate() {
    if (mounted) setState(() {});
  }

  void _updateTimeUntilStart(DateTime scheduled) {
    setState(() {
      _timeUntilStart = scheduled.difference(DateTime.now());
    });
  }

  bool get _canStart {
    if (!_isDriverMode) return false;
    final scheduled = _trip.startAt;
    if (scheduled == null) return false;
    final diff = _timeUntilStart;
    if (diff == null) return false;
    return diff.inSeconds <= widget.enableBeforeMinutes * 60;
  }

  bool get _resolvedStartEnabled {
    if (!_isDriverMode) return false;
    return widget.isStartEnabled ?? _canStart;
  }

  String _buttonText() {
    if (!_isDriverMode) return 'بدء الرحلة';
    final status = _trip.tripStatus.trim().toUpperCase();
    return status == 'ACTIVE' ? 'متابعة الرحلة' : 'بدء الرحلة';
  }

  @override
  Widget build(BuildContext context) {
    if (_isBookingMode) return _buildBookingCard(context);
    if (_isDriverMode) return _buildDriverCard(context);
    return _buildPassengerCard(context);
  }

  // =========================================================
  // واجهة حجوزاتي
  // =========================================================
  Widget _buildBookingCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider.withOpacity(0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _booking.isReturn
                      ? const Color(0xFFE3F2FD)
                      : const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _booking.isReturn
                      ? Icons.keyboard_return_rounded
                      : Icons.directions_bus_rounded,
                  color: _booking.isReturn
                      ? const Color(0xFF1E88E5)
                      : const Color(0xFF43A047),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _booking.tripName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // عرض الوقت بنفس شكل كرت الرحلة المجدولة في صفحة رحلاتي
Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(
    color: AppColors.fieldBg,
    borderRadius: BorderRadius.circular(8),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        _booking.startTimeLabel,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textDark,
        ),
      ),
      const SizedBox(width: 4),
      const Icon(
        Icons.access_time,
        size: 14,
        color: AppColors.textDark,
      ),
    ],
  ),
),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _booking.statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _booking.statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _booking.statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.fieldBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.confirmation_number_outlined,
                    size: 14, color: AppColors.textGrey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'رقم الحجز: ${_booking.bookingId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textGrey),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // أزرار كرت الحجز:
// - زر التتبع يبقى مرتبط بمنطق canOpenTracking.
// - زر الإلغاء يظهر داخل الكرت إذا تم تمرير onCancel من الصفحة.
Row(
  children: [
    Expanded(
      flex: 2,
      child: SizedBox(
        height: 42,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2E3A43),
            disabledBackgroundColor: const Color(0xFFD1D5DB),
            foregroundColor: Colors.white,
            disabledForegroundColor: const Color(0xFF6B7280),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed:
              _booking.canOpenTracking ? widget.onBookingTrackTap : null,
          child: const Text(
            'تتبع الرحلة',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    ),

    if (widget.onCancel != null) ...[
      const SizedBox(width: 10),
      Expanded(
        flex: 1,
        child: SizedBox(
          height: 42,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: widget.onCancel,
            child: const Text(
              'إلغاء',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    ],
  ],
),
        ],
      ),
    );
  }

  // =========================================================
  // واجهة السائق
  // =========================================================
  Widget _buildDriverCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(Icons.directions_bus_rounded,
                    color: Color(0xFF374151)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _trip.title,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: widget.onToggle,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    _trip.isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: const Color(0xFF111827),
                  ),
                ),
              ),
            ],
          ),
          if (_trip.isExpanded) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _IconValueRow(
                          icon: Icons.access_time_rounded,
                          value: _trip.time),
                      const SizedBox(height: 8),
                      _IconValueRow(
                          icon: Icons.groups_2_rounded,
                          value: _trip.passengers.toString()),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E3A43),
                      disabledBackgroundColor: const Color(0xFFD1D5DB),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: const Color(0xFF6B7280),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed:
                        _resolvedStartEnabled ? widget.onStartTrip : null,
                    child: Text(
                      _buttonText(),
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // =========================================================
  // واجهة الراكب العامة
  // =========================================================
  Widget _buildPassengerCard(BuildContext context) {
  final booked_model.BookedTrip? bookedTrip = PassengerBookingController()
    .activeTrips
    .whereType<booked_model.BookedTrip>()
    .cast<booked_model.BookedTrip?>()
    .firstWhere(
      (t) =>
          t?.tripId == widget.tripId ||
          (t?.title == widget.title && t?.time == widget.time),
      orElse: () => null,
    );

    final bool isAlreadyBooked =
        (widget.isBooked ?? false) || bookedTrip != null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // ── رأس الكرت ──
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.textDark,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.directions_bus_rounded,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title ?? '',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.university ?? '',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textGrey),
                  ),
                  if (isAlreadyBooked) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'محجوزة',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ── الوقت والمقاعد ──
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const Icon(Icons.access_time_rounded,
                  size: 16, color: AppColors.textGrey),
              const SizedBox(width: 4),
              Text(
                widget.time ?? '',
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textGrey),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const Icon(Icons.directions_bus_outlined,
                  size: 16, color: AppColors.textGrey),
              const SizedBox(width: 4),
              Text(
                (widget.isBooked ?? false) ? 'مؤكدة' : (widget.seats ?? ''),
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textGrey),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── نقاط الرحلة ──
          const Align(
            alignment: Alignment.centerRight,
            child: Text(
              'نقاط الرحلة',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ),
          const SizedBox(height: 8),

          PointSelector(
            icon: null,
            iconColor: AppColors.textDark,
            text: isAlreadyBooked
                ? (bookedTrip?.departureAddress ??
                    widget.departurePoint ??
                    'غير محدد')
                : (_selectedDeparture ?? 'نقطة الانطلاق'),
            isSelected: isAlreadyBooked || _selectedDeparture != null,
            onTap: isAlreadyBooked
                ? () {}
                : () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LocationPickerPage(
                            title: 'حدد موقع المنزل'),
                      ),
                    );
                    if (result != null && result is Map) {
                      setState(() {
                        _selectedDeparture = result['address'] as String?;
                        _selectedDepartureLatLng =
                            result['latLng'] as LatLng?;
                      });
                    }
                  },
          ),
          const SizedBox(height: 8),

          PointSelector(
            icon: null,
            iconColor: AppColors.textDark,
            text: isAlreadyBooked
                ? (bookedTrip?.arrivalAddress ??
                    widget.arrivalPoint ??
                    'غير محدد')
                : (_selectedArrival ?? 'نقطة الوصول'),
            isSelected: isAlreadyBooked || _selectedArrival != null,
            onTap: isAlreadyBooked
                ? () {}
                : () async {
                    const universityLocation = LatLng(21.4967, 39.2393);
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LocationPickerPage(
                          title: 'حدد بوابة الجامعة',
                          initialCenter: universityLocation,
                        ),
                      ),
                    );
                    if (result != null && result is Map) {
                      setState(() {
                        _selectedArrival = result['address'] as String?;
                        _selectedArrivalLatLng =
                            result['latLng'] as LatLng?;
                      });
                    }
                  },
          ),

          const SizedBox(height: 18),

          // ── أزرار الفعل ──
          if (isAlreadyBooked) ...[
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: AppGradients.primaryButton,
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          if (bookedTrip == null) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                             builder: (_) => TrackingPage(
  tripId: bookedTrip.tripId ?? '',
  bookingId: bookedTrip.bookingId ?? '',
  userId: UserSession.instance.uid!,
),
                            ),
                          );
                        },
                        child: const Text(
                          'تتبع الرحلة',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 1,
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFC62828),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      onPressed: () {
                        if (widget.onCancel != null) {
                          widget.onCancel!();
                        } else if (bookedTrip != null) {
  PassengerBookingController().cancelTrip(bookedTrip);
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('تم إلغاء الرحلة')),
  );
}
                      },
                      child: const Text(
                        'إلغاء',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              height: 46,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: (_selectedDeparture != null &&
                          _selectedArrival != null &&
                          _selectedDepartureLatLng != null &&
                          _selectedArrivalLatLng != null)
                      ? AppGradients.primaryButton
                      : null,
                  color: (_selectedDeparture != null &&
                          _selectedArrival != null &&
                          _selectedDepartureLatLng != null &&
                          _selectedArrivalLatLng != null)
                      ? null
                      : AppColors.fieldBg,
                ),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isLoading
                      ? null
                      : (_selectedDeparture != null &&
                              _selectedArrival != null &&
                              _selectedDepartureLatLng != null &&
                              _selectedArrivalLatLng != null)
                          ? () async {
                              setState(() => _isLoading = true);
                              final result =
                                  await PassengerBookingController()
                                      .bookTrip(
                                tripId: widget.tripId!,
                                companyId: widget.companyId!,
                                title: widget.title!,
                                university: widget.university!,
                                time: widget.time!,
                                departureAddress: _selectedDeparture!,
                                departureLatLng: _selectedDepartureLatLng!,
                                arrivalAddress: _selectedArrival!,
                                arrivalLatLng: _selectedArrivalLatLng!,
                              );
                              setState(() => _isLoading = false);

                              if (context.mounted) {
                                if (result.$1) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('تم حجز الرحلة بنجاح!')),
                                  );
                                  Navigator.popUntil(
                                      context, (route) => route.isFirst);
                                } else if (result.$2 != null) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    SnackBar(
                                      content: Text(result.$2!),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            }
                          : null,
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: AppColors.textDark,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'حجز الرحلة',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: (_selectedDeparture != null &&
                                    _selectedArrival != null)
                                ? Colors.white
                                : AppColors.textGrey,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ======================================================================
// PointSelector — ويدجت اختيار نقطة الانطلاق أو الوصول
// ======================================================================
class PointSelector extends StatelessWidget {
  const PointSelector({
    super.key,
    this.icon,
    this.iconColor,
    required this.text,
    required this.isSelected,
    required this.onTap,
  });

  final IconData? icon;
  final Color? iconColor;
  final String text;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFFFF8E1)
              : AppColors.fieldBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                text,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.textDark
                      : AppColors.textHint,
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 10),
              Icon(icon, size: 22, color: iconColor),
            ],
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// BookingTripCardSkeleton — هيكل تحميل كرت الحجز
// ======================================================================
class BookingTripCardSkeleton extends StatelessWidget {
  const BookingTripCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 12,
                      width: 90,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 65,
                height: 24,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================================
// _IconValueRow — صف أيقونة + قيمة (يستخدم في وضع السائق)
// ======================================================================
class _IconValueRow extends StatelessWidget {
  const _IconValueRow({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF6B7280)),
        const SizedBox(width: 10),
        Text(
          value,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            color: Color(0xFF111827),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}


