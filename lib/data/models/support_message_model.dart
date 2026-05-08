
import 'package:cloud_firestore/cloud_firestore.dart';

class SupportMessageModel {
  final String complaintId;
  final String complaintType;
  final String description;

  final String driverId;
  final String senderId;
  final String senderName;
  final String senderRole;

  final String companyId;
  final String companyName;

  final String status;

  final String? passengerId;
  final String? bookingId;
  final String? tripId;

  final Timestamp? resolvedAt;
  final FieldValue createdAt;
  final FieldValue submittedAt;
  final FieldValue updatedAt;

  SupportMessageModel({
    required this.complaintId,
    required this.complaintType,
    required this.description,
    required this.driverId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.companyId,
    required this.companyName,
    required this.status,
    this.passengerId,
    this.bookingId,
    this.tripId,
    this.resolvedAt,
    required this.createdAt,
    required this.submittedAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'complaintId': complaintId,
      'complaintType': complaintType,
      'description': description,
      'driverId': driverId,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'companyId': companyId,
      'companyName': companyName,
      'status': status,
      'passengerId': passengerId,
      'bookingId': bookingId,
      'tripId': tripId,
      'resolvedAt': resolvedAt,
      'createdAt': createdAt,
      'submittedAt': submittedAt,
      'updatedAt': updatedAt,
    };
  }
}