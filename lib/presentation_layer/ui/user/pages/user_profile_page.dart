// هنا أستورد المكتبات الأساسية والويدجت
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
// هنا أستورد صفحة تسجيل الدخول عشان تسجيل الخروج
import '../../auth/pages/login_page.dart';
// هنا أستورد صفحة عرض البيانات الشخصية
import 'sub_pages/passenger_info_page.dart';
// هنا أستورد صفحات تغيير الباسورد وعن التطبيق
import '../../../shared/pages/change_password_page.dart';
import '../../../shared/pages/about_app_page.dart';
// هنا أستورد الكنترولرز لإدارة الملف الشخصي والعضوية والحجوزات
import '../controllers/profile_controller.dart';
import '../controllers/passenger_membership_controller.dart';
import '../controllers/passenger_booking_controller.dart';
import '../controllers/passenger_navigation_controller.dart';
// هنا أستورد الجلسة لمعرفة اليوزر الحالي
import '../../../../microservices/auth_service/data/user_session.dart';
// هنا مكتبات الصور والملفات
import 'dart:io';
import 'package:image_picker/image_picker.dart';

// هنا صفحة الملف الشخصي لليوزر (Stateful)
class UserProfilePage extends StatefulWidget {
  const UserProfilePage({super.key});

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

// هنا حالة صفحة الملف الشخصي
class _UserProfilePageState extends State<UserProfilePage> {
  // هنا أنشئ نسخة من كنترولر البروفايل
  final ProfileController _profileController = ProfileController();

  @override
  void initState() {
    super.initState();
    // هنا أبدأ أسمع لأي تغيير في بيانات البروفايل
    _profileController.addListener(_onProfileUpdate);
    // هنا أجيب بيانات اليوزر من السيرفر
    _profileController.fetchUserData();
  }

  @override
  void dispose() {
    // هنا أشيل المستمع وأحذف الكنترولر لما أطلع
    _profileController.removeListener(_onProfileUpdate);
    _profileController.dispose();
    super.dispose();
  }

  // دالة تحدث الواجهة لما تتغير البيانات
  void _onProfileUpdate() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // الواجهة مع اتجاه عربي
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        // لو قاعد يحمل أظهر دائرة، لو خلص أظهر المحتوى
        child: _profileController.isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.btnStart),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 8),

                    // ── العنوان ──
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'حسابي', // عنوان الصفحة
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── صورة اليوزر ──
                    // الضغط على الصورة يفتح الاستوديو لتغييرها
                    GestureDetector(
                      onTap: () async {
                        final ImagePicker picker = ImagePicker();
                        final XFile? image = await picker.pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 50,
                          maxWidth: 800,
                        );
                        if (image != null) {
                          final file = File(image.path);
                          final bytes = await file.readAsBytes();
                          // أرفع الصورة للسيرفر
                          final success = await _profileController.uploadProfileImage(bytes);
                          if (success && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم تحديث الصورة الشخصية بنجاح')),
                            );
                          } else if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('حدث خطأ أثناء تحديث الصورة')),
                            );
                          }
                        }
                      },
                      child: Stack(
                        children: [
                          // المربع اللي فيه الصورة
                          Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              color: AppColors.fieldBg,
                              borderRadius: BorderRadius.circular(25),
                              // لو فيه صورة أعرضها، لو مافيه أخليه فاضي
                              image: _profileController.profileImageUrl != null
                                  ? DecorationImage(
                                      image: NetworkImage(_profileController.profileImageUrl!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5),
                                )
                              ],
                            ),
                            // أيقونة يوزر لو مافيه صورة
                            child: _profileController.profileImageUrl == null
                                ? const Icon(
                                    Icons.person_rounded,
                                    size: 48,
                                    color: AppColors.textHint,
                                  )
                                : null,
                          ),
                          // أيقونة الكاميرا الصغيرة
                          Positioned(
                            bottom: -2,
                            right: -2,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: AppColors.btnStart,
                                shape: BoxShape.circle,
                              ),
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

                    // عرض اسم اليوزر
                    Text(
                      _profileController.name ?? 'المستخدم',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // عرض رقم الجوال
                    Text(
                      _profileController.phone ?? '',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textGrey,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // ── أزرار القائمة ──
                    // زر "البيانات الشخصية"
                    AppProfileMenuItem(
                      icon: Icons.person_outline_rounded,
                      text: 'البيانات الشخصية',
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PassengerInfoPage(
                              profileController: _profileController,
                            ),
                          ),
                        );
                        // أحدث البيانات لو رجعت عشان لو تعدل شي هناك
                        if (mounted) setState(() {});
                      },
                    ),

                    // زر "تغيير كلمة المرور"
                    AppProfileMenuItem(
                      icon: Icons.lock_outline_rounded,
                      text: 'تغيير كلمة المرور',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ChangePasswordPage(),
                        ),
                      ),
                    ),

                    // زر "عن التطبيق"
                    AppProfileMenuItem(
                      icon: Icons.info_outline_rounded,
                      text: 'عن التطبيق',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AboutAppPage()),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── زر تسجيل الخروج ──
                    AppPrimaryButton(
                      text: 'تسجيل الخروج',
                      onPressed: () {
                        // أمسح كل بيانات الجلسة والمتحكمات
                        context.read<PassengerMembershipController>().clear();
                        context.read<PassengerBookingController>().clear();
                        context.read<PassengerNavigationController>().clear();
                        UserSession.instance.clear();
                        // أرجع لصفحة تسجيل الدخول وأمسح كل اللي فات
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginPage()),
                          (route) => false,
                        );
                      },
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
      ),
    );
  }
}
