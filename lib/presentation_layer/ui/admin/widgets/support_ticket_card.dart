import 'package:flutter/material.dart';
import '../controllers/admin_support_controller.dart';
import '../models/support_ticket.dart';
import 'admin_reply_dialog.dart';
import '../../../shared/theme/app_theme.dart';

class SupportTicketCard extends StatelessWidget {
  final SupportTicket ticket;

  const SupportTicketCard({
    super.key,
    required this.ticket,
  });

  @override
  Widget build(BuildContext context) {
    final statusUI = _statusToUI(ticket.status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.fieldBg),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // أول عنصر في RTL = يمين
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                ticket.companyName,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),

          const SizedBox(width: 12),

          // ثاني عنصر في RTL = يسار
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StatusPill(
                label: statusUI.label,
                bg: statusUI.bg,
                border: statusUI.border,
                text: statusUI.text,
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => AdminReplyDialog(ticket: ticket),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.fieldBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.remove_red_eye_outlined,
                    size: 20,
                    color: AppColors.textGrey,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color border;
  final Color text;

  const _StatusPill({
    required this.label,
    required this.bg,
    required this.border,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
          color: text,
        ),
      ),
    );
  }
}

class _StatusUI {
  final String label;
  final Color bg;
  final Color border;
  final Color text;

  const _StatusUI({
    required this.label,
    required this.bg,
    required this.border,
    required this.text,
  });
}

_StatusUI _statusToUI(TicketStatus s) {
  switch (s) {
    case TicketStatus.newTicket:
      return const _StatusUI(
        label: 'جديد',
        bg: Color(0xFFEEF2FF),
        border: Color(0xFFC7D2FE),
        text: Color(0xFF3730A3),
      );
    case TicketStatus.replied:
      return const _StatusUI(
        label: 'تم الرد',
        bg: Color(0xFFECFDF5),
        border: Color(0xFFA7F3D0),
        text: Color(0xFF065F46),
      );
  }
}