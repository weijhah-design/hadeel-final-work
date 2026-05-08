import 'data/trip_events_datasource.dart';

/// TripEventsService
/// -----------------
/// طبقة Service تغلف DataSource وتقدم دوال واضحة للاستخدام:
/// - logArrived, logBoarded, logNoShow...
///
/// الهدف:
/// - توحيد أسماء الـ events
/// - تقليل الأخطاء الإملائية
/// - تسهيل ربط الواجهات لاحقًا بدون ما تعرف تفاصيل Firestore
class TripEventsService {
  /// DataSource للكتابة في Firestore
  final TripEventsDatasource _ds;

  /// Constructor
  /// - نسمح بحقن datasource للاختبارات
  /// - أو نستخدم الافتراضي
  TripEventsService({TripEventsDatasource? ds})
      : _ds = ds ?? TripEventsDatasource();

  /// يسجل وصول السائق للنقطة (ARRIVED)
  Future<void> logArrived({
    required String tripId,
    required String stopId,
    required String passengerId,
  }) {
    return _ds.addEvent(
      tripId: tripId,
      type: "ARRIVED",
      stopId: stopId,
      passengerId: passengerId,
    );
  }

  /// يسجل صعود الراكب (BOARDED)
  Future<void> logBoarded({
    required String tripId,
    required String stopId,
    required String passengerId,
  }) {
    return _ds.addEvent(
      tripId: tripId,
      type: "BOARDED",
      stopId: stopId,
      passengerId: passengerId,
    );
  }

  /// يسجل عدم حضور الراكب (NO_SHOW)
  Future<void> logNoShow({
    required String tripId,
    required String stopId,
    required String passengerId,
  }) {
    return _ds.addEvent(
      tripId: tripId,
      type: "NO_SHOW",
      stopId: stopId,
      passengerId: passengerId,
    );
  }

  /// يسجل إلغاء مرتبط بنقطة توقف (CANCELLED)
  /// byWho مثال: SYSTEM / DRIVER / PASSENGER
  Future<void> logCancelled({
    required String tripId,
    required String stopId,
    String byWho = "SYSTEM",
  }) {
    return _ds.addEvent(
      tripId: tripId,
      type: "CANCELLED",
      stopId: stopId,
      meta: {"by": byWho},
    );
  }

  /// يسجل اكتشاف تأخير عام في الرحلة (DELAY_DETECTED)
  /// [minutes] كم دقيقة تأخير
  Future<void> logDelayDetected({
    required String tripId,
    required int minutes,
  }) {
    return _ds.addEvent(
      tripId: tripId,
      type: "DELAY_DETECTED",
      meta: {"minutes": minutes},
    );
  }
}