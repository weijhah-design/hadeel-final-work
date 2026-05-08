

import 'package:cloud_firestore/cloud_firestore.dart';

class JoinRequestModel {
  final String id;
  final String companyName;
  final Timestamp? requestedAt;
  final String status;
  final String companyId;
  final String userId;

  const JoinRequestModel({
    required this.id,
    required this.companyName,
    required this.requestedAt,
    required this.status,
    required this.companyId,
    required this.userId,
  });

  factory JoinRequestModel.fromJson(
      Map<String, dynamic> json, String id) {
    return JoinRequestModel(
      id: id,
      companyName: json['companyName'] ?? '',
      requestedAt: json['requestedAt'],
      status: json['status'] ?? '',
      companyId: json['companyId'] ?? '',
      userId: json['userId'] ?? '',
    );
  }
}