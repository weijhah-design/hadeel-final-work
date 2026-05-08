

/*
//(الكارد الأبيض الكبير اللي فيه الاسم والحقول والأزرار)

import 'package:flutter/material.dart';
import '../../driver/controllers/driver_account_controller.dart';
import 'labeled_readonly_field.dart';

class AccountProfileCard extends StatelessWidget {
  final DriverAccountData data;
  final VoidCallback onChangePassword;

  const AccountProfileCard({
    super.key,
    required this.data,
    required this.onChangePassword,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Column(
        children: [
          const Text(
            "البيانات الشخصية",
            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black87),
          ),
          const SizedBox(height: 16),

          //const SizedBox(height: 12),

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
              color: Color(0xFF2E3A43),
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

const SizedBox(height: 12),

/*
          Text(
            data.fullName,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            data.companyName,
            style: const TextStyle(
              color: Colors.black54,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          */

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFDFF5E6),
              borderRadius: BorderRadius.circular(20),
            ),
            
            child: Text(
              data.statusText,
              style: const TextStyle(
                color: Color(0xFF1B7A3A),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),


          const SizedBox(height: 18),
          LabeledReadonlyField(label: "الاسم الاول", value: data.fullName),
          const SizedBox(height: 12),
          LabeledReadonlyField(label: "الاسم الاخير", value: data.fullName),
          const SizedBox(height: 12),
          LabeledReadonlyField(label: "رقم الجوال", value: data.phone),
          const SizedBox(height: 12),
          LabeledReadonlyField(label: "اسم الشركة", value: data.companyName),
          const SizedBox(height: 12),
          LabeledReadonlyField(label: "الإيميل", value: data.Email),
          const SizedBox(height: 12),
          LabeledReadonlyField(
  label: "كلمة المرور",
  value: "************",
  isPassword: true,
  onSuffixTap: onChangePassword,
),

          const SizedBox(height: 16),

/*
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E3A43),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onChangePassword,
              child: const Text(
                "تغيير كلمة المرور",
                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
          */
        ],
      ),
    );
  }
}

*/
