import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../data/models/notification_model.dart';

/// خدمة التنبيهات: مسؤولة عن إدارة التنبيهات وإرسالها واستلامها في قاعدة البيانات.
class NotificationService {
  // نمط السينجلتون (Singleton)
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _db = FirebaseFirestore.instance;
  // الوصول السريع لمجموعة التنبيهات
  CollectionReference<Map<String, dynamic>> get _notifications =>
      _db.collection('notifications');

  /// جلب بث مباشر (Stream) للتنبيهات الخاصة بمستخدم معين، مرتبة من الأحدث للأقدم.
  /// تتطلب هذه الدالة إنشاء "فهرس مركب" (Composite Index) في الفايرستور.
  Stream<List<NotificationModel>> streamUserNotifications(String userId) {
    return _notifications
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true) // الترتيب التنازلي حسب تاريخ الإنشاء
        .limit(50) // جلب آخر 50 تنبيه فقط للأداء
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        // تحويل بيانات الفايرستور إلى نموذج NotificationModel
        return NotificationModel.fromFirestore(doc.id, doc.data());
      }).toList();
    });
  }

  /// إضافة تنبيه جديد في قاعدة البيانات
  Future<void> addNotification({
    required String userId, // معرف المستلم
    required String title, // عنوان التنبيه
    required String message, // نص التنبيه
    required String type, // نوع التنبيه (اشتراك، حجز، شكوى...)
  }) async {
    try {
      await _notifications.add({
        'userId': userId,
        'title': title,
        'message': message,
        'type': type,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false, // الحالة الافتراضية: غير مقروء
      });
      debugPrint('[NotificationService] Notification added: $title');
    } catch (e) {
      debugPrint('[NotificationService] Error adding notification: $e');
    }
  }

  /// جلب بث مباشر لعدد التنبيهات غير المقروءة (لعرض الشارة الحمراء في الواجهة)
  Stream<int> streamUnreadCount(String userId) {
    return _notifications
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// جعل جميع تنبيهات مستخدم معين "مقروءة" في عملية واحدة (Batch Update)
  Future<void> markAllAsRead(String userId) async {
    try {
      final unread = await _notifications
          .where('userId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();

      if (unread.docs.isEmpty) return;

      final batch = _db.batch(); // استخدام الـ Batch لتحديث عدة مستندات معاً
      for (var doc in unread.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit(); // تنفيذ التحديثات دفعة واحدة
      debugPrint('[NotificationService] Marked all as read for $userId');
    } catch (e) {
      debugPrint('[NotificationService] Error marking all as read: $e');
    }
  }

  /// جعل تنبيه محدد "مقروءاً" باستخدام معرفه
  Future<void> markAsRead(String notificationId) async {
    try {
      await _notifications.doc(notificationId).update({'isRead': true});
      debugPrint('[NotificationService] Marked $notificationId as read');
    } catch (e) {
      debugPrint('[NotificationService] Error marking as read: $e');
    }
  }
}
