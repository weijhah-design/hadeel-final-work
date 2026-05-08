// استيراد مكتبة فلاتر والثيم والصفحات الإدارية للشركة
import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';
import 'company_trips_page.dart';
import 'company_drivers_page.dart';
import 'company_passengers_page.dart';
import 'company_join_requests_page.dart';

// صفحة الإدارة المركزية للشركة (تحتوي على أزرار للانتقال للأقسام المختلفة)
class CompanyAddPage extends StatelessWidget {
  const CompanyAddPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            // خيار إدارة الرحلات
            _ManagementTile(
              icon: Icons.directions_bus_rounded,
              title: 'إدارة الرحلات',
              subtitle: 'إنشاء وإدارة الرحلات',
              color: const Color(0xFF6B9DF7),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CompanyTripsPage()),
              ),
            ),
            const SizedBox(height: 12),
            // خيار إدارة السائقين
            _ManagementTile(
              icon: Icons.airport_shuttle_outlined,
              title: 'إدارة السائقين',
              subtitle: 'عرض وإدارة حسابات السائقين',
              color: const Color(0xFFA5E6C1),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CompanyDriversPage()),
              ),
            ),
            const SizedBox(height: 12),
            // خيار إدارة الركاب المشتركين
            _ManagementTile(
              icon: Icons.people_outline_rounded,
              title: 'إدارة الركاب',
              subtitle: 'عرض وإدارة اشتراكات الركاب',
              color: const Color(0xFFF8B554),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const CompanyPassengersPage()),
              ),
            ),
            const SizedBox(height: 12),
            // خيار مراجعة طلبات الانضمام الجديدة
            _ManagementTile(
              icon: Icons.person_add_alt_1_outlined,
              title: 'طلبات الانضمام',
              subtitle: 'مراجعة طلبات الانضمام الجديدة',
              color: const Color(0xFFA794F5),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const CompanyJoinRequestsPage()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ويدجت مخصصة لعرض كل خيار إداري على شكل بطاقة
class _ManagementTile extends StatelessWidget {
  const _ManagementTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon; // الأيقونة
  final String title; // العنوان الرئيسي
  final String subtitle; // العنوان الفرعي
  final Color color; // اللون المميز
  final VoidCallback onTap; // الدالة عند الضغط

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            // ظل خفيف لإبراز البطاقة
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // حاوية الأيقونة مع خلفية شفافة من نفس اللون
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 28, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            // أيقونة سهم تشير لإمكانية الدخول
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 18,
              color: AppColors.textGrey,
            ),
          ],
        ),
      ),
    );
  }
}
