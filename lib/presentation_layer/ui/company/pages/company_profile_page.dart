// هنا أستورد مكتبة فلاتر الأساسية
import 'package:flutter/material.dart';
// هنا أستورد مكتبة قاعدة البيانات (فايرستور)
import 'package:cloud_firestore/cloud_firestore.dart';
// هنا أستورد الثيم عشان الألوان والتصميم
import '../../../shared/theme/app_theme.dart';
// هنا أستورد ويدجت التطبيق المشتركة (أزرار وحقول)
import '../../../shared/widgets/app_widgets.dart';
// هنا أستورد صفحة تسجيل الدخول عشان أسجل خروج لها
import '../../auth/pages/login_page.dart';
// هنا أستورد صفحة تغيير الرقم السري
import '../../../shared/pages/change_password_page.dart';
// هنا أستورد صفحة معلومات التطبيق
import '../../../shared/pages/about_app_page.dart';
// هنا أستورد صفحة الدعم الفني
import '../../../shared/pages/support_page.dart';
// هنا أستورد صفحة معلومات الشركة
import 'company_my_info_page.dart';
// هنا أستورد الجلسة عشان أعرف المستخدم الحالي
import '../../../../microservices/auth_service/data/user_session.dart';

// هنا أستورد مكتبات عشان أتعامل مع الملفات والصور
import 'dart:io';
import 'package:image_picker/image_picker.dart';
// هنا أستورد مكتبة التخزين في فايربيس للصورة
import 'package:firebase_storage/firebase_storage.dart';

// هنا أنشئ صفحة حساب الشركة (Stateful لأن فيها بيانات تتغير)
class CompanyProfilePage extends StatefulWidget {
  // هنا مُنشئ الصفحة
  const CompanyProfilePage({super.key});

  // هنا أنشئ الحالة تبع الصفحة
  @override
  State<CompanyProfilePage> createState() => _CompanyProfilePageState();
}

// هنا كلاس الحالة لصفحة حساب الشركة
class _CompanyProfilePageState extends State<CompanyProfilePage> {
  // هنا أنشئ متغير لاسم الشركة الافتراضي
  String _companyName = 'شركة النقل';
  // هنا متغير يحفظ رابط صورة الحساب
  String? _profileImageUrl;
  // هنا متغير عشان أظهر حالة التحميل
  bool _isLoading = true;

  // هنا دالة تشتغل أول ما تفتح الصفحة
  @override
  void initState() {
    super.initState();
    // هنا أستدعي دالة تجيب بيانات الشركة
    _loadHeaderInfo();
  }

  // هنا دالة ترفع صورة الحساب الجديدة
  Future<void> _uploadProfileImage() async {
    // هنا أجيب رقم معرف المستخدم من الجلسة
    final uid = UserSession.instance.uid;
    // هنا أتحقق إذا ماله معرف، أوقف
    if (uid == null) return;

    // هنا أنشئ أداة اختيار الصور
    final picker = ImagePicker();
    // هنا أفتح المعرض عشان الشركة تختار صورة
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50, // أضغط الصورة للنص
      maxWidth: 800, // أصغر عرض الصورة
    );
    // إذا ما اختار صورة، أوقف
    if (image == null) return;

    // هنا أبدأ التحميل
    setState(() => _isLoading = true);

    try {
      // هنا أقرأ ملف الصورة
      final fileBytes = await File(image.path).readAsBytes();
      // هنا أحدد مسار الصورة في تخزين فايربيس
      final storageRef = FirebaseStorage.instance.ref().child('profiles/company_${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      // هنا أحدد نوع الملف (صورة)
      final metadata = SettableMetadata(contentType: 'image/jpeg');
      
      // هنا أرفع الصورة على السيرفر
      final uploadTask = storageRef.putData(fileBytes, metadata);
      final snapshot = await uploadTask;
      // هنا أجيب رابط الصورة بعد ما انرفعت
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      // هنا أحدث رابط الصورة في قاعدة البيانات
      await FirebaseFirestore.instance.collection('companies').doc(uid).update({'profileImageUrl': downloadUrl});
      
      // هنا أحدث واجهة التطبيق عشان تظهر الصورة الجديدة
      if (mounted) {
        setState(() => _profileImageUrl = downloadUrl);
        // هنا أظهر رسالة نجاح من تحت
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الشعار بنجاح')),
        );
      }
    } catch (e) {
      // هنا أطبع الخطأ لو صار مشكلة
      debugPrint('[CompanyProfile] Error uploading profile image: $e');
      // هنا أظهر رسالة خطأ للمستخدم
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء تحديث الصورة')),
        );
      }
    } finally {
      // هنا أوقف التحميل سواء نجح أو فشل
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // هنا دالة تجيب معلومات الشركة من قاعدة البيانات
  Future<void> _loadHeaderInfo() async {
    // هنا أجيب معرف الشركة
    final uid = UserSession.instance.uid;
    // لو ما فيه معرف، أوقف
    if (uid == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      // هنا أجيب بيانات الشركة من الفايرستور
      final companyDoc =
          await FirebaseFirestore.instance.collection('companies').doc(uid).get();
      // أتحقق إذا الوثيقة موجودة
      if (mounted && companyDoc.exists) {
        final data = companyDoc.data();
        // هنا أحدث المتغيرات بالبيانات اللي جاتني
        setState(() {
          _companyName = data?['companyName'] as String? ?? 'شركة النقل';
          _profileImageUrl = data?['profileImageUrl'] as String?;
          _isLoading = false; // أوقف التحميل
        });
      } else {
        // لو مافي بيانات أوقف التحميل
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      // هنا أطبع الخطأ لو ما قدرت أجيب البيانات
      debugPrint('[CompanyProfile] Error loading header info: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // هنا أبني واجهة الصفحة
  @override
  Widget build(BuildContext context) {
    // هنا أخلي اتجاه النصوص من اليمين لليسار (عربي)
    return Directionality(
      textDirection: TextDirection.rtl,
      // هنا أحمي المحتوى من القص فوق أو تحت (SafeArea)
      child: SafeArea(
        // هنا أتحقق لو قاعد يحمل أظهر دائرة التحميل
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.btnStart),
              )
            // لو خلص تحميل أظهر المحتوى اللي يقدر يسحبه (Scroll)
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20), // مسافة من الأطراف
                // هنا أرتب العناصر فوق بعض
                child: Column(
                  children: [
                    const SizedBox(height: 10),

                    // ── العنوان ──
                    // هنا أضبط العنوان يمين
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'حسابي', // أكتب عنوان الصفحة
                        // هنا أنسق النص
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── صورة الشركة ──
                    // هنا أخليه يقدر يضغط على الصورة لتغييرها
                    GestureDetector(
                      onTap: _uploadProfileImage, // عند الضغط أستدعي دالة الرفع
                      // هنا أرتب العناصر فوق بعض (عشان أيقونة الكاميرا)
                      child: Stack(
                        children: [
                          // هنا المربع اللي يحتوي على الصورة
                          Container(
                            width: 90, // العرض
                            height: 90, // الطول
                            // هنا أنسق المربع (لون، حواف، ظل، والصورة نفسها)
                            decoration: BoxDecoration(
                              color: AppColors.fieldBg,
                              borderRadius: BorderRadius.circular(25),
                              // لو فيه رابط صورة، أعرضها
                              image: _profileImageUrl != null
                                  ? DecorationImage(
                                      image: NetworkImage(_profileImageUrl!),
                                      fit: BoxFit.cover, // أخلي الصورة تملأ المربع
                                    )
                                  : null, // لو مافيه، أخليه فاضي
                              // هنا أسوي ظل للمربع
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5),
                                )
                              ],
                            ),
                            // لو مافيه صورة، أظهر أيقونة مبنى
                            child: _profileImageUrl == null
                                ? const Icon(
                                    Icons.business_rounded,
                                    size: 48,
                                    color: AppColors.textHint,
                                  )
                                : null,
                          ),
                          // هنا أحدد مكان أيقونة الكاميرا الصغيرة (تحت يمين)
                          Positioned(
                            bottom: -2,
                            right: -2,
                            // هنا دائرة الكاميرا
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: AppColors.btnStart, // لون الدائرة
                                shape: BoxShape.circle, // الشكل دائري
                              ),
                              // هنا أحط أيقونة الكاميرا
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // هنا أكتب اسم الشركة
                    Text(
                      _companyName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── خيارات الحساب ──
                    // هنا زر خيار "بياناتي"
                    AppProfileMenuItem(
                      icon: Icons.person_outline_rounded, // الأيقونة
                      text: 'بياناتي', // النص
                      // لما يضغط عليه يوديه لصفحة معلوماته
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CompanyMyInfoPage(),
                          ),
                        );
                        // Reload data in case image was updated
                        // هنا أحدث البيانات لو رجع لأنه ممكن غير الصورة هناك
                        _loadHeaderInfo();
                      },
                    ),

                    // هنا زر "تغيير كلمة المرور"
                    AppProfileMenuItem(
                      icon: Icons.lock_outline_rounded,
                      text: 'تغيير كلمة المرور',
                      // لما يضغط يوديه لصفحة تغيير الرقم السري
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ChangePasswordPage(),
                          ),
                        );
                      },
                    ),

                    // هنا زر "عن التطبيق"
                    AppProfileMenuItem(
                      icon: Icons.info_outline_rounded,
                      text: 'عن التطبيق',
                      // يوديه لصفحة عن التطبيق
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AboutAppPage()),
                        );
                      },
                    ),

                    const SizedBox(height: 20),

                    // ── تسجيل الخروج ──
                    // هنا زر "تسجيل الخروج"
                    AppPrimaryButton(
                      text: 'تسجيل الخروج',
                      // لما يضغط عليه
                      onPressed: () {
                        // هنا أمسح الجلسة
                        UserSession.instance.clear();
                        // هنا أوديه لصفحة تسجيل الدخول وأمسح كل الصفحات السابقة
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginPage()),
                          (route) => false,
                        );
                      },
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
