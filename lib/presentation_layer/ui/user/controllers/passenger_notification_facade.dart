// استيراد الجلسة وخدمة التنبيهات
import 'package:flutter_weijhah_app/microservices/auth_service/data/user_session.dart';
import 'package:flutter_weijhah_app/microservices/notification_service/notification_service.dart';

// واجهة برمجية (Facade) لتبسيط إرسال التنبيهات المحلية للراكب
class PassengerNotificationFacade {
  
  // دالة ترسل تنبيه بخصوص حالة العضوية (مقبول أو مرفوض)
  static void notifySubscriptionStatus(String status, String? companyName) {
    final uid = UserSession.instance.uid; // معرف اليوزر الحالي
    if (uid == null) return;

    // لو انقبل الطلب
    if (status == 'approved') {
      NotificationService.instance.addNotification(
        userId: uid,
        title: 'تم قبول طلب انضمامك',
        message: 'تمت الموافقة على طلب انضمامك لشركة ${companyName ?? "النقل"}. يمكنك الآن حجز الرحلات.',
        type: 'subscription', // نوع التنبيه: اشتراك
      );
    } 
    // لو انرفض الطلب
    else if (status == 'rejected') {
      NotificationService.instance.addNotification(
        userId: uid,
        title: 'تم رفض طلب انضمامك',
        message: 'للأسف تم رفض طلب انضمامك لشركة ${companyName ?? "النقل"}. يمكنك تقديم طلب جديد.',
        type: 'subscription',
      );
    }
  }

  // دالة ترسل تنبيه بنجاح حجز رحلة معينة
  static void notifyBookingSuccess(String tripTitle) {
    final uid = UserSession.instance.uid;
    if (uid != null) {
      NotificationService.instance.addNotification(
        userId: uid,
        title: 'تم حجز الرحلة بنجاح',
        message: 'تم حجز رحلتك "$tripTitle" بنجاح.',
        type: 'booking', // نوع التنبيه: حجز
      );
    }
  }
}
