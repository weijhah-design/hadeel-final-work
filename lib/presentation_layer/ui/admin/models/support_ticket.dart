// lib/presentation_layer/ui/admin/models/support_ticket.dart

import 'package:cloud_firestore/cloud_firestore.dart';

enum TicketStatus { newTicket, replied }

class SupportTicket {
  final String complaintId;
  final String companyName;
  final String? subject;
  final String description;
  final String senderRole;
  final String senderName;
  final String senderId;
  final TicketStatus status;
  final Timestamp? createdAt;
  final Timestamp? submittedAt;
  final Timestamp? repliedAt;
  final String? adminReply;

  const SupportTicket({
    required this.complaintId,
    required this.companyName,
    this.subject,
    required this.description,
    required this.senderRole,
    required this.senderName,
    required this.senderId,
    required this.status,
    this.createdAt,
    this.submittedAt,
    this.repliedAt,
    this.adminReply,
  });

  factory SupportTicket.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    String statusStr = (data['status'] ?? 'UNDER_REVIEW') as String;
    TicketStatus status = statusStr == 'RESOLVED' || statusStr == 'REPLIED'
        ? TicketStatus.replied
        : TicketStatus.newTicket;
    return SupportTicket(
      complaintId: doc.id,
      companyName: data['companyName'] as String? ?? 'شركة',
      subject: data['subject'] as String?,
      description: data['description'] as String? ?? '',
      senderRole: data['senderRole'] as String? ?? 'company',
      senderName: data['senderName'] as String? ?? '',
      senderId: data['senderId'] as String? ?? '',
      status: status,
      createdAt: data['createdAt'] as Timestamp?,
      submittedAt: data['submittedAt'] as Timestamp?,
      repliedAt: data['repliedAt'] as Timestamp?,
      adminReply: data['reply'] as String? ?? data['adminReply'] as String?,
    );
  }
}
