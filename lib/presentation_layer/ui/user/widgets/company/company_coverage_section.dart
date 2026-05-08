// استيراد مكتبة فلاتر والثيم ومديل الشركة
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../../data/models/company_model.dart';

// ويدجت تعرض مناطق التغطية للشركة مع خيار "عرض المزيد"
class CompanyCoverageSection extends StatelessWidget {
  const CompanyCoverageSection({super.key, required this.company});

  // بيانات الشركة الممررة للويدجت
  final CompanyModel company;

  @override
  Widget build(BuildContext context) {
    // بناء الحاوية (البطاقة)
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.fieldBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'مناطق التغطية', // عنوان القسم
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // أيقونة الصح الخضراء
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.green, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  // دالة تجيب نص مختصر لمناطق التغطية
                  _getShortCoverageText(),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Colors.black.withValues(alpha: 0.65),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // زر "عرض المزيد" يفتح نافذة سفلية فيها كل التفاصيل
          GestureDetector(
            onTap: () => _showDetailsModal(context),
            child: const Text(
              'عرض المزيد',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.btnStart,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // دالة تظهر نافذة سفلية فيها نبذة عن الشركة والمناطق التفصيلية وأوقات العمل
  void _showDetailsModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(24),
          child: ListView(
            controller: scrollController,
            children: [
              const Center(
                child: Text(
                  'تفاصيل الشركة',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text('نبذة عن الشركة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                (company.companyDescription != null && company.companyDescription!.isNotEmpty)
                    ? company.companyDescription!
                    : 'لا توجد نبذة متاحة حالياً',
                style: const TextStyle(height: 1.5, color: AppColors.textGrey),
              ),
              const SizedBox(height: 24),
              const Text('مناطق التغطية التفصيلية',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                _getFullCoverageText(),
                style: const TextStyle(height: 1.5, color: AppColors.textGrey),
              ),
              const SizedBox(height: 24),
              const Text('أوقات العمل',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                (company.workingHours != null && company.workingHours!.isNotEmpty)
                    ? company.workingHours!
                    : 'لا توجد معلومات حالياً',
                style: const TextStyle(height: 1.5, color: AppColors.textGrey),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // دالة تحول لستة المناطق لنص مختصر (أول منطقتين + "ومناطق أخرى")
  String _getShortCoverageText() {
    if (company.coverageAreas == null || company.coverageAreas!.isEmpty) {
      if (company.district.isNotEmpty) {
        return company.district;
      }
      return 'لا توجد مناطق محددة';
    }

    final List<String> areaNames = [];
    for (var area in company.coverageAreas!) {
      if (area is Map && area['name'] != null) {
        areaNames.add(area['name'].toString());
      } else if (area is String) {
        areaNames.add(area);
      }
    }

    if (areaNames.isEmpty) return 'لا توجد مناطق محددة';
    
    if (areaNames.length <= 2) {
      return areaNames.join('، ');
    } else {
      return '${areaNames[0]}، ${areaNames[1]} ومناطق أخرى';
    }
  }

  // دالة ترجع كل مناطق التغطية على شكل نقاط تحت بعض
  String _getFullCoverageText() {
    if (company.coverageAreas == null || company.coverageAreas!.isEmpty) {
      if (company.district.isNotEmpty) {
        return '- ${company.district}';
      }
      return 'لا توجد مناطق تغطية مسجلة';
    }

    final List<String> areaNames = [];
    for (var area in company.coverageAreas!) {
      if (area is Map && area['name'] != null) {
        areaNames.add('- ${area['name']}');
      } else if (area is String) {
        areaNames.add('- $area');
      }
    }
    
    if (areaNames.isEmpty) return 'لا توجد مناطق تغطية مسجلة';
    return areaNames.join('\n');
  }
}
