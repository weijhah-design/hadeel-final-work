/*
======================================================================
اسم الملف: shared_trip_enums.dart

المسار المقترح:
lib/data/models/shared_trip_enums.dart

الطبقة:
Data Layer / Models / Shared

الهدف من الملف:
تجميع كل الـ enums والـ parse functions والـ utilities المشتركة
بين جانب الراكب وجانب السائق في مكان واحد.

مبدأ Single Source of Truth:
قبل الـ refactoring كانت هذه الـ enums موجودة فقط في:
→ user_live_trip_models.dart

بعد الـ refactoring أصبحت هنا، ويستورد منها الجانبان.

من يستورد هذا الملف؟
- user_live_trip_models.dart     (عبر export)
- driver side controllers        (مباشرة)
- أي خدمة مشتركة تحتاج هذه الأنواع
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

// ======================================================================
// القسم الأول: Enums الأساسية المشتركة
// ======================================================================

/// حالات الحجز الممكنة
/// تُستخدم من الراكب والسائق على حدٍّ سواء
enum BookingStatus {
  confirmed,
  cancelled,
  completed,
  noShow,
  unknown,
}

/// حالات سير الرحلة للراكب
/// تعكس ما يحدث للراكب تحديداً، لكنها تُقرأ أحياناً من السائق
/// لتحديث واجهته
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

/// حالات الرحلة الأساسية (على مستوى الرحلة كلها لا راكب بعينه)
enum TripStatus {
  scheduled,
  active,
  completed,
  cancelled,
  unknown,
}

/// حالات المحطة الفردية
enum StopStatus {
  pending,
  current,
  done,
  cancelled,
  skipped,
  unknown,
}

/// نوع المحطة
enum StopType {
  pickup,
  dropoff,
  unknown,
}

// ======================================================================
// القسم الثاني: Parse Functions المشتركة
//
// السبب في وجودها هنا وليس داخل كل enum:
// Firestore يُرجع String دائماً (مثل 'CONFIRMED' أو 'ACTIVE')
// ونحن نحوّلها إلى enum مقروء وآمن في الكود.
// هذا التحويل مشترك تماماً بين جانب الراكب والسائق.
// ======================================================================

/// تحويل النص القادم من Firestore إلى BookingStatus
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

/// تحويل النص القادم من Firestore إلى RideStatus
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

/// تحويل النص القادم من Firestore إلى TripStatus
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

/// تحويل النص القادم من Firestore إلى StopStatus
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

/// تحويل النص القادم من Firestore إلى StopType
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

// ======================================================================
// القسم الثالث: Type-Safe Read Utilities
//
// دوال القراءة الآمنة من Firestore.
// Firestore يُرجع أحياناً int وأحياناً double لنفس الحقل
// (خاصة في البيانات القديمة).
// هذه الدوال تضمن عدم حدوث crash عند التحويل.
// ======================================================================

/// قراءة أي قيمة رقمية بشكل آمن إلى int
int readInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return 0;
}

/// قراءة أي قيمة رقمية بشكل آمن إلى double
double readDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return 0.0;
}

/// قراءة أي قيمة تاريخ بشكل آمن
/// لأن Firestore قد يُعيد Timestamp أو DateTime
DateTime? readDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

// ======================================================================
// القسم الرابع: RoutePointModel
//
// موديل نقطة مسار واحدة داخل الـ polyline المحفوظة في Firestore.
// يُستخدم لقراءة: userLiveView.polylinePoints
//
// كل نقطة تُخزَّن في Firestore بالشكل: { lat: 21.5, lng: 39.1 }
//
// سبب وضعه هنا:
// كلا الطرفين (السائق والراكب) يتعاملان مع polyline points
// من نفس مستند الرحلة، لذا لا منطق في تكرار هذا الموديل.
// ======================================================================

@immutable
class RoutePointModel {
  final double lat;
  final double lng;

  const RoutePointModel({
    required this.lat,
    required this.lng,
  });

  /// قراءة نقطة مسار من Map قادم من Firestore
  factory RoutePointModel.fromMap(Map<String, dynamic> map) {
    return RoutePointModel(
      lat: readDouble(map['lat']),
      lng: readDouble(map['lng']),
    );
  }

  /// تحويل نقطة المسار إلى Map لحفظها في Firestore
  Map<String, double> toMap() => {'lat': lat, 'lng': lng};
}

// ======================================================================
// القسم الخامس: TripPassengerStatuses
//
// String constants لحالات الركاب التشغيلية داخل tripstops.
//
// لماذا String وليس enum؟
// لأنها تُكتب مباشرة في Firestore كـ string values،
// وتُقارن بـ String عند القراءة.
//
// من يستخدمها؟
// - TripPassengerActionsController (driver side): للكتابة
// - TripLiveViewHelper (driver side): للمقارنة والفلترة
// - UserLiveTripRepository (user side): في تسجيل أحداث الإلغاء
// - UserTripViewHelper (user side): لو احتاج مقارنة مستقبلاً
// ======================================================================
abstract final class TripPassengerStatuses {
  /// الراكب لم يُعالج بعد — الحالة الافتراضية
  static const String pending    = 'PENDING';

  /// السائق وصل لنقطة الالتقاط
  static const String arrived    = 'ARRIVED';

  /// الراكب صعد الباص
  static const String boarded    = 'BOARDED';

  /// الراكب لم يحضر
  static const String noShow     = 'NO_SHOW';

  /// الراكب ألغى الحجز
  static const String cancelled  = 'CANCELLED';

  /// الراكب وصل وجهته ونزل
  static const String droppedOff = 'DROPPED_OFF';
}

// ======================================================================
// القسم السادس: TripEventTypes
//
// String constants لأنواع الأحداث المسجّلة في trips/{tripId}/trip_events.
//
// من يستخدمها؟
// - TripPassengerActionsController (driver): لتسجيل الأحداث التشغيلية
// - UserLiveTripRepository (user): لتسجيل USER_CANCELLED
// ======================================================================
abstract final class TripEventTypes {
  /// الراكب صعد الباص
  static const String passengerBoarded      = 'PASSENGER_BOARDED';

  /// الراكب لم يحضر
  static const String passengerNoShow       = 'PASSENGER_NO_SHOW';

  /// تم معالجة أثر إلغاء الراكب
  static const String passengerCancelled    = 'PASSENGER_CANCELLED';

  /// الراكب وصل وجهته ونزل
  static const String passengerDroppedOff   = 'PASSENGER_DROPPED_OFF';

  /// السائق وصل لنقطة التوقف
  static const String arrivedStop           = 'ARRIVED_STOP';

  /// اكتمل التقاط جميع الركاب — متطابق مع replanning_service
  static const String allPickedUp           = 'ALL_PASSENGERS_PICKED_UP';
  static const String allPassengersPickedUp = 'ALL_PASSENGERS_PICKED_UP';

  /// الراكب ألغى من جانبه
  static const String userCancelled         = 'USER_CANCELLED';

  /// تأخير مروري — موجود في replanning_service
  static const String trafficDelay          = 'TRAFFIC_DELAY';

  /// تغيير المرحلة من pickup إلى dropoff
  static const String phaseChanged          = 'PHASE_CHANGED';
}