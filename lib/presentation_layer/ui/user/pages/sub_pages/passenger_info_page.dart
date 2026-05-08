// استيراد مكتبة فلاتر والثيم والكنترولر
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../controllers/profile_controller.dart';
// استيراد صفحة التعديل
import 'edit_profile_page.dart';

// صفحة عرض بيانات الراكب الشخصية (للقراءة فقط)
class PassengerInfoPage extends StatefulWidget {
  const PassengerInfoPage({super.key, required this.profileController});

  // الكنترولر اللي فيه بيانات اليوزر
  final ProfileController profileController;

  @override
  State<PassengerInfoPage> createState() => _PassengerInfoPageState();
}

// حالة صفحة عرض البيانات
class _PassengerInfoPageState extends State<PassengerInfoPage> {
  @override
  Widget build(BuildContext context) {
    // اختصار لاسم الكنترولر
    final pc = widget.profileController;

    // واجهة التطبيق
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'البيانات الشخصية', // عنوان الصفحة
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          // زر الرجوع
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            // زر "تعديل" في الزاوية فوق
            TextButton.icon(
              onPressed: () async {
                // يفتح صفحة تعديل البيانات
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditProfilePage(profileController: pc),
                  ),
                );
                // لما يرجع يحدث الواجهة عشان تظهر التعديلات الجديدة
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.btnStart),
              label: const Text(
                'تعديل',
                style: TextStyle(
                  color: AppColors.btnStart,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),

              // ── الصورة الرمزية (الأفاتار) ──
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.fieldBg,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    size: 44,
                    color: AppColors.textHint,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // عرض اسم اليوزر تحت الصورة
              Center(
                child: Text(
                  pc.name ?? '-',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // ── قسم المعلومات الشخصية ──
              const _SectionLabel(label: 'المعلومات الشخصية'),
              const SizedBox(height: 12),
              // عرض كل معلومة في سطر (اسم، جوال، هوية، الخ)
              _InfoRow(icon: Icons.badge_outlined, label: 'الاسم الكامل', value: pc.name ?? '-'),
              _InfoRow(icon: Icons.phone_outlined, label: 'رقم الجوال', value: pc.phone ?? '-'),
              _InfoRow(icon: Icons.credit_card_outlined, label: 'رقم الهوية الوطنية', value: pc.nationalId?.isNotEmpty == true ? pc.nationalId! : '-'),
              _InfoRow(icon: Icons.email_outlined, label: 'البريد الإلكتروني', value: pc.email?.isNotEmpty == true ? pc.email! : '-'),
              _InfoRow(icon: Icons.location_city_outlined, label: 'المدينة', value: pc.city?.isNotEmpty == true ? pc.city! : '-'),
              _InfoRow(icon: Icons.map_outlined, label: 'الحي', value: pc.district?.isNotEmpty == true ? pc.district! : '-'),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

// ويدجت بسيطة لعناوين الأقسام
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // الخط الملون اللي قبل العنوان
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            gradient: AppGradients.primaryButton,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
      ],
    );
  }
}

// ويدجت لعرض سطر معلومات واحد (أيقونة + اسم الحقل + قيمته)
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.fieldBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.textDark),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // اسم الحقل (زي "رقم الجوال")
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // قيمة الحقل (زي "05xxxxxx")
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
