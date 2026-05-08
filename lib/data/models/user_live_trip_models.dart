

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
export 'package:flutter_weijhah_app/data/models/shared_trip_enums.dart';
/// ===============================================================
/// حالات الحجز الممكنة
/// ===============================================================
enum BookingStatus {
  confirmed,
  cancelled,
  completed,
  noShow,
  unknown,
}

/// ===============================================================
/// حالات سير الرحلة للمستخدم
/// ===============================================================
enum RideStatus {
  waiting,
  driverOnTheWay,
  arrived,
  boarded,
  dropoffInProgress,
  completed,
  cancelled,
  unknown,
}

/// ===============================================================
/// حالات الرحلة الأساسية
/// ===============================================================
enum TripStatus {
  scheduled,
  active,
  completed,
  cancelled,
  unknown,
}

/// ===============================================================
/// حالات المحطات
/// ===============================================================
enum StopStatus {
  pending,
  current,
  done,
  cancelled,
  skipped,
  unknown,
}

/// ===============================================================
/// نوع المحطة
/// pickup = نقطة التقاط
/// dropoff = نقطة إنزال
/// ===============================================================
enum StopType {
  pickup,
  dropoff,
  unknown,
}

/// ===============================================================
/// تحويل النص القادم من Firestore إلى BookingStatus
/// ===============================================================
BookingStatus parseBookingStatus(String? value) {
  switch (value) {
    case 'CONFIRMED':
      return BookingStatus.confirmed;
    case 'CANCELLED':
      return BookingStatus.cancelled;
    case 'COMPLETED':
      return BookingStatus.completed;
    case 'NO_SHOW':
      return BookingStatus.noShow;
    default:
      return BookingStatus.unknown;
  }
}

/// ===============================================================
/// تحويل النص القادم من Firestore إلى RideStatus
/// ===============================================================
RideStatus parseRideStatus(String? value) {
  switch (value) {
    case 'WAITING':
      return RideStatus.waiting;
    case 'DRIVER_ON_THE_WAY':
      return RideStatus.driverOnTheWay;
    case 'ARRIVED':
      return RideStatus.arrived;
    case 'BOARDED':
      return RideStatus.boarded;
    case 'DROPOFF_IN_PROGRESS':
      return RideStatus.dropoffInProgress;
    case 'COMPLETED':
      return RideStatus.completed;
    case 'CANCELLED':
      return RideStatus.cancelled;
    default:
      return RideStatus.unknown;
  }
}

/// ===============================================================
/// تحويل النص القادم من Firestore إلى TripStatus
/// ===============================================================
TripStatus parseTripStatus(String? value) {
  switch (value) {
    case 'SCHEDULED':
      return TripStatus.scheduled;
    case 'ACTIVE':
      return TripStatus.active;
    case 'COMPLETED':
      return TripStatus.completed;
    case 'CANCELLED':
      return TripStatus.cancelled;
    default:
      return TripStatus.unknown;
  }
}

/// ===============================================================
/// تحويل النص القادم من Firestore إلى StopStatus
/// ===============================================================
StopStatus parseStopStatus(String? value) {
  switch (value) {
    case 'PENDING':
      return StopStatus.pending;
    case 'CURRENT':
      return StopStatus.current;
    case 'DONE':
      return StopStatus.done;
    case 'CANCELLED':
      return StopStatus.cancelled;
    case 'SKIPPED':
      return StopStatus.skipped;
    default:
      return StopStatus.unknown;
  }
}

/// ===============================================================
/// تحويل النص القادم من Firestore إلى StopType
/// ===============================================================
StopType parseStopType(String? value) {
  switch (value) {
    case 'pickup':
      return StopType.pickup;
    case 'dropoff':
      return StopType.dropoff;
    default:
      return StopType.unknown;
  }
}

/// ===============================================================
/// قراءة أي قيمة تاريخ بشكل آمن
/// لأن Firestore قد يعيد Timestamp
/// ===============================================================
DateTime? readDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

/// ===============================================================
/// قراءة أي قيمة رقمية بشكل آمن إلى int
/// ===============================================================
int readInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return 0;
}

/// ===============================================================
/// قراءة أي قيمة رقمية بشكل آمن إلى double
/// ===============================================================
double readDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return 0.0;
}

/// ===============================================================
/// قراءة أي قيمة GeoPoint بشكل آمن
/// ===============================================================
GeoPoint? readGeoPoint(dynamic value) {
  if (value == null) return null;
  if (value is GeoPoint) return value;
  // إذا كانت القيمة مخزنة كـ Map (lat/lng)
  if (value is Map) {
    final lat = readDouble(value['lat'] ?? value['latitude']);
    final lng = readDouble(value['lng'] ?? value['longitude']);
    return GeoPoint(lat, lng);
  }
  // إذا كانت القيمة String أو أي شيء آخر، نرجع null بأمان بدلاً من الـ crash
  return null;
}

/// ===============================================================
/// موديل نقطة مسار محفوظة في Firestore
///
/// يستخدم لقراءة:
/// userLiveView.polylinePoints
///
/// كل نقطة تكون بالشكل:
/// { lat: 21.5, lng: 39.1 }
/// ===============================================================
@immutable
class RoutePointModel {
  final double lat;
  final double lng;

  const RoutePointModel({
    required this.lat,
    required this.lng,
  });

  factory RoutePointModel.fromMap(Map<String, dynamic> map) {
    return RoutePointModel(
      lat: readDouble(map['lat']),
      lng: readDouble(map['lng']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'lat': lat,
      'lng': lng,
    };
  }
}

/// ===============================================================
/// موديل ETA الحي الخاص بكل مستخدم داخل الرحلة
///
/// هذا الموديل يقرأ عنصرًا من:
/// livePassengerEtas[userId]
///
/// مثال:
/// {
///   "etaSeconds": 540,
///   "stopId": "stop_3",
///   "stopType": "pickup",
///   "label": "نقطة الالتقاط",
///   "sequence": 2
/// }
/// ===============================================================
@immutable
class LivePassengerEtaModel {
  final int etaSeconds;
  final String stopId;
  final String stopType;
  final String label;
  final int sequence;

  const LivePassengerEtaModel({
    required this.etaSeconds,
    required this.stopId,
    required this.stopType,
    required this.label,
    required this.sequence,
  });

  factory LivePassengerEtaModel.fromMap(Map<String, dynamic> map) {
    return LivePassengerEtaModel(
      etaSeconds: readInt(map['etaSeconds']),
      stopId: map['stopId']?.toString() ?? '',
      stopType: map['stopType']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
      sequence: readInt(map['sequence']),
    );
  }
}

/// ===============================================================
/// موديل العرض الحي للمستخدم المستهدف الحالي
///
/// هذا الموديل يقرأ الحقل:
/// userLiveView
///
/// هذا الحقل يُستخدم فقط عندما يكون المستخدم هو الهدف الحالي
/// للسائق، وعندها يتم إظهار:
/// - الخريطة
/// - المسار الحالي
/// - ETA المباشر
/// ===============================================================
@immutable
class UserLiveViewModel {
  final String targetPassengerId;
  final String targetStopId;
  final String routePhase;
  final int routeVersion;
  final int etaSeconds;
  final List<RoutePointModel> polylinePoints;
  final DateTime? updatedAt;

  const UserLiveViewModel({
    required this.targetPassengerId,
    required this.targetStopId,
    required this.routePhase,
    required this.routeVersion,
    required this.etaSeconds,
    required this.polylinePoints,
    required this.updatedAt,
  });

  factory UserLiveViewModel.fromMap(Map<String, dynamic> map) {
    final pointsRaw = (map['polylinePoints'] as List<dynamic>? ?? []);

    return UserLiveViewModel(
      targetPassengerId: map['targetPassengerId']?.toString() ?? '',
      targetStopId: map['targetStopId']?.toString() ?? '',
      routePhase: map['routePhase']?.toString() ?? '',
      routeVersion: readInt(map['routeVersion']),
      etaSeconds: readInt(map['etaSeconds']),
      polylinePoints: pointsRaw
          .whereType<Map>()
          .map((e) => RoutePointModel.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      updatedAt: readDateTime(map['updatedAt']),
    );
  }
}


/// ===============================================================
/// موديل بيانات السائق
///
/// هذا الموديل يحتوي البيانات التي تحتاجها صفحة المستخدم
/// وليس كل بيانات السائق الموجودة بالنظام
/// ===============================================================
@immutable
class DriverInfoModel {
  final String driverId;
  final String fullName;
  final double ratingAverage;
  final int ratingsCount;
  final GeoPoint? currentLocation;
  final DateTime? lastLocationUpdatedAt;

  /// رقم هاتف السائق — يُجلب من users/{driverId}.phoneNumber
  /// لأن drivers collection لا تحتوي على phone مباشرةً
  final String phone;

  const DriverInfoModel({
    required this.driverId,
    required this.fullName,
    required this.ratingAverage,
    required this.ratingsCount,
    required this.currentLocation,
    required this.lastLocationUpdatedAt,
    this.phone = '',
  });

  factory DriverInfoModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    // دعم أكثر من اسم محتمل للحقل حتى لا نفشل إذا كانت
    // بعض المستندات تستخدم name بدل fullName
    final resolvedName =
        (data['fullName'] as String?)?.trim().isNotEmpty == true
            ? (data['fullName'] as String).trim()
            : ((data['name'] as String?)?.trim() ?? '');

    return DriverInfoModel(
      driverId: doc.id,
      fullName: resolvedName,
      ratingAverage: readDouble(data['ratingAverage']),
      ratingsCount: readInt(data['ratingsCount']),
      currentLocation: readGeoPoint(data['currentLocation']),
      lastLocationUpdatedAt: readDateTime(data['lastLocationUpdatedAt']),
      // phone لا يأتي من drivers doc — يُضاف لاحقاً بعد جلبه من users
      phone: '',
    );
  }

  /// نسخة جديدة من الموديل مع إمكانية تعديل أي حقل عند الحاجة
  DriverInfoModel copyWith({
    String? driverId,
    String? fullName,
    double? ratingAverage,
    int? ratingsCount,
    GeoPoint? currentLocation,
    DateTime? lastLocationUpdatedAt,
    String? phone,
  }) {
    return DriverInfoModel(
      driverId: driverId ?? this.driverId,
      fullName: fullName ?? this.fullName,
      ratingAverage: ratingAverage ?? this.ratingAverage,
      ratingsCount: ratingsCount ?? this.ratingsCount,
      currentLocation: currentLocation ?? this.currentLocation,
      lastLocationUpdatedAt:
          lastLocationUpdatedAt ?? this.lastLocationUpdatedAt,
      phone: phone ?? this.phone,
    );
  }
}

/// ===============================================================
/// موديل الرحلة الحية الخاصة بالمستخدم
///
/// هذا الموديل يقرأ مستند:
/// trips/{tripId}
///
/// وتم توسيعه الآن ليشمل:
/// - livePassengerEtas
/// - userLiveView
/// ===============================================================
@immutable
class UserTripModel {
  final String tripId;
  final String tripName;
  final String driverId;
  final String companyId;
  final List<String> authorizedPassengerIds;
  final TripStatus status;
  final String routePhase;
  final int planVersion;
  final int routeVersion;
  final String startTimeLabel;
  final GeoPoint? currentDriverLocation;
  final DateTime? lastLocationUpdatedAt;
  final String currentTargetPassengerId;
  final String currentTargetStopId;
  final int algorithmEtaMinutes;
  final double algorithmDistanceMeters;
  final bool needsReplanning;
  final String? replanningReason;
  final int activePassengerCount;
  final int completedStopsCount;
  final int totalStopsCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// ETA الحي لكل مستخدم متبقٍ في الرحلة
  final Map<String, LivePassengerEtaModel> livePassengerEtas;

  /// العرض الحي الحالي للمستخدم المستهدف
  final UserLiveViewModel? userLiveView;

  /// المسار الكامل لمرحلة الإنزال: bus → stop A → stop B → ...
  ///
  /// يُحسب مرة واحدة على جانب السائق (activePoints + upcomingPoints)
  /// ويُقتطع على جانب كل راكب صاعد غير مستهدف عند محطته الخاصة.
  /// لا يكشف وجهات الركاب الآخرين — فقط إحداثيات الطريق (lat/lng).
  final List<RoutePointModel> dropoffFullRoutePoints;

  const UserTripModel({
    required this.tripId,
    required this.tripName,
    required this.driverId,
    required this.companyId,
    required this.authorizedPassengerIds,
    required this.status,
    required this.routePhase,
    required this.planVersion,
    required this.routeVersion,
    required this.startTimeLabel,
    required this.currentDriverLocation,
    required this.lastLocationUpdatedAt,
    required this.currentTargetPassengerId,
    required this.currentTargetStopId,
    required this.algorithmEtaMinutes,
    required this.algorithmDistanceMeters,
    required this.needsReplanning,
    required this.replanningReason,
    required this.activePassengerCount,
    required this.completedStopsCount,
    required this.totalStopsCount,
    required this.createdAt,
    required this.updatedAt,
    required this.livePassengerEtas,
    required this.userLiveView,
    required this.dropoffFullRoutePoints,
  });

  factory UserTripModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    final rawEtas =
        Map<String, dynamic>.from(data['livePassengerEtas'] ?? const {});
    final Map<String, LivePassengerEtaModel> parsedEtas = {};

    rawEtas.forEach((key, value) {
      if (value is Map) {
        parsedEtas[key] =
            LivePassengerEtaModel.fromMap(Map<String, dynamic>.from(value));
      }
    });

    final rawUserLiveView = data['userLiveView'];

    return UserTripModel(
      tripId: doc.id,
      tripName: data['tripName'] ?? '',
      driverId: data['driverId'] ?? '',
      companyId: data['companyId'] ?? '',
      authorizedPassengerIds:
          (data['authorizedPassengerIds'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList(),
      status: parseTripStatus(data['status']),
      routePhase: data['routePhase'] ?? '',
      planVersion: readInt(data['planVersion']),
      routeVersion: readInt(data['routeVersion']),
      startTimeLabel: data['startTimeLabel'] ?? '',
      currentDriverLocation: readGeoPoint(data['currentDriverLocation']),
      lastLocationUpdatedAt: readDateTime(data['lastLocationUpdatedAt']),
      currentTargetPassengerId: data['currentTargetPassengerId'] ?? '',
      currentTargetStopId: data['currentTargetStopId'] ?? '',
      algorithmEtaMinutes: readInt(data['algorithmEtaMinutes']),
      algorithmDistanceMeters: readDouble(data['algorithmDistanceMeters']),
      needsReplanning: data['needsReplanning'] ?? false,
      replanningReason: data['replanningReason'],
      activePassengerCount: readInt(data['activePassengerCount']),
      completedStopsCount: readInt(data['completedStopsCount']),
      totalStopsCount: readInt(data['totalStopsCount']),
      createdAt: readDateTime(data['createdAt']),
      updatedAt: readDateTime(data['updatedAt']),
      livePassengerEtas: parsedEtas,
      userLiveView: rawUserLiveView is Map
          ? UserLiveViewModel.fromMap(
              Map<String, dynamic>.from(rawUserLiveView),
            )
          : null,
      dropoffFullRoutePoints: () {
        final raw = data['dropoffFullRoutePoints'];
        if (raw is! List) return <RoutePointModel>[];
        return raw
            .whereType<Map>()
            .map((e) => RoutePointModel.fromMap(Map<String, dynamic>.from(e)))
            .toList();
      }(),
    );
  }
}

/// ===============================================================
/// موديل الحجز الخاص بالمستخدم
///
/// هذا الموديل يقرأ مستند:
/// bookings/{bookingId}
/// ===============================================================
@immutable
class UserBookingModel {
  final String bookingId;
  final String tripId;
  final String companyId;
  final String driverId;
  final String userId;
  final String passengerId;
  final String subscriptionId;
  final GeoPoint? pickupLocation;
  final GeoPoint? destinationLocation;
  final String pickupStopId;
  final String dropoffStopId;
  final BookingStatus status;
  final RideStatus rideStatus;
  final String attendanceStatus;
  final DateTime? arrivedAt;
  final DateTime? boardedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final String? cancelledBy;
  final int? dwellSec;
  final int algorithmEtaMinutes;
  final bool canTrackLive;
  final bool isCurrentTarget;
  /// هل التقييم معلق لهذا الراكب؟
  /// يُضبط على true عند الإنزال، وعلى false بعد التقييم أو التخطي
  final bool ratingPending;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserBookingModel({
    required this.bookingId,
    required this.tripId,
    required this.companyId,
    required this.driverId,
    required this.userId,
    required this.passengerId,
    required this.subscriptionId,
    required this.pickupLocation,
    required this.destinationLocation,
    required this.pickupStopId,
    required this.dropoffStopId,
    required this.status,
    required this.rideStatus,
    required this.attendanceStatus,
    required this.arrivedAt,
    required this.boardedAt,
    required this.completedAt,
    required this.cancelledAt,
    required this.cancelledBy,
    required this.dwellSec,
    required this.algorithmEtaMinutes,
    required this.canTrackLive,
    required this.isCurrentTarget,
    required this.ratingPending,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserBookingModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    return UserBookingModel(
      bookingId: doc.id,
      tripId: data['tripId'] ?? '',
      companyId: data['companyId'] ?? '',
      driverId: data['driverId'] ?? '',
      userId: data['userId'] ?? '',
      passengerId: data['passengerId'] ?? '',
      subscriptionId: data['subscriptionId'] ?? '',
      pickupLocation: readGeoPoint(data['pickupLocation']),
      destinationLocation: readGeoPoint(data['destinationLocation']),
      pickupStopId: data['pickupStopId'] ?? '',
      dropoffStopId: data['dropoffStopId'] ?? '',
      status: parseBookingStatus(data['status']),
      rideStatus: parseRideStatus(data['rideStatus']),
      attendanceStatus: data['attendanceStatus'] ?? '',
      arrivedAt: readDateTime(data['arrivedAt']),
      boardedAt: readDateTime(data['boardedAt']),
      completedAt: readDateTime(data['completedAt']),
      cancelledAt: readDateTime(data['cancelledAt']),
      cancelledBy: data['cancelledBy'],
      dwellSec: data['dwellSec'],
      algorithmEtaMinutes: readInt(data['algorithmEtaMinutes']),
      canTrackLive: data['canTrackLive'] ?? false,
      isCurrentTarget: data['isCurrentTarget'] ?? false,
      ratingPending: data['ratingPending'] ?? false,
      createdAt: readDateTime(data['createdAt']),
      updatedAt: readDateTime(data['updatedAt']),
    );
  }
}

/// ===============================================================
/// موديل المحطة داخل الرحلة
///
/// هذا الموديل يقرأ:
/// trips/{tripId}/tripstops/{stopId}
/// ===============================================================
@immutable
class TripStopModel {
  final String stopId;
  final String passengerId;
  final String bookingId;
  final StopType stopType;
  final String label;
  final int sequence;
  final StopStatus status;
  final GeoPoint? location;
  final int dwellSeconds;
  final int algorithmEtaMinutes;
  final bool isCompleted;
  final bool visibleToPassenger;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const TripStopModel({
    required this.stopId,
    required this.passengerId,
    required this.bookingId,
    required this.stopType,
    required this.label,
    required this.sequence,
    required this.status,
    required this.location,
    required this.dwellSeconds,
    required this.algorithmEtaMinutes,
    required this.isCompleted,
    required this.visibleToPassenger,
    required this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TripStopModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    return TripStopModel(
      stopId: doc.id,
      passengerId: data['passengerId'] ?? '',
      bookingId: data['bookingId'] ?? '',
      stopType: parseStopType(data['stopType']),
      label: data['label'] ?? '',
      sequence: readInt(data['sequence']),
      status: parseStopStatus(data['status']),
      location: readGeoPoint(data['location']),
      dwellSeconds: readInt(data['dwellSeconds']),
      algorithmEtaMinutes: readInt(data['algorithmEtaMinutes']),
      isCompleted: data['isCompleted'] ?? false,
      visibleToPassenger: data['visibleToPassenger'] ?? false,
      completedAt: readDateTime(data['completedAt']),
      createdAt: readDateTime(data['createdAt']),
      updatedAt: readDateTime(data['updatedAt']),
    );
  }
}