/*
======================================================================
اسم الملف المقترح:
notifications_bell_button.dart

المسار المقترح:
lib/presentation_layer/shared/widgets/notifications_bell_button.dart

الطبقة:
Presentation Layer / Shared / Widgets

الهدف من الملف:
تجميع منطق زر الإشعارات في Widget مشترك واحد
بدل تكراره في:
- صفحة الراكب الرئيسية
- صفحة السائق الرئيسية
- وأي صفحة أخرى مستقبلًا تحتاج نفس السلوك

[التعديل في هذه النسخة]
──────────────────────────────
تم الحفاظ على نفس اللوجك الأساسي،
مع تحسين آمن جدًا:

بعد إغلاق BottomSheet الخاص بالإشعارات:
- نعلّم non-action notifications كمقروءة فقط
- لا نحذفها من قاعدة البيانات
- حتى لا تعيد Cloud Functions إنشاء reminders القديمة من جديد

هذا لا يغيّر:
- شكل الجرس
- طريقة فتح اللوحة
- بنية notifications
- منطق action notifications
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/helpers/notification_catalog.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/pages/notifications_page.dart';

class NotificationsBellButton extends StatelessWidget {
  /*
  ======================================================================
  البيانات المطلوبة من الخارج
  ======================================================================
  */

  /// معرف المستخدم الذي سنجلب له الإشعارات
  final String userId;

  /*
  ======================================================================
  خصائص شكلية اختيارية
  ======================================================================
  */
  final Color iconColor;
  final double iconSize;
  final double badgeTop;
  final double badgeLeft;
  final bool openAsBottomSheet;

  const NotificationsBellButton({
    super.key,
    required this.userId,
    this.iconColor = const Color(0xFF111827),
    this.iconSize = 24,
    this.badgeTop = 6,
    this.badgeLeft = 6,
    this.openAsBottomSheet = true,
  });

  /*
  ======================================================================
  تعليم الإشعارات العادية غير المقروءة كمقروءة فقط
  ======================================================================

  مهم جدًا:
  لا نحذف الإشعارات من قاعدة البيانات هنا.

  لماذا؟
  لأن تذكيرات السائق (driver reminders) تعتمد على بقاء مستند الإشعار
  في Firestore حتى تعرف Cloud Functions أنه تم إرساله سابقًا
  عبر sentAt / documentId الثابت.

  لو حذفناه:
  قد تعيد Cloud Functions إنشاء نفس الإشعار مرة أخرى.
  */
  static Future<void> _consumeNonActionNotifications(String userId) async {
    final snap = await FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .get();

    if (snap.docs.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    bool hasChanges = false;

    for (final doc in snap.docs) {
      final data = doc.data();
      final type = data['type'] as String? ?? '';

      // لا نلمس action notifications
      // مثل الشات والتقييم
      if (!NotificationCatalog.isActionType(type)) {
        batch.update(doc.reference, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
        hasChanges = true;
      }
    }

    if (hasChanges) {
      await batch.commit();
    }
  }

  /*
  ======================================================================
  دالة مشتركة: فتح قائمة الإشعارات
  ======================================================================

  ماذا تفعل؟
  - تفتح NotificationsPage داخل BottomSheet
  - وبعد إغلاقها:
    نعلّم الإشعارات العادية كمقروءة
  */
  static Future<void> showNotificationsPanel(
    BuildContext context,
    String userId,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.70,
        minChildSize: 0.40,
        maxChildSize: 0.92,
        snap: true,
        snapSizes: const [0.70, 0.92],
        builder: (ctx, scrollCtrl) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // ─────────────────────────────────────────────────────
              // مؤشر السحب أعلى القائمة
              // ─────────────────────────────────────────────────────
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // ─────────────────────────────────────────────────────
              // صفحة الإشعارات نفسها
              // ─────────────────────────────────────────────────────
              Expanded(
                child: NotificationsPage(
                  userId: userId,
                  embedded: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // بعد إغلاق اللوحة:
    // نعلّم الإشعارات العادية كمقروءة فقط
    await _consumeNonActionNotifications(userId);
  }

  /*
  ======================================================================
  build
  ======================================================================
  */
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      // نقرأ فقط الإشعارات غير المقروءة
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        // عدد الإشعارات غير المقروءة
        final int unreadCount = snapshot.data?.docs.length ?? 0;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // ─────────────────────────────────────────────────────
            // زر الجرس
            // ─────────────────────────────────────────────────────
            IconButton(
              icon: Icon(
                unreadCount > 0
                    ? Icons.notifications_rounded
                    : Icons.notifications_none_rounded,
                color: iconColor,
                size: iconSize,
              ),
              onPressed: () async {
                if (openAsBottomSheet) {
                  await showNotificationsPanel(context, userId);
                } else {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => NotificationsPage(userId: userId),
                    ),
                  );

                  // حتى لو فُتحت كصفحة كاملة
                  await _consumeNonActionNotifications(userId);
                }
              },
            ),

            // ─────────────────────────────────────────────────────
            // badge حمراء عند وجود unread
            // ─────────────────────────────────────────────────────
            if (unreadCount > 0)
              Positioned(
                top: badgeTop,
                left: badgeLeft,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    unreadCount > 9 ? '9+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}