/*
======================================================================
اسم الملف:
trip_validation_rules.dart

المسار المقترح:
lib/domain/validation/trip_validation_rules.dart

الطبقة:
Domain Layer / Validation

الهدف من الملف:
تجميع الثوابت الرسمية المستخدمة في التحقق من صحة الحالات.

لماذا هذا الملف مهم؟
بدلاً من تكرار النصوص داخل validators مثل:
  'pickup'
  'BOARDED'
  'ARRIVED'

نجمعها هنا في مكان واحد حتى:
- نقلل الأخطاء الإملائية
- نوحد الكتابة
- نسهل الصيانة
- نجعل الـ validator أوضح

مهم:
هذه ليست Source of Truth بديلة عن shared_trip_enums.dart،
بل هي طبقة مساعدة للـ Validation فقط.
======================================================================
*/

abstract final class TripValidationRules {
  // ====================================================================
  // Trip Status
  // ====================================================================
  static const String scheduled = 'SCHEDULED';
  static const String active    = 'ACTIVE';
  static const String completed = 'COMPLETED';
  static const String cancelled = 'CANCELLED';

  // ====================================================================
  // Trip Phase
  // ====================================================================
  static const String pickup  = 'pickup';
  static const String dropoff = 'dropoff';

  // ====================================================================
  // Trip Stop / Passenger Operational Status
  // ====================================================================
  static const String pending    = 'PENDING';
  static const String arrived    = 'ARRIVED';
  static const String boarded    = 'BOARDED';
  static const String noShow     = 'NO_SHOW';
  static const String cancelledStop = 'CANCELLED';
  static const String droppedOff = 'DROPPED_OFF';

  // ====================================================================
  // Booking RideStatus
  // ====================================================================
  static const String waiting           = 'WAITING';
  static const String driverOnTheWay    = 'DRIVER_ON_THE_WAY';
  static const String rideArrived       = 'ARRIVED';
  static const String rideBoarded       = 'BOARDED';
  static const String dropoffInProgress = 'DROPOFF_IN_PROGRESS';
  static const String rideCompleted     = 'COMPLETED';
  static const String rideCancelled     = 'CANCELLED';

  // ====================================================================
  // Helpers
  // ====================================================================

  /// هل هذه الحالة تعتبر منتهية في مرحلة الالتقاط؟
  static bool isPickupHandledStatus(String status) {
    return status == boarded ||
        status == noShow ||
        status == cancelledStop;
  }

  /// هل هذه الحالة تمنع أي إجراء لاحق؟
  static bool isTerminalPassengerStatus(String status) {
    return status == noShow ||
        status == cancelledStop ||
        status == droppedOff;
  }

  /// هل يسمح للراكب بالدخول في dropoff؟
  static bool canEnterDropoff(String status) {
    return status == boarded;
  }
}