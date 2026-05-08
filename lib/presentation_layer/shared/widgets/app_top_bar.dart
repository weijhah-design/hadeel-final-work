// استيراد مكتبات فلاتر والتوثيق والتنبيهات والثيم
import 'package:flutter/material.dart';
import '../../../microservices/auth_service/data/user_session.dart';
import '../theme/app_theme.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/notifications_bell_button.dart';

// ويدجت الشريط العلوي المخصص للتطبيق
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    required this.title, // عنوان الصفحة
    this.onNotificationsTap, // موجودة مؤقتًا للحفاظ على التوافق وعدم كسر الاستدعاءات القديمة
    this.onSupportTap, // ماذا يحدث عند ضغط زر الدعم
    this.showActions = false, // خيار لإظهار أو إخفاء الأزرار الجانبية
  });

  final String title;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onSupportTap;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0), // هوامش الشريط
      child: Row(
        children: [
          // مسافة وهمية في البداية لموازنة العنوان في المنتصف لو كانت الأزرار ظاهرة
          if (showActions)
            const SizedBox(width: 96) // مسافة تعادل عرض زرين
          else
            const SizedBox(width: 0),

          // عنوان الصفحة في المنتصف
          Expanded(
            child: Center(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ),

          // لو طلبنا إظهار الأزرار
          if (showActions) ...[
            // زر الدعم الفني
            IconButton(
              icon: const Icon(
                Icons.support_agent_rounded,
                color: AppColors.textDark,
                size: 24,
              ),
              onPressed: onSupportTap,
            ),

            // زر التنبيهات المشترك
            NotificationsBellButton(
              userId: UserSession.instance.uid ?? 'passenger_1',
              iconColor: AppColors.textDark,
            ),
          ],
        ],
      ),
    );
  }
}