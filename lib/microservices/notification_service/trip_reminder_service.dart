/*/*
======================================================================
اسم الملف: trip_reminder_service.dart

المسار:
lib/shared/services/notification_service/trip_reminder_service.dart

الهدف بعد هذا التعديل:
بعد اعتماد Cloud Functions كمصدر رئيسي للإشعارات الرسمية،
لم يعد هذا الملف ينشئ Timers ترسل إشعارات فعلية.

لماذا أبقيناه؟
──────────────────────────────
لأن بعض الكنترولرات والصفحات ما زالت تستدعي:
- scheduleDriverReminders()
- schedulePassengerEtaReminders()
- cancelTripReminders()

ولو حذفناه الآن قد نكسر اللوجك أو نضطر لتعديل عدة صفحات مرة واحدة.

ماذا يفعل الآن؟
──────────────────────────────
- يحتفظ بنفس الواجهات العامة (API)
- لا يرسل أي إشعار رسمي
- لا ينشئ Timers فعلية
- يطبع debug فقط لتوضيح أن المصدر الرسمي أصبح Cloud Functions

ما الفائدة؟
──────────────────────────────
1) منع تكرار الإشعارات
2) الحفاظ على التوافق مع الكود الحالي
3) تقليل المخاطرة أثناء الترحيل
4) إبقاء الباب مفتوحًا لو أردنا لاحقًا استخدامه فقط لرسائل UI محلية

======================================================================
*/

import 'dart:async';

import 'package:flutter/foundation.dart';

// ======================================================================
// TripReminderService — Singleton
// ======================================================================
class TripReminderService {
  TripReminderService._();
  static final TripReminderService instance = TripReminderService._();

  /// أبقينا هذه الخريطة فقط للحفاظ على التوافق مع الكود الحالي،
  /// لكنها الآن لن تحتوي Timers فعلية لأن الإشعارات الرسمية
  /// أصبحت من Cloud Functions.
  final Map<String, List<Timer>> _activeTimers = {};

  /// أبقيناه أيضًا للتوافق، مع أنه لم يعد ضروريًا فعليًا
  /// بعد إيقاف جدولة إشعارات ETA من Flutter.
  final Map<String, int> _lastScheduledEta = {};

  // ====================================================================
  // scheduleDriverReminders
  //
  // تم تعطيل الجدولة الرسمية من Flutter.
  // المصدر الرئيسي الآن:
  // Cloud Functions على trips/{tripId}
  // ====================================================================
  void scheduleDriverReminders({
    required String tripId,
    required String driverId,
    required String tripName,
    required DateTime startTime,
  }) {
    cancelTripReminders(tripId);

    debugPrint(
      'ℹ️ [TripReminderService Disabled] scheduleDriverReminders '
      'تم تعطيلها لأن Cloud Functions أصبحت المصدر الرئيسي للإشعارات الرسمية.',
    );
  }

  // ====================================================================
  // schedulePassengerEtaReminders
  //
  // تم تعطيل جدولة تنبيهات الراكب الرسمية من Flutter.
  // المصدر الرئيسي الآن هو Cloud Functions بناءً على rideStatus.
  //
  // أبقينا الدالة حتى لا نكسر الاستدعاءات الموجودة في
  // UserLiveTripController.
  // ====================================================================
  void schedulePassengerEtaReminders({
    required String passengerId,
    required String tripId,
    required int etaSeconds,
  }) {
    final key = '${tripId}_$passengerId';
    cancelTripReminders(key);

    _lastScheduledEta[passengerId] = etaSeconds;

    debugPrint(
      'ℹ️ [TripReminderService Disabled] schedulePassengerEtaReminders '
      'تم تعطيلها لأن Cloud Functions أصبحت المصدر الرئيسي للإشعارات الرسمية.',
    );
  }

  // ====================================================================
  // cancelTripReminders
  // ====================================================================
  void cancelTripReminders(String tripIdOrKey) {
    final timers = _activeTimers.remove(tripIdOrKey);
    if (timers != null) {
      for (final t in timers) {
        t.cancel();
      }
      debugPrint('🗑️ [Reminder] تم إلغاء ${timers.length} تنبيه لـ $tripIdOrKey');
    }
  }

  // ====================================================================
  // cancelAllReminders
  // ====================================================================
  void cancelAllReminders() {
    for (final timers in _activeTimers.values) {
      for (final t in timers) {
        t.cancel();
      }
    }
    _activeTimers.clear();
    _lastScheduledEta.clear();
    debugPrint('🗑️ [Reminder] تم إلغاء جميع التنبيهات');
  }

  /// سيبقى صفر غالبًا بعد تعطيل الجدولة الرسمية
  int get activeTimerCount =>
      _activeTimers.values.fold(0, (sum, list) => sum + list.length);
}

*/