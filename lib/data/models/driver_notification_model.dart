
import 'package:cloud_firestore/cloud_firestore.dart';

class DriverNotificationModel {
  final String notificationId;
  final String title;
  final String subtitle;
  final String type;
  final bool isRead;
  final String userId;
  final String? referenceId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  DriverNotificationModel({
    required this.notificationId,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.isRead,
    required this.userId,
    this.referenceId,
    this.createdAt,
    this.updatedAt,
  });

  factory DriverNotificationModel.fromFirestore(
    Map<String, dynamic> data,
    String docId,
  ) {
    return DriverNotificationModel(
      notificationId: data['notificationId'] ?? docId,
      title: data['title'] ?? '',
      subtitle: data['body'] ?? '',
      type: data['type'] ?? '',
      isRead: data['isRead'] ?? false,
      userId: data['userId'] ?? '',
      referenceId: data['referenceId'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}