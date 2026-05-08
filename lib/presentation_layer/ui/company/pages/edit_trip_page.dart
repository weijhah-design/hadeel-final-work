// استيراد المكتبات اللازمة للواجهات وإدارة الحالة والثيم والمتحكم ومساعد اختيار المواقع
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../shared/theme/app_theme.dart';
import '../controllers/trip_form_controller.dart';
import '../../../shared/widgets/location_pickers.dart';

// صفحة تعديل بيانات الرحلة
class EditTripPage extends StatelessWidget {
  final String tripId; // معرف الرحلة المراد تعديلها
  final Map<String, dynamic> tripData; // بيانات الرحلة الحالية

  const EditTripPage({
    super.key,
    required this.tripId,
    required this.tripData,
  });

  @override
  Widget build(BuildContext context) {
    // استخدام Provider لربط المتحكم بالواجهة وتهيئته ببيانات التعديل
    return ChangeNotifierProvider(
      create: (_) => TripFormController()..initForEdit(tripData, tripId),
      child: EditTripView(tripId: tripId),
    );
  }
}

// الواجهة الفعلية لصفحة التعديل
class EditTripView extends StatelessWidget {
  final String tripId;

  const EditTripView({super.key, required this.tripId});

  @override
  Widget build(BuildContext context) {
    // مراقبة التغيرات في المتحكم
    final ctrl = context.watch<TripFormController>();

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'تعديل بيانات الرحلة',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        // عرض مؤشر تحميل لو كان المتحكم مشغول
        body: ctrl.isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.btnStart),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: ctrl.formKey, // مفتاح الفورم للتحقق من الصحة
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── اسم الرحلة ──
                      _buildLabel('اسم الرحلة'),
                      const SizedBox(height: 8),
                      _buildTextField(
                        ctrl.titleController,
                        'أدخل اسم الرحلة',
                        Icons.title_rounded,
                        onChanged: (_) => ctrl.notifyListeners(), // تحديث الواجهة عند التغيير
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'مطلوب' : null,
                      ),

                      const SizedBox(height: 18),

                      // ── نوع الرحلة (ذهاب/عودة) ──
                      _buildLabel('نوع الرحلة'),
                      const SizedBox(height: 8),
                      _buildDropdownField(
                        'اختر نوع الرحلة',
                        ['ذهاب', 'عودة'],
                        ctrl.tripType,
                        (val) => ctrl.setTripType(val!),
                        Icons.swap_horiz_rounded,
                      ),

                      const SizedBox(height: 18),

                      // ── تاريخ ووقت الانطلاق ──
                      _buildLabel('تاريخ ووقت الانطلاق'),
                      const SizedBox(height: 8),
                      _buildDateTimeField(context, ctrl),

                      const SizedBox(height: 18),

                      // ── عدد مقاعد الحافلة ──
                      _buildLabel('عدد المقاعد'),
                      const SizedBox(height: 8),
                      _buildTextField(
                        ctrl.seatsController,
                        'مثال: 30',
                        Icons.airline_seat_recline_normal_rounded,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => ctrl.notifyListeners(),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'مطلوب';
                          final n = int.tryParse(v.trim());
                          if (n == null || n <= 0) return 'أدخل رقم صحيح';
                          return null;
                        },
                      ),

                      const SizedBox(height: 18),

                      // ── اختيار أحياء التغطية للرحلة ──
                      _buildLabel('أحياء التغطية'),
                      const SizedBox(height: 8),
                      _buildCoverageAreaPicker(context, ctrl),

                      const SizedBox(height: 22),

                      // ── تعيين سائق للرحلة (اختياري) ──
                      _buildLabel('تعيين سائق (اختياري)'),
                      const SizedBox(height: 8),
                      if (ctrl.isLoadingDrivers)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.btnStart,
                            ),
                          ),
                        )
                      else
                        _buildDriverDropdown(ctrl),

                      const SizedBox(height: 48),

                      // ── زر حفظ التعديلات النهائية ──
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            // تفعيل التدرج اللوني فقط لو كانت البيانات صحيحة
                            gradient: ctrl.isFormValid
                                ? AppGradients.primaryButton
                                : null,
                            color: ctrl.isFormValid ? null : AppColors.fieldBg,
                            boxShadow: ctrl.isFormValid
                                ? [
                                    BoxShadow(
                                      color: AppColors.btnStart
                                          .withValues(alpha: 0.3),
                                      blurRadius: 16,
                                      offset: const Offset(0, 8),
                                    ),
                                  ]
                                : [],
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: ctrl.isFormValid
                                ? () async {
                                    // استدعاء دالة التحديث من المتحكم
                                    final success = await context
                                        .read<TripFormController>()
                                        .updateTrip(tripId);
                                    if (success && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'تم تحديث بيانات الرحلة بنجاح'),
                                          backgroundColor: AppColors.green,
                                        ),
                                      );
                                      Navigator.pop(context); // الرجوع للخلف
                                    }
                                  }
                                : null,
                            child: Text(
                              'حفظ التعديلات',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: ctrl.isFormValid
                                    ? Colors.white
                                    : AppColors.textGrey
                                        .withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ── مساعد بناء عناوين الحقول ──
  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.textDark,
      ),
    );
  }

  // ── مساعد بناء حقل النص ──
  Widget _buildTextField(
    TextEditingController controller,
    String hint,
    IconData icon, {
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 15, color: AppColors.textDark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
        prefixIcon: Icon(icon, color: AppColors.textGrey, size: 22),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  // ── مساعد بناء حقل القائمة المنسدلة ──
  Widget _buildDropdownField(
    String hint,
    List<String> items,
    String value,
    void Function(String?) onChanged,
    IconData icon,
  ) {
    return DropdownButtonFormField<String>(
      value: value,
      items:
          items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.textGrey, size: 22),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  // ── مساعد بناء قائمة السائقين المنسدلة ──
  Widget _buildDriverDropdown(TripFormController ctrl) {
    return DropdownButtonFormField<String?>(
      value: ctrl.selectedDriverId,
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('بدون سائق حالياً'),
        ),
        ...ctrl.companyDrivers.map(
          (driver) => DropdownMenuItem<String?>(
            value: driver['id'],
            child: Text(driver['name'] ?? 'بدون اسم'),
          ),
        ),
      ],
      onChanged: (val) => ctrl.setSelectedDriver(val),
      decoration: InputDecoration(
        hintText: 'اختر السائق (اختياري)',
        prefixIcon: const Icon(Icons.person_outline_rounded,
            color: AppColors.textGrey, size: 22),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  // ── مساعد بناء حقل اختيار التاريخ والوقت ──
  Widget _buildDateTimeField(BuildContext context, TripFormController ctrl) {
    return GestureDetector(
      onTap: () async {
        // فتح نافذة اختيار التاريخ
        final date = await showDatePicker(
          context: context,
          initialDate: ctrl.selectedStartAt ?? DateTime.now(),
          firstDate: DateTime.now().subtract(const Duration(days: 365)),
          lastDate: DateTime.now().add(const Duration(days: 365)),
        );
        if (date != null && context.mounted) {
          // فتح نافذة اختيار الوقت
          final time = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(
                ctrl.selectedStartAt ?? DateTime.now()),
          );
          if (time != null) {
            final dt = DateTime(
                date.year, date.month, date.day, time.hour, time.minute);
            ctrl.setStartAt(dt); // حفظ التاريخ والوقت المختار في المتحكم
            ctrl.timeController.text =
                "${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${time.format(context)}";
          }
        }
      },
      child: AbsorbPointer(
        child: _buildTextField(
          ctrl.timeController,
          'تاريخ ووقت الانطلاق',
          Icons.calendar_today_rounded,
          validator: (v) => v == null || v.isEmpty ? 'مطلوب' : null,
        ),
      ),
    );
  }

  // ── مساعد بناء واجهة اختيار أحياء التغطية ──
  Widget _buildCoverageAreaPicker(
      BuildContext context, TripFormController ctrl) {
    return GestureDetector(
      onTap: () => _showCoverageSheet(context, ctrl),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: ctrl.selectedCoverageAreas.isEmpty
            ? Row(
                children: [
                  Icon(Icons.add_location_alt_outlined,
                      size: 20,
                      color: AppColors.textGrey.withValues(alpha: 0.6)),
                  const SizedBox(width: 10),
                  const Text(
                    'اضغط لاختيار أحياء التغطية',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textHint,
                    ),
                  ),
                ],
              )
            : Wrap(
                spacing: 8,
                runSpacing: 6,
                children: ctrl.selectedCoverageAreas.map((areaData) {
                  final areaName = areaData['name']?.toString() ?? 'مجهول';
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.btnStart.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color:
                              AppColors.btnStart.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          areaName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(width: 4),
                        // حذف الحي المختار
                        GestureDetector(
                          onTap: () => ctrl.removeCoverageArea(areaData),
                          child: Icon(Icons.close,
                              size: 14,
                              color: AppColors.textGrey
                                  .withValues(alpha: 0.6)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
      ),
    );
  }

  // ── إظهار نافذة اختيار الأحياء المتعددة ──
  void _showCoverageSheet(BuildContext context, TripFormController ctrl) {
    if (ctrl.companyCity == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('جاري تحميل بيانات الشركة...'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // استدعاء المساعد المشترك لاختيار الأحياء
    LocationPickers.showMultipleCoverageAreasPicker(
      context: context,
      title: 'أحياء التغطية في ${ctrl.companyCity}',
      currentCity: ctrl.companyCity!,
      initialAreas: ctrl.selectedCoverageAreas,
      onConfirm: (newAreas) => ctrl.setCoverageAreas(newAreas),
    );
  }
}
