// استيراد المكتبات للواجهات والبحث الذكي والثيم وخدمات جوجل للمواقع
import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import '../theme/app_theme.dart';
import '../../../../microservices/location_service/google_places_service.dart';

// فئة تحتوي على دوال ثابتة لإظهار نوافذ اختيار الموقع (المدينة أو الحي)
class LocationPickers {
  /// تفتح نافذة سفلية للبحث واختيار موقع واحد (مثل مدينة أو حي واحد)
  static void showSingleLocationPicker({
    required BuildContext context,
    required String title,
    required bool isCity, // هل المطلوب مدينة أم حي؟
    String? currentCity, // المدينة الحالية (لتحديد نطاق البحث عن الأحياء)
    required Function(String name, double lat, double lng) onSelected, // دالة تنفذ عند الاختيار
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // للسماح للنافذة بأخذ مساحة أكبر
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        height: MediaQuery.of(sheetContext).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            // مقبض سحب النافذة
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // عنوان النافذة
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // حقل البحث الذكي (TypeAhead)
                  TypeAheadField<Map<String, dynamic>>(
                    builder: (context, controller, focusNode) {
                      return TextField(
                        controller: controller,
                        focusNode: focusNode,
                        autofocus: true,
                        textDirection: TextDirection.rtl,
                        decoration: InputDecoration(
                          hintText: isCity
                              ? 'ابحث عن اسم المدينة...'
                              : 'ابحث عن اسم الحي (ضمن $currentCity)...',
                          hintStyle: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textHint,
                          ),
                          prefixIcon: const Icon(Icons.location_on_outlined,
                              color: AppColors.btnStart),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      );
                    },
                    // دالة جلب الاقتراحات من جوجل عند الكتابة
                    suggestionsCallback: (pattern) async {
                      if (pattern.isEmpty) return [];
                      final query =
                          isCity ? pattern : '$pattern, $currentCity';
                      return await GooglePlacesService.getSuggestions(query);
                    },
                    // كيفية عرض كل اقتراح في القائمة
                    itemBuilder: (context, suggestion) {
                      return ListTile(
                        leading:
                            const Icon(Icons.place, color: AppColors.textGrey),
                        title: Text(
                          suggestion['description'],
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textDark,
                            fontFamily: 'Cairo',
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                      );
                    },
                    // ماذا يحدث عند اختيار اقتراح
                    onSelected: (suggestion) async {
                      final placeId = suggestion['place_id'];
                      if (placeId != null) {
                        // إظهار مؤشر تحميل
                        showDialog(
                          context: sheetContext,
                          barrierDismissible: false,
                          builder: (context) => const Center(
                              child: CircularProgressIndicator(
                                  color: AppColors.btnStart)),
                        );

                        // جلب الإحداثيات والتفاصيل من جوجل
                        final details = await GooglePlacesService.getPlaceDetails(placeId);

                        if (sheetContext.mounted) Navigator.pop(sheetContext); // إغلاق مؤشر التحميل

                        if (details != null) {
                          String finalName =
                              isCity ? details['city'] : details['district'];
                          // لو الاسم غير محدد، نأخذ الجزء الأول من الوصف
                          if (finalName == 'غير محدد' || finalName.isEmpty) {
                            final descParts =
                                suggestion['description'].split(',');
                            finalName = descParts[0].trim();
                          }
                          // إرجاع النتيجة
                          onSelected(finalName, details['lat'], details['lng']);
                        }
                      }
                      if (sheetContext.mounted) Navigator.pop(sheetContext); // إغلاق النافذة السفلية
                    },
                    // لو لم يتم العثور على نتائج
                    emptyBuilder: (context) => const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'لا توجد نتائج مطابقة',
                        style: TextStyle(color: AppColors.textGrey),
                        textAlign: TextAlign.center,
                      ),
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

  /// تفتح نافذة لاختيار عدة أحياء معاً (تغطية الشركة)
  static void showMultipleCoverageAreasPicker({
    required BuildContext context,
    required String title,
    required String currentCity,
    required List<Map<String, dynamic>> initialAreas, // الأحياء المختارة مسبقاً
    required Function(List<Map<String, dynamic>> newAreas) onConfirm, // عند تأكيد القائمة النهائية
  }) {
    // قائمة مؤقتة لإدارة الاختيارات داخل النافذة
    List<Map<String, dynamic>> tempSelected = List.from(initialAreas);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder( // لتحديث حالة النافذة بشكل مستقل
            builder: (context, setModalState) {
              return Container(
                height: MediaQuery.of(context).size.height * 0.85,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 50,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 16),
                          // حقل البحث عن الأحياء
                          TypeAheadField<Map<String, dynamic>>(
                            builder: (context, controller, focusNode) {
                              return TextField(
                                controller: controller,
                                focusNode: focusNode,
                                autofocus: true,
                                textDirection: TextDirection.rtl,
                                decoration: InputDecoration(
                                  hintText: 'ابحث عن اسم الحي (ضمن $currentCity)...',
                                  hintStyle: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textHint,
                                  ),
                                  prefixIcon: const Icon(
                                      Icons.location_on_outlined,
                                      color: AppColors.btnStart),
                                  filled: true,
                                  fillColor: AppColors.fieldBg,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              );
                            },
                            suggestionsCallback: (pattern) async {
                              if (pattern.isEmpty) return [];
                              final query = '$pattern, $currentCity';
                              return await GooglePlacesService.getSuggestions(
                                  query);
                            },
                            itemBuilder: (context, suggestion) {
                              return ListTile(
                                leading: const Icon(Icons.place,
                                    color: AppColors.textGrey),
                                title: Text(
                                  suggestion['description'],
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textDark,
                                    fontFamily: 'Cairo',
                                  ),
                                  textDirection: TextDirection.rtl,
                                ),
                              );
                            },
                            onSelected: (suggestion) async {
                              final placeId = suggestion['place_id'];
                              if (placeId != null) {
                                showDialog(
                                  context: sheetContext,
                                  barrierDismissible: false,
                                  builder: (context) => const Center(
                                      child: CircularProgressIndicator(
                                          color: AppColors.btnStart)),
                                );

                                final details = await GooglePlacesService
                                    .getPlaceDetails(placeId);

                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }

                                if (details != null) {
                                  String finalName = details['district'];
                                  if (finalName == 'غير محدد' ||
                                      finalName.isEmpty) {
                                    final descParts =
                                        suggestion['description'].split(',');
                                    finalName = descParts[0].trim();
                                  }

                                  // إضافة الحي للقائمة لو لم يكن مضافاً مسبقاً
                                  final exists = tempSelected.any(
                                      (area) => area['name'] == finalName);
                                  if (!exists) {
                                    setModalState(() {
                                      tempSelected.add({
                                        'name': finalName,
                                        'lat': details['lat'],
                                        'lng': details['lng'],
                                      });
                                    });
                                  } else {
                                    if (sheetContext.mounted) {
                                      ScaffoldMessenger.of(sheetContext)
                                          .showSnackBar(
                                        const SnackBar(
                                            content: Text('الحي مضاف مسبقاً')),
                                      );
                                    }
                                  }
                                }
                              }
                            },
                            emptyBuilder: (context) => const Padding(
                              padding: EdgeInsets.all(20),
                              child: Text(
                                'لا توجد نتائج مطابقة',
                                style: TextStyle(color: AppColors.textGrey),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // عرض الأحياء المختارة كبطاقات (Chips)
                    if (tempSelected.isNotEmpty)
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Align(
                            alignment: Alignment.topRight,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: tempSelected.map((areaData) {
                                final areaName =
                                    areaData['name']?.toString() ?? 'مجهول';
                                return Chip(
                                  label: Text(
                                    areaName,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white),
                                  ),
                                  backgroundColor: AppColors.btnStart,
                                  deleteIcon: const Icon(Icons.close,
                                      size: 18, color: Colors.white),
                                  // حذف حي من القائمة المؤقتة
                                  onDeleted: () {
                                    setModalState(() {
                                      tempSelected.removeWhere(
                                          (a) => a['name'] == areaName);
                                    });
                                  },
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      )
                    else
                      const Expanded(
                        child: Center(
                          child: Text(
                            'لم يتم إضافة أي أحياء بعد.',
                            style: TextStyle(color: AppColors.textHint),
                          ),
                        ),
                      ),
                    // زر التأكيد النهائي
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: AppGradients.primaryButton,
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () {
                              onConfirm(List.from(tempSelected)); // إرسال القائمة النهائية
                              Navigator.pop(sheetContext); // إغلاق النافذة
                            },
                            child: Text(
                              'تأكيد (${tempSelected.length} أحياء)',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  /// بناء حقل قابل للضغط يفتح اختيار الموقع (يستخدم في النماذج)
  static Widget buildLocationTrigger({
    required String label,
    required String hint,
    required String? value, // القيمة المختارة حالياً
    required VoidCallback onTap, // ماذا يحدث عند الضغط
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // عنوان الحقل
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.fieldBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    // عرض القيمة أو التلميح لو كانت فارغة
                    value != null && value.isNotEmpty ? value : hint,
                    style: TextStyle(
                      fontSize: 15,
                      color: value != null && value.isNotEmpty
                          ? AppColors.textDark
                          : AppColors.textHint,
                      fontWeight: value != null && value.isNotEmpty
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.location_on,
                    size: 20, color: AppColors.textGrey),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
