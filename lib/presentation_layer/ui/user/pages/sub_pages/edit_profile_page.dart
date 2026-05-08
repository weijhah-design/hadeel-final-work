// استيراد المكتبات الأساسية والويدجت والخدمات
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/app_widgets.dart';
import '../../controllers/profile_controller.dart';
// استيراد خدمة اقتراحات المواقع من جوجل
import '../../../../../microservices/location_service/google_places_service.dart';
// مكتبة لإظهار قائمة اقتراحات أثناء الكتابة
import 'package:flutter_typeahead/flutter_typeahead.dart';

// صفحة تعديل بيانات الملف الشخصي (Stateful)
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.profileController});
  final ProfileController profileController;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

// حالة صفحة التعديل
class _EditProfilePageState extends State<EditProfilePage> {
  // تعريف متحكمات حقول النص (الاسم، الجوال، الخ)
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _idController;

  // متغيرات لحفظ المدينة والحي والإحداثيات
  String? _city;
  String? _district;
  double? _latitude;
  double? _longitude;
  
  bool _isSaving = false; // حالة حفظ البيانات

  @override
  void initState() {
    super.initState();
    // تعبئة الحقول بالبيانات الحالية لليوزر
    _nameController = TextEditingController(text: widget.profileController.name);
    _phoneController = TextEditingController(text: widget.profileController.phone);
    _emailController = TextEditingController(text: widget.profileController.email);
    _idController = TextEditingController(text: widget.profileController.nationalId);
    _city = widget.profileController.city;
    _district = widget.profileController.district;
    _latitude = widget.profileController.latitude;
    _longitude = widget.profileController.longitude;
  }

  @override
  void dispose() {
    // تنظيف الذاكرة وحذف المتحكمات عند الخروج
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _idController.dispose();
    super.dispose();
  }

  // دالة حفظ التغييرات وإرسالها للسيرفر
  Future<void> _saveChanges() async {
    setState(() => _isSaving = true); // بدء التحميل

    // استدعاء دالة التحديث من الكنترولر
    final success = await widget.profileController.updateProfile(
      newName: _nameController.text.trim(),
      newPhone: _phoneController.text.trim(),
      newEmail: _emailController.text.trim(),
      newNationalId: _idController.text.trim(),
      newCity: _city ?? '',
      newDistrict: _district ?? '',
      latitude: _latitude,
      longitude: _longitude,
    );

    if (!mounted) return;
    setState(() => _isSaving = false); // انتهاء التحميل

    // لو نجح الحفظ، أرجع لصفحة العرض وأظهر رسالة نجاح
    if (success) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ التعديلات بنجاح'),
          backgroundColor: AppColors.green,
        ),
      );
    } else {
      // لو فشل، أظهر رسالة خطأ
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حدث خطأ أثناء الحفظ. يرجى المحاولة مرة أخرى.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // الواجهة
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'تعديل البيانات',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          // زر الرجوع
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // حقل الاسم
              AppTextField(
                label: 'الاسم الكامل',
                hint: 'المستخدم',
                controller: _nameController,
              ),
              const SizedBox(height: 16),
              // حقل الجوال
              AppTextField(
                label: 'رقم الجوال',
                hint: '+966 5XXXXXXXX',
                controller: _phoneController,
                forceLTR: true, // أرقام الجوال يسار لليمين
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              // حقل الإيميل
              AppTextField(
                label: 'البريد الإلكتروني',
                hint: 'user@example.com',
                controller: _emailController,
                forceLTR: true,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              // حقل رقم الهوية
              AppTextField(
                label: 'رقم الهوية الوطنية',
                hint: '1XXXXXXXXX',
                controller: _idController,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              // زر اختيار المدينة (يفتح نافذة بحث جوجل)
              _buildLocationTrigger(
                label: 'المدينة',
                hint: 'بحث عن مدينة عبر خرائط جوجل...',
                value: _city,
                onTap: () => _showGooglePlacesPicker(
                  title: 'اختر المدينة',
                  isCity: true,
                  onSelected: (name, lat, lng) {
                    setState(() {
                      _city = name;
                      _latitude = lat;
                      _longitude = lng;
                      _district = null; // أصفر الحي لو غير المدينة
                    });
                  },
                ),
              ),
              const SizedBox(height: 16),
              // زر اختيار الحي
              _buildLocationTrigger(
                label: 'الحي',
                hint: 'بحث عن حي عبر خرائط جوجل...',
                value: _district,
                onTap: () {
                  // لازم يختار المدينة أول
                  if (_city == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('يرجى اختيار المدينة أولاً')),
                    );
                    return;
                  }
                  _showGooglePlacesPicker(
                    title: 'اختر الحي في $_city',
                    isCity: false,
                    onSelected: (name, lat, lng) {
                      setState(() {
                        _district = name;
                        _latitude = lat;
                        _longitude = lng;
                      });
                    },
                  );
                },
              ),
              const SizedBox(height: 32),
              // زر حفظ التعديلات
              AppPrimaryButton(
                text: 'حفظ التعديلات',
                isLoading: _isSaving,
                onPressed: _saveChanges,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // دالة تظهر نافذة سفلية للبحث في أماكن جوجل
  void _showGooglePlacesPicker({
    required String title,
    required bool isCity,
    required Function(String name, double lat, double lng) onSelected,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // عشان تأخذ مساحة كبيرة
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85, // طول النافذة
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
            // الخط اللي فوق في النافذة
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
                  // حقل البحث الذكي
                  TypeAheadField<Map<String, dynamic>>(
                    builder: (context, controller, focusNode) {
                      return TextField(
                        controller: controller,
                        focusNode: focusNode,
                        autofocus: true,
                        textDirection: TextDirection.rtl,
                        decoration: InputDecoration(
                          hintText: isCity ? 'ابحث عن اسم المدينة...' : 'ابحث عن اسم الحي (ضمن $_city)...',
                          hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
                          prefixIcon: const Icon(Icons.location_on_outlined, color: AppColors.btnStart),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      );
                    },
                    // دالة تجيب الاقتراحات من خدمة جوجل
                    suggestionsCallback: (pattern) async {
                      if (pattern.isEmpty) return [];
                      final query = isCity ? pattern : '$pattern, $_city';
                      return await GooglePlacesService.getSuggestions(query);
                    },
                    // كيف يظهر كل سطر في قائمة الاقتراحات
                    itemBuilder: (context, suggestion) {
                      return ListTile(
                        leading: const Icon(Icons.place, color: AppColors.textGrey),
                        title: Text(
                          suggestion['description'],
                          style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontFamily: 'Cairo'),
                          textDirection: TextDirection.rtl,
                        ),
                      );
                    },
                    // لما يختار واحد من الاقتراحات
                    onSelected: (suggestion) async {
                      final placeId = suggestion['place_id'];
                      if (placeId != null) {
                        // إظهار دائرة تحميل لين نجيب التفاصيل
                        showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (context) => const Center(child: CircularProgressIndicator(color: AppColors.btnStart)),
                        );
                        
                        // جلب الإحداثيات والاسم الدقيق من جوجل
                        final details = await GooglePlacesService.getPlaceDetails(placeId);
                        
                        if (mounted) Navigator.pop(context); // إخفاء دائرة التحميل

                        if (details != null) {
                          String finalName = isCity ? details['city'] : details['district'];
                          if (finalName == 'غير محدد' || finalName.isEmpty) {
                            final descParts = suggestion['description'].split(',');
                            finalName = descParts[0].trim();
                          }
                          // إرسال البيانات المختارة للدالة الأساسية
                          onSelected(finalName, details['lat'], details['lng']);
                        }
                      }
                      if (mounted) Navigator.pop(context); // إغلاق النافذة السفلية
                    },
                    // لو ما لقى نتائج
                    emptyBuilder: (context) => const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('لا توجد نتائج مطابقة', style: TextStyle(color: AppColors.textGrey), textAlign: TextAlign.center),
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

  // ويدجت بسيطة لعرض خانة اختيار الموقع (المدينة أو الحي)
  Widget _buildLocationTrigger({
    required String label,
    required String hint,
    required String? value,
    required VoidCallback onTap,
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
                    value != null && value.isNotEmpty ? value : hint,
                    style: TextStyle(
                      fontSize: 15,
                      color: value != null && value.isNotEmpty ? AppColors.textDark : AppColors.textHint,
                      fontWeight: value != null && value.isNotEmpty ? FontWeight.w600 : FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.location_on, size: 20, color: AppColors.textGrey),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
