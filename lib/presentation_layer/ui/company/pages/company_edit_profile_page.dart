// استيراد مكتبة فلاتر وقاعدة البيانات والثيم والويدجتات والجلسة وأدوات المواقع
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import '../../../shared/widgets/location_pickers.dart';

// صفحة تعديل ملف الشركة (تعديل البيانات الأساسية والمالية)
class CompanyEditProfilePage extends StatefulWidget {
  const CompanyEditProfilePage({
    super.key,
    required this.companyData,
  });

  final Map<String, dynamic>? companyData; // البيانات الحالية للشركة

  @override
  State<CompanyEditProfilePage> createState() => _CompanyEditProfilePageState();
}

// حالة صفحة تعديل الملف
class _CompanyEditProfilePageState extends State<CompanyEditProfilePage> {
  // تعريف جميع المتحكمات لكل حقول الإدخال
  late final TextEditingController _companyNameCtrl;
  late final TextEditingController _universityCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _commercialRegCtrl;
  late final TextEditingController _transportLicenseCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _accountNumberCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _beneficiaryNameCtrl;
  late final TextEditingController _companyDescriptionCtrl;
  late final TextEditingController _workingHoursCtrl;
  late final TextEditingController _termsCtrl;

  bool _isSaving = false; // حالة حفظ البيانات
  String? _selectedCity; // المدينة المختارة
  List<Map<String, dynamic>> _coverageAreas = []; // لستة أحياء التغطية

  @override
  void initState() {
    super.initState();
    final data = widget.companyData ?? {};
    // تعبئة الحقول بالبيانات القديمة عند فتح الصفحة
    _companyNameCtrl =
        TextEditingController(text: data['companyName'] as String? ?? '');
    _universityCtrl =
        TextEditingController(text: data['university'] as String? ?? '');
    _emailCtrl = TextEditingController(text: data['email'] as String? ?? '');
    _commercialRegCtrl =
        TextEditingController(text: data['commercialRegNumber'] as String? ?? '');
    _transportLicenseCtrl = TextEditingController(
        text: data['transportLicenseNumber'] as String? ?? '');
    _bankNameCtrl =
        TextEditingController(text: data['bankName'] as String? ?? '');
    _accountNumberCtrl =
        TextEditingController(text: data['accountNumber'] as String? ?? '');
    _priceCtrl =
        TextEditingController(text: (data['price'] ?? '').toString());
    _beneficiaryNameCtrl =
        TextEditingController(text: data['beneficiaryName'] as String? ?? '');
    _companyDescriptionCtrl =
        TextEditingController(text: data['companyDescription'] as String? ?? '');
    _workingHoursCtrl =
        TextEditingController(text: data['workingHours'] as String? ?? '');
    _termsCtrl =
        TextEditingController(text: data['termsAndConditions'] as String? ?? '');
    _selectedCity = data['city'] as String?;

    // معالجة لستة أحياء التغطية لو كانت موجودة
    if (data['coverageAreas'] is List) {
      _coverageAreas = (data['coverageAreas'] as List).map((e) {
        if (e is Map) {
          return Map<String, dynamic>.from(e);
        }
        return {'name': e.toString(), 'lat': 0.0, 'lng': 0.0};
      }).toList();
    }
  }

  @override
  void dispose() {
    // تنظيف الذاكرة من المتحكمات عند إغلاق الصفحة
    _companyNameCtrl.dispose();
    _universityCtrl.dispose();
    _emailCtrl.dispose();
    _commercialRegCtrl.dispose();
    _transportLicenseCtrl.dispose();
    _bankNameCtrl.dispose();
    _accountNumberCtrl.dispose();
    _priceCtrl.dispose();
    _beneficiaryNameCtrl.dispose();
    _companyDescriptionCtrl.dispose();
    _workingHoursCtrl.dispose();
    _termsCtrl.dispose();
    super.dispose();
  }

  // دالة حفظ التغييرات في الفايربيز
  Future<void> _saveProfile() async {
    final uid = UserSession.instance.uid;
    if (uid == null) return;

    setState(() => _isSaving = true);

    try {
      // تحديث وثيقة الشركة بالبيانات الجديدة
      await FirebaseFirestore.instance.collection('companies').doc(uid).update({
        'companyName': _companyNameCtrl.text.trim(),
        'university': _universityCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'commercialRegNumber': _commercialRegCtrl.text.trim(),
        'transportLicenseNumber': _transportLicenseCtrl.text.trim(),
        'bankName': _bankNameCtrl.text.trim(),
        'accountNumber': _accountNumberCtrl.text.trim(),
        'price': _priceCtrl.text.trim(),
        'beneficiaryName': _beneficiaryNameCtrl.text.trim(),
        'companyDescription': _companyDescriptionCtrl.text.trim(),
        'workingHours': _workingHoursCtrl.text.trim(),
        'termsAndConditions': _termsCtrl.text.trim(),
        'city': _selectedCity ?? '',
        'coverageAreas': _coverageAreas,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم حفظ التغييرات بنجاح'),
            backgroundColor: AppColors.green,
          ),
        );
        Navigator.pop(context); // الرجوع بعد الحفظ
      }
    } catch (e) {
      debugPrint('[CompanyEditProfile] Error saving: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل الحفظ: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'تعديل بيانات الشركة',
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
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── قسم البيانات العامة للشركة ──
              const _SectionLabel(title: 'بيانات الشركة'),
              const SizedBox(height: 12),
              AppTextField(
                label: 'اسم الشركة',
                hint: 'أدخل اسم الشركة',
                controller: _companyNameCtrl,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'الجامعة',
                hint: 'أدخل اسم الجامعة التي تخدمها الشركة',
                controller: _universityCtrl,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'رقم السجل التجاري',
                hint: 'أدخل رقم السجل التجاري',
                controller: _commercialRegCtrl,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'رقم رخصة النقل',
                hint: 'أدخل رقم رخصة مزاولة نشاط النقل',
                controller: _transportLicenseCtrl,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'البريد الإلكتروني',
                hint: 'example@company.com',
                controller: _emailCtrl,
              ),
              const SizedBox(height: 14),
              // وصف الشركة
              _buildMultilineField(
                label: 'نبذة عن الشركة',
                hint: 'أدخل وصفاً مختصراً عن الشركة وخدماتها...',
                controller: _companyDescriptionCtrl,
                maxLines: 3,
              ),
              const SizedBox(height: 14),
              // ساعات الدوام
              AppTextField(
                label: 'أوقات العمل',
                hint: 'مثال: السبت - الخميس من 7ص حتى 5م',
                controller: _workingHoursCtrl,
              ),
              const SizedBox(height: 14),
              // حقل الشروط
              _buildMultilineField(
                label: 'الشروط والأحكام',
                hint: 'أدخل شروط وأحكام استخدام الخدمة...',
                controller: _termsCtrl,
                maxLines: 4,
              ),
              const SizedBox(height: 14),
              // اختيار المدينة عبر الخرائط
              LocationPickers.buildLocationTrigger(
                label: 'المدينة',
                hint: 'بحث عن مدينة عبر خرائط جوجل...',
                value: _selectedCity,
                onTap: () => LocationPickers.showSingleLocationPicker(
                  context: context,
                  title: 'اختر المدينة',
                  isCity: true,
                  onSelected: (name, lat, lng) {
                    setState(() {
                      _selectedCity = name;
                      _coverageAreas.clear(); // تصفير الأحياء لو تغيرت المدينة
                    });
                  },
                ),
              ),
              const SizedBox(height: 14),
              // اختيار أحياء التغطية داخل المدينة
              _buildCoverageAreasSelection(),

              const SizedBox(height: 28),

              // ── قسم البيانات المالية للشركة ──
              const _SectionLabel(title: 'البيانات المالية'),
              const SizedBox(height: 12),
              AppTextField(
                label: 'اسم البنك',
                hint: 'أدخل اسم البنك',
                controller: _bankNameCtrl,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'رقم الحساب',
                hint: 'أدخل رقم الحساب البنكي',
                controller: _accountNumberCtrl,
              ),
              const SizedBox(height: 14),
              // صاحب الحساب
              AppTextField(
                label: 'اسم المستفيد',
                hint: 'اسم صاحب الحساب البنكي',
                controller: _beneficiaryNameCtrl,
              ),
              const SizedBox(height: 14),
              // رسوم الاشتراك الشهري
              AppTextField(
                label: 'الرسوم (ريال / شهر)',
                hint: 'أدخل الرسوم الشهرية',
                controller: _priceCtrl,
              ),

              const SizedBox(height: 32),

              // ── زر حفظ التعديلات ──
              SizedBox(
                width: double.infinity,
                height: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: AppGradients.primaryButton,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.btnStart.withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _isSaving ? null : _saveProfile,
                    child: _isSaving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'حفظ التغييرات',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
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
    );
  }

  // ويدجت اختيار أحياء التغطية وعرضها كبطاقات
  Widget _buildCoverageAreasSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LocationPickers.buildLocationTrigger(
          label: 'أحياء التغطية',
          hint: 'بحث عن أحياء عبر خرائط جوجل...',
          value: _coverageAreas.isNotEmpty ? 'تم تحديد ${_coverageAreas.length} أحياء' : null,
          onTap: () {
            if (_selectedCity == null || _selectedCity!.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('يرجى اختيار المدينة أولاً')),
              );
              return;
            }
            // فتح نافذة اختيار الأحياء
            LocationPickers.showMultipleCoverageAreasPicker(
              context: context,
              title: 'أحياء التغطية في $_selectedCity',
              currentCity: _selectedCity!,
              initialAreas: _coverageAreas,
              onConfirm: (newAreas) {
                setState(() => _coverageAreas = newAreas);
              },
            );
          },
        ),
        // عرض الأحياء المختارة
        if (_coverageAreas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _coverageAreas.map((areaData) {
                return Chip(
                  label: Text(
                    areaData['name'],
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: AppColors.fieldBg,
                  deleteIcon: const Icon(Icons.close, size: 16, color: AppColors.textGrey),
                  onDeleted: () {
                    setState(() {
                      _coverageAreas.removeWhere((a) => a['name'] == areaData['name']);
                    });
                  },
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: AppColors.divider),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  // مساعد لبناء حقول النصوص المتعددة (الوصف، الشروط)
  Widget _buildMultilineField({
    required String label,
    required String hint,
    required TextEditingController controller,
    int maxLines = 3,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: maxLines,
          textDirection: TextDirection.rtl,
          style: const TextStyle(
            fontSize: 15,
            color: AppColors.textDark,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 14,
              color: AppColors.textHint,
            ),
            filled: true,
            fillColor: AppColors.fieldBg,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}

// ويدجت بسيطة لعناوين الأقسام
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: AppColors.textDark,
      ),
    );
  }
}
