import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/support_ticket.dart';

// Filtering options for tickets
enum SupportFilter { all, newOnly, replied }

// Categories for support tickets based on sender role
enum SupportCategory { companies, drivers, passengers }

/// Controller handling support tickets for admin UI.
class AdminSupportController {
  // Currently selected filter in UI.
  SupportFilter selected = SupportFilter.all;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<List<SupportTicket>> ticketsStream(SupportFilter filter) {
    return _db
        .collection('complaints')
        .where('complaintType', isEqualTo: 'SUPPORT')
        .where('senderRole', isEqualTo: 'company')
        .snapshots()
        .map((snap) {
      var docs = snap.docs;

      if (filter == SupportFilter.newOnly) {
        docs = docs.where((doc) => doc['status'] == 'UNDER_REVIEW').toList();
      } else if (filter == SupportFilter.replied) {
        docs = docs.where((doc) => doc['status'] != 'UNDER_REVIEW').toList();
      }

      docs.sort((a, b) {
        final aTime = (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
        final bTime = (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
        if (aTime == null || bTime == null) return 0;
        return bTime.compareTo(aTime);
      });

      return docs.map((doc) => SupportTicket.fromDoc(doc)).toList();
    });
  }
}