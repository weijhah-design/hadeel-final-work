// هنا أستورد مكتبات التعامل مع الملفات والواجهة
import 'dart:io';
import 'package:flutter/material.dart';
// هنا أستورد مكتبة قاعدة البيانات (فايرستور)
import 'package:cloud_firestore/cloud_firestore.dart';
// هنا أستورد مكتبة التخزين للصور
import 'package:firebase_storage/firebase_storage.dart';
// هنا أستورد مكتبة اختيار الصور من الاستوديو
import 'package:image_picker/image_picker.dart';
// هنا أستورد الثيم عشان الألوان
import '../../../shared/theme/app_theme.dart';
// هنا أستورد الجلسة عشان أعرف المستخدم الحالي
import '../../../../microservices/auth_service/data/user_session.dart';
// هنا أستورد صفحة تعديل البيانات
import 'company_edit_profile_page.dart';

// هنا أنشئ صفحة "بياناتي" للشركة (Stateful)
class CompanyMyInfoPage extends StatefulWidget {
  const CompanyMyInfoPage({super.key});

  @override
  State<CompanyMyInfoPage> createState() => _CompanyMyInfoPageState();
}

// هنا حالة صفحة بياناتي
class _CompanyMyInfoPageState extends State<CompanyMyInfoPage> {
  // هنا متغيرات لحفظ بيانات الشركة والمستخدم
  Map<String, dynamic>? _companyData;
  Map<String, dynamic>? _userData;
  // متغيرات لحالة التحميل والرفع
  bool _isLoading = true;
  bool _isUploadingImage = false;
  // أداة اختيار الصور
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    // أجيب البيانات أول ما تفتح الصفحة
    _loadProfile();
  }

  // هنا دالة تجيب البيانات من قاعدة البيانات
  Future<void> _loadProfile() async {
    final uid = UserSession.instance.uid; // أجيب معرف المستخدم
    if (uid == null) {
      setState(() => _isLoading = false);
      return;
    }
    try {
      // أجيب بيانات الشركة من جدول الشركات
      final companyDoc =
          await FirebaseFirestore.instance.collection('companies').doc(uid).get();
      // أجيب بيانات المستخدم من جدول المستخدمين
      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      
      if (mounted) {
        setState(() {
          _companyData = companyDoc.data();
          _userData = userDoc.data();
          _isLoading = false; // أوقف التحميل
        });
      }
    } catch (e) {
      debugPrint('[CompanyMyInfo] Error loading profile: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // هنا دالة ترفع صورة الشركة الجديدة
  Future<void> _pickAndUploadImage() async {
    // أفتح الاستوديو لاختيار صورة
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 80,
    );
    if (image == null) return;

    final uid = UserSession.instance.uid;
    if (uid == null) return;

    setState(() => _isUploadingImage = true); // أبدأ حالة الرفع

    try {
      final file = File(image.path);
      // أحدد مكان حفظ الصورة في السيرفر
      final ref = FirebaseStorage.instance
          .ref()
          .child('company_profiles/$uid.jpg');
      // أرفع الملف
      await ref.putFile(file);
      // أجيب رابط الصورة بعد الرفع
      final downloadUrl = await ref.getDownloadURL();

      // أحدث الرابط في قاعدة البيانات
      await FirebaseFirestore.instance
          .collection('companies')
          .doc(uid)
          .update({'profileImageUrl': downloadUrl});

      // أحدث الواجهة بالصورة الجديدة
      setState(() {
        _companyData?['profileImageUrl'] = downloadUrl;
        _isUploadingImage = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تحديث صورة الشركة بنجاح'),
            backgroundColor: AppColors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[CompanyMyInfo] Error uploading image: $e');
      setState(() => _isUploadingImage = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل رفع الصورة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // لو لسه بيحمل البيانات، أظهر دائرة التحميل
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.btnStart),
        ),
      );
    }

    // تجهيز البيانات للعرض
    final companyName = _companyData?['companyName'] as String? ?? 'شركة النقل';
    final profileImageUrl = _companyData?['profileImageUrl'] as String?;

    // بناء الواجهة مع اتجاه عربي
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark),
            onPressed: () => Navigator.pop(context),
          ),
          centerTitle: true,
          title: const Text(
            'بياناتي',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            // زر التعديل في الزاوية
            IconButton(
              icon: const Icon(Icons.edit_note_rounded, color: AppColors.btnStart, size: 28),
              onPressed: () async {
                // يوديني لصفحة التعديل
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CompanyEditProfilePage(companyData: _companyData),
                  ),
                );
                // لما أرجع، أحدث البيانات عشان لو تغيرت
                _loadProfile();
              },
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── القسم 1: البيانات الشخصية ──
                const _SectionHeader(title: 'البيانات الشخصية', icon: Icons.person_outline_rounded),
                const SizedBox(height: 12),
                _InfoTile(
                  icon: Icons.badge_outlined,
                  label: 'الاسم الكامل',
                  value: _userData?['name'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.phone_outlined,
                  label: 'رقم الجوال',
                  value: _userData?['phone'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.credit_card_outlined,
                  label: 'رقم الهوية',
                  value: _userData?['nationalId'] as String? ?? '-',
                ),

                const SizedBox(height: 32),

                // ── القسم 2: بيانات الشركة ──
                const _SectionHeader(title: 'بيانات الشركة', icon: Icons.business_outlined),
                const SizedBox(height: 12),
                
                // سطر صورة الشركة
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppColors.fieldBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'صورة الشركة',
                              style: TextStyle(fontSize: 11, color: AppColors.textGrey),
                            ),
                            Text(
                              'اضغط للتعديل',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textDark),
                            ),
                          ],
                        ),
                        // الضغط لتغيير الصورة
                        GestureDetector(
                          onTap: _isUploadingImage ? null : _pickAndUploadImage,
                          child: Stack(
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  image: profileImageUrl != null
                                      ? DecorationImage(
                                          image: NetworkImage(profileImageUrl),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                  border: Border.all(color: AppColors.divider),
                                ),
                                // إظهار مؤشر تحميل لو قاعد يرفع
                                child: _isUploadingImage
                                    ? const Center(
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.btnStart,
                                          ),
                                        ),
                                      )
                                    : profileImageUrl == null
                                        ? const Icon(
                                            Icons.add_a_photo_outlined,
                                            size: 24,
                                            color: AppColors.textHint,
                                          )
                                        : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                _InfoTile(
                  icon: Icons.business_center_outlined,
                  label: 'اسم الشركة',
                  value: companyName,
                ),
                _InfoTile(
                  icon: Icons.description_outlined,
                  label: 'رقم السجل التجاري',
                  value: _companyData?['commercialRegNumber'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.verified_outlined,
                  label: 'رقم رخصة النقل',
                  value: _companyData?['transportLicenseNumber'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.email_outlined,
                  label: 'البريد الإلكتروني',
                  value: _companyData?['email'] as String? ??
                      _userData?['email'] as String? ??
                      '-',
                ),
                _InfoTile(
                  icon: Icons.location_city_outlined,
                  label: 'المدينة',
                  value: _companyData?['city'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.account_balance_rounded,
                  label: 'الجامعة',
                  value: _companyData?['university'] as String? ?? '-',
                ),
                // عرض أحياء التغطية بدالة منفصلة
                _buildCoverageAreas(),
                // عرض النبذة
                _buildMultilineInfoTile(
                  icon: Icons.info_outline_rounded,
                  label: 'نبذة عن الشركة',
                  value: _companyData?['companyDescription'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.access_time_rounded,
                  label: 'أوقات العمل',
                  value: _companyData?['workingHours'] as String? ?? '-',
                ),
                // عرض الشروط
                _buildMultilineInfoTile(
                  icon: Icons.gavel_rounded,
                  label: 'الشروط والأحكام',
                  value: _companyData?['termsAndConditions'] as String? ?? '-',
                ),

                const SizedBox(height: 32),

                // ── القسم 3: البيانات المالية ──
                const _SectionHeader(title: 'البيانات المالية', icon: Icons.account_balance_outlined),
                const SizedBox(height: 12),
                _InfoTile(
                  icon: Icons.account_balance_outlined,
                  label: 'اسم البنك',
                  value: _companyData?['bankName'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.numbers_outlined,
                  label: 'رقم الحساب',
                  value: _companyData?['accountNumber'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.person_outline_rounded,
                  label: 'اسم المستفيد',
                  value: _companyData?['beneficiaryName'] as String? ?? '-',
                ),
                _InfoTile(
                  icon: Icons.payments_outlined,
                  label: 'الرسوم',
                  value: _companyData?['price'] != null
                      ? '${_companyData!['price']} ريال / شهر'
                      : '-',
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // دالة بناء عرض أحياء التغطية
  Widget _buildCoverageAreas() {
    final areas = _companyData?['coverageAreas'];
    List<String> areaList = [];
    // تحويل البيانات لشكل لستة نصوص
    if (areas is List) {
      for (var e in areas) {
        if (e is Map) {
          areaList.add(e['name']?.toString() ?? 'مجهول');
        } else {
          areaList.add(e.toString());
        }
      }
    } else if (_companyData?['district'] != null &&
        (_companyData!['district'] as String).isNotEmpty) {
      areaList = [_companyData!['district'] as String];
    }

    if (areaList.isEmpty) {
      return const _InfoTile(
        icon: Icons.map_outlined,
        label: 'أحياء التغطية',
        value: '-',
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.fieldBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.map_outlined, size: 20, color: AppColors.textDark),
                SizedBox(width: 14),
                Text('أحياء التغطية', style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
              ],
            ),
            const SizedBox(height: 8),
            // عرض الأحياء على شكل بطاقات صغيرة
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: areaList
                  .map((area) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.divider, width: 1),
                        ),
                        child: Text(
                          area,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textDark),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  // دالة بناء خانة معلومات تقبل أكثر من سطر (زي النبذة)
  Widget _buildMultilineInfoTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.fieldBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 20, color: AppColors.textDark),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textDark, height: 1.5),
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

// ويدجت عنوان القسم (زي البيانات الشخصية)
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            gradient: AppGradients.primaryButton,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark),
        ),
      ],
    );
  }
}

// ويدجت عرض المعلومة الواحدة (أيقونة، اسم، قيمة)
class _InfoTile extends StatelessWidget {
  const _InfoTile({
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
      padding: const EdgeInsets.only(bottom: 10),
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
                  Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textDark),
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
