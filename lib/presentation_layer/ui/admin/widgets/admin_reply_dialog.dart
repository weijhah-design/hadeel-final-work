import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/support_ticket.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';

class AdminReplyDialog extends StatefulWidget {
  final SupportTicket ticket;

  const AdminReplyDialog({Key? key, required this.ticket}) : super(key: key);

  @override
  State<AdminReplyDialog> createState() => _AdminReplyDialogState();
}

class _AdminReplyDialogState extends State<AdminReplyDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.ticket.adminReply != null) {
      _controller.text = widget.ticket.adminReply!;
    }
  }

  Future<void> _submitReply() async {
    final reply = _controller.text.trim();
    if (reply.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرجاء كتابة الرد')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await FirebaseFirestore.instance
          .collection('complaints')
          .doc(widget.ticket.complaintId)
          .update({
        'reply': reply,
        'status': 'RESOLVED',
        'repliedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال الرد بنجاح')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في إرسال الرد: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReplied = widget.ticket.status == TicketStatus.replied;
    final senderRoleString = widget.ticket.senderRole == 'driver' 
        ? 'سائق' 
        : (widget.ticket.senderRole == 'company' ? 'شركة' : 'راكب');

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'رسالة من: ${widget.ticket.senderName} ($senderRoleString)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                if (widget.ticket.subject != null && widget.ticket.subject!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'الموضوع: ${widget.ticket.subject}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // عرض محتوى التذكرة
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.fieldBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.ticket.description,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textDark,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                
                // حقل الرد
                const Text(
                  'الرد على التذكرة:',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                AppTextField(
                  hint: 'اكتب ردك هنا...',
                  label: '',
                  controller: _controller,
                  maxLines: 4,
                ),
                const SizedBox(height: 28),
                
                AppPrimaryButton(
                  text: isReplied ? 'تحديث الرد' : 'إرسال الرد',
                  isLoading: _isSubmitting,
                  onPressed: _submitReply,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

