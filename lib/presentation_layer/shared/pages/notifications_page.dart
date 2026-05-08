/*
======================================================================
اسم الملف: notifications_page.dart

المسار:
lib/presentation_layer/shared/pages/notifications_page.dart
======================================================================
*/

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/helpers/notification_action_resolver.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/helpers/notification_catalog.dart';

import '../../ui/company/pages/company_join_requests_page.dart';
import '../../ui/company/pages/company_complaints_page.dart';
import '../pages/my_support_requests_page.dart';
import '../theme/app_theme.dart';

class NotificationsPage extends StatefulWidget {
  final String userId;
  final bool embedded;

  const NotificationsPage({
    super.key,
    required this.userId,
    this.embedded = false,
  });

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool _didMarkNonAction = false;

  @override
  void dispose() {
    _markNonActionNotificationsAsRead();
    super.dispose();
  }

  /*
  ======================================================================
  _markNonActionNotificationsAsRead
  ======================================================================
  */
  Future<void> _markNonActionNotificationsAsRead() async {
    if (_didMarkNonAction) return;
    _didMarkNonAction = true;

    final snap = await FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: widget.userId)
        .where('isRead', isEqualTo: false)
        .get();

    if (snap.docs.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    bool hasUpdates = false;

    for (final doc in snap.docs) {
      final data = doc.data();
      final type = data['type'] as String? ?? '';

      // نحافظ على منطق النسخة الجديدة:
      // لا نعلّم إشعارات الـ action كمقروءة تلقائيًا
      if (!NotificationCatalog.isActionType(type)) {
        batch.update(doc.reference, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
        hasUpdates = true;
      }
    }

    if (hasUpdates) {
      await batch.commit();
    }
  }

  /*
  ======================================================================
  _onNotificationTap
  ======================================================================

  منطق مدموج:
  1) نحاول أولًا بالـ resolver الجديد
  2) إذا لم يعالج النوع، نرجع للـ legacy fallback
  */
  Future<void> _onNotificationTap(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final type = data['type'] as String? ?? '';

    // الأنواع الجديدة التي تم تجهيزها في NotificationActionResolver
    const resolverHandledTypes = {
      'dropoffCompleted',
      'chatMessage',
    };

    if (resolverHandledTypes.contains(type)) {
      await NotificationActionResolver.handleTap(
        context: context,
        notificationId: docId,
        currentUserId: widget.userId,
        notificationData: data,
      );
      return;
    }

    // fallback للأنواع القديمة التي كانت موجودة في النسخة السابقة
    await _handleLegacyNotificationTap(context, docId, data);
  }

  /*
  ======================================================================
  _handleLegacyNotificationTap
  ======================================================================
  */
  Future<void> _handleLegacyNotificationTap(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final type = data['type'] as String? ?? '';

    // تعليم الإشعار كمقروء عند الضغط عليه
    await FirebaseFirestore.instance.collection('notifications').doc(docId).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });

    if (!context.mounted) return;

    switch (type) {
      case 'join_request':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const CompanyJoinRequestsPage(),
          ),
        );
        break;

      case 'complaint':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => Scaffold(
              backgroundColor: Colors.white,
              appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                centerTitle: true,
                title: const Text(
                  'الشكاوى',
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                leading: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: AppColors.textDark,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              body: const CompanyComplaintsPage(),
            ),
          ),
        );
        break;

      case 'support_reply':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const MySupportRequestsPage(),
          ),
        );
        break;

      // أي نوع قديم آخر غير مجهز:
      // فقط نعتبره مقروءًا بدون كسر الصفحة
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = widget.embedded
        ? FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: widget.userId)
            .where('isRead', isEqualTo: false)
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots()
        : FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: widget.userId)
            .orderBy('createdAt', descending: true)
            .limit(50)
            .snapshots();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: widget.embedded
            ? null
            : AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                centerTitle: true,
                title: const Text(
                  'التنبيهات',
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                leading: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: AppColors.textDark,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
        body: Column(
          children: [
            if (widget.embedded)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'التنبيهات',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.textDark,
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 48,
                            color: AppColors.textGrey.withValues(alpha: 0.4),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'حدث خطأ في تحميل التنبيهات',
                            style: TextStyle(
                              color: AppColors.textGrey,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final docs = snapshot.data?.docs ?? [];

                  if (docs.isEmpty) {
                    return const _EmptyState();
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const Divider(height: 32),
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data();

                      return GestureDetector(
                        onTap: () => _onNotificationTap(context, doc.id, data),
                        child: _NotificationItem(data: data),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationItem extends StatelessWidget {
  final Map<String, dynamic> data;

  const _NotificationItem({
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final String title = data['title'] as String? ?? '';
    final String body = data['body'] as String? ?? '';
    final String typeStr = data['type'] as String? ?? '';
    final bool isRead = data['isRead'] as bool? ?? true;
    final Timestamp? createdAt = data['createdAt'] as Timestamp?;

    final item = NotificationCatalog.resolve(typeStr);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: item.bgColor,
            shape: BoxShape.circle,
          ),
          child: Icon(
            item.icon,
            color: item.iconColor,
            size: 22,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: isRead ? FontWeight.w600 : FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              if (body.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textGrey.withValues(alpha: 0.85),
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    _timeAgo(createdAt),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textGrey,
                    ),
                  ),
                  const Spacer(),
                  if (item.requiresAction && item.actionLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.textDark,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        item.actionLabel!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _timeAgo(Timestamp? ts) {
    if (ts == null) return '';

    final diff = DateTime.now().difference(ts.toDate());

    if (diff.inSeconds < 60) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';

    return 'منذ ${(diff.inDays / 7).floor()} أسبوع';
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.btnStart.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.notifications_off_rounded,
              size: 38,
              color: AppColors.btnStart.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'لا توجد تنبيهات',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'ستظهر هنا الإشعارات المهمة  ',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textGrey,
            ),
          ),
        ],
      ),
    );
  }
}