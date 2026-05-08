

import 'package:flutter/material.dart';
import '../controllers/admin_support_controller.dart';

class AdminSupportFilters extends StatelessWidget {
  final SupportCategory selected;
  final ValueChanged<SupportCategory> onChanged;

  const AdminSupportFilters({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _Chip(
              label: 'شركات',
              active: selected == SupportCategory.companies,
              onTap: () => onChanged(SupportCategory.companies),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Chip(
              label: 'سائقين',
              active: selected == SupportCategory.drivers,
              onTap: () => onChanged(SupportCategory.drivers),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Chip(
              label: 'ركاب',
              active: selected == SupportCategory.passengers,
              onTap: () => onChanged(SupportCategory.passengers),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: active ? const Color(0xFF2E3A43) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : const Color(0xFF374151),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}