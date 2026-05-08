import 'package:flutter/material.dart';
import '../../../../data/models/admin_profile_model.dart';
import 'labeled_readonly_field.dart';

class AdminProfileCard extends StatelessWidget {
  final AdminProfileModel data;
  final VoidCallback onEdit;
  final VoidCallback onChangePassword;

  const AdminProfileCard({
    super.key,
    required this.data,
    required this.onEdit,
    required this.onChangePassword,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'البيانات الشخصية',
            style: TextStyle(
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),

          // avatar
            
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const CircleAvatar(
                  radius: 50,
                  backgroundColor: Color(0xFFE5E7EB),
                  child: Icon(Icons.person, size: 40, color: Color(0xFF9CA3AF)),
                ),

                Positioned(
                  bottom: -4,
                  left: -4,
                  child: InkWell(
                    onTap: () {
                      // TODO: اختيار صورة لاحقاً
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E3A43),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.camera_alt_rounded, size: 18, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          Text(
            data.fullName,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),

          const SizedBox(height: 14),

          LabeledReadOnlyField(label: 'الاسم الكامل', value: data.fullName),
          const SizedBox(height: 10),

 LabeledReadOnlyField(label: 'رقم الهوية', value: data.nationalID),

const SizedBox(height: 10),
          const SizedBox(height: 10),
          LabeledReadOnlyField(label: 'رقم الجوال', value: data.phoneNumber),
          const SizedBox(height: 10),
          LabeledReadOnlyField(label: 'البريد الإلكتروني', value: data.email),
          const SizedBox(height: 10),
          LabeledReadOnlyField(
            label: 'كلمة المرور',
            value: '••••••••',
            suffixIcon: const Icon(
              Icons.edit,
              color: Color(0xFF2E3A43),
              size: 20,
            ),
            onSuffixTap: onChangePassword,
          ),

          const SizedBox(height: 16),

          // زر تعديل البيانات (غامق زي فيقما)
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: onEdit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E3A43),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                elevation: 0,
              ),
              child: const Text(
                'تعديل البيانات',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}