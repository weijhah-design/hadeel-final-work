import 'package:flutter/material.dart';

class AdminQuickFilters extends StatelessWidget {
  const AdminQuickFilters({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          // ✅ عشان "شركات" تكون يمين (بما إننا RTL، أول عنصر في Row بيظهر يمين)
          Expanded(
            child: _ChipItem(
              label: 'شركات',
              onPlusTap: () {
                // TODO: later -> open companies actions
              },
              onChipTap: () {
                // (اختياري) لو تبغي ضغط على الشيب نفسه
              },
            ),
          ),
          const SizedBox(width: 10),

          Expanded(
            child: _ChipItem(
              label: 'ركاب',
              onPlusTap: () {
                // TODO
              },
            ),
          ),
          const SizedBox(width: 10),

          Expanded(
            child: _ChipItem(
              label: 'سائقين',
              onPlusTap: () {
                // TODO
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipItem extends StatelessWidget {
  final String label;

  /// ✅ ضغط على علامة +
  final VoidCallback? onPlusTap;

  /// ✅ ضغط على الشيب نفسه (اختياري)
  final VoidCallback? onChipTap;

  const _ChipItem({
    required this.label,
    this.onPlusTap,
    this.onChipTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onChipTap, // لو ما تبغي ضغط كامل الشيب خليها null
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ✅ علامة + قابلة للضغط لحالها
            InkWell(
              onTap: onPlusTap,
              borderRadius: BorderRadius.circular(99),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(
                  Icons.add_circle,
                  size: 18,
                  color: Color(0xFF6B7280),
                ),
              ),
            ),
            const SizedBox(width: 8),

            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}