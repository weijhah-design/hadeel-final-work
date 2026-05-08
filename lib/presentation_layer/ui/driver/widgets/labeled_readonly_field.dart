import 'package:flutter/material.dart';

class LabeledReadonlyField extends StatelessWidget {
  final String label;
  final String value;

  final bool isPassword;
  final VoidCallback? onSuffixTap;

  const LabeledReadonlyField({
    super.key,
    required this.label,
    required this.value,
    this.isPassword = false,
    this.onSuffixTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.black54,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),

        const SizedBox(height: 6),

        TextField(
          readOnly: true, // ✅ بدل enabled:false

          decoration: InputDecoration(
            hintText: value,
            hintStyle: const TextStyle(
              color: Colors.black45,
              fontWeight: FontWeight.w600,
            ),

            suffixIcon: isPassword
                ? IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: Color(0xFF374151),
                    ),
                    onPressed: onSuffixTap,
                  )
                : null,

            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: const BorderSide(
                color: Color(0xFFE6E8EC),
              ),
            ),

            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: const BorderSide(
                color: Color(0xFFE6E8EC),
              ),
            ),

            filled: true,
            fillColor: const Color(0xFFF1F2F4),

            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ],
    );
  }
}