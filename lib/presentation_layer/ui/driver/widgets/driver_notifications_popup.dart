

import 'package:flutter/material.dart';
import '../../../../data/models/driver_notification_model.dart';

class DriverNotificationsPopup extends StatelessWidget {
  final List<DriverNotificationModel> notifications;

  const DriverNotificationsPopup({
    super.key,
    required this.notifications,
  });

  IconData _getIcon(String type) {
    switch (type) {
      case 'TRIP_STARTED':
      case 'TRIP_ASSIGNED':
      case 'TRIP_COMPLETED':
        return Icons.directions_bus_rounded;
      case 'MESSAGE':
        return Icons.mail_outline_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (notifications.isEmpty) {
      return const SizedBox(
        width: 280,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: Text(
              'لا توجد إشعارات',
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

   return SizedBox(
  width: 280,
  height: 260, // ارتفاع ثابت عشان الشكل يظل مرتب
  child: SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: notifications.map((item) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFFE5EEF8),
                child: Icon(
                  _getIcon(item.type),
                  size: 18,
                  color: const Color(0xFF374151),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      item.title,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    ),
  ),
);
  }
}