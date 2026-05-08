/*
======================================================================
اسم الملف:
trip_validation_result.dart

المسار المقترح:
lib/domain/validation/trip_validation_result.dart

الطبقة:
Domain Layer / Validation

الهدف من الملف:
تمثيل نتيجة التحقق من أي transition أو action داخل النظام.

لماذا هذا الملف مهم؟
- حتى لا نرجع bool فقط
- نحتاج نعرف:
  1) هل العملية صحيحة؟
  2) ما سبب الرفض؟
  3) ما كود الخطأ؟
- هذا يفيدنا في:
  - عرض رسالة واضحة في الواجهة
  - debugging
  - كتابة اختبارات
  - تتبع الأخطاء المنطقية

ملاحظات:
- valid  = العملية مسموحة
- invalid = العملية مرفوضة مع code + message
======================================================================
*/

class TripValidationResult {
  /// هل التحقق ناجح؟
  final bool isValid;

  /// كود الخطأ المنطقي إن وجد
  ///
  /// أمثلة:
  /// - BOARD_WRONG_PHASE
  /// - DROPOFF_INVALID_STATUS
  /// - PICKUP_NOT_FINISHED
  final String? code;

  /// رسالة مفهومة يمكن عرضها مباشرة في الواجهة أو اللوج
  final String message;

  const TripValidationResult._({
    required this.isValid,
    required this.code,
    required this.message,
  });

  /// نتيجة ناجحة
  factory TripValidationResult.valid([String message = 'OK']) {
    return TripValidationResult._(
      isValid: true,
      code: null,
      message: message,
    );
  }

  /// نتيجة مرفوضة
  factory TripValidationResult.invalid({
    required String code,
    required String message,
  }) {
    return TripValidationResult._(
      isValid: false,
      code: code,
      message: message,
    );
  }

  @override
  String toString() {
    if (isValid) {
      return 'TripValidationResult(valid: true, message: $message)';
    }
    return 'TripValidationResult(valid: false, code: $code, message: $message)';
  }
}