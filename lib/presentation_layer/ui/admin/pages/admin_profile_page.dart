import 'package:flutter/material.dart';
import '../controllers/admin_profile_controller.dart';
import '../../auth/pages/login_page.dart';
import '../../admin/pages/admin_shell_page.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';

/// صفحة حساب المسؤول.
/// تعرض بيانات الأدمن (الاسم، الهاتف، الهوية، البريد)، وتتيح له تعديل بياناته أو تغيير كلمة المرور.
class AdminProfilePage extends StatefulWidget {
  const AdminProfilePage({super.key});

  @override
  State<AdminProfilePage> createState() => _AdminProfilePageState();
}

class _AdminProfilePageState extends State<AdminProfilePage> {
  // كنترولر بيانات الأدمن
  final AdminProfileController _controller = AdminProfileController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // نحمّل بيانات الأدمن فقط إذا لم تكن محملة بعد وليس جاري تحميلها
    if (_controller.data.uid.isEmpty && !_controller.isLoading) {
      _controller.loadAdminAccountData();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      // ListenableBuilder يُعيد بناء الواجهة تلقائياً عند إطلاق notifyListeners من الكنترولر
      child: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, child) {
            if (_controller.isLoading) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.btnStart),
              );
            }

            // عرض رسالة خطأ مع زر إعادة المحاولة عند فشل تحميل البيانات
            if (_controller.errorMessage != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.red, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        _controller.errorMessage!,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () => _controller.loadAdminAccountData(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.textDark,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              );
            }

            // نجلب بيانات الأدمن من الكنترولر لعرضها في الواجهة
            final data = _controller.data;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(
                    children: [
                      const Text(
                        'حسابي',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(
                          Icons.support_agent_rounded,
                          color: AppColors.textDark,
                          size: 24,
                        ),
                        onPressed: () {
                          AdminShellPage.shellKey.currentState?.changeTab(2);
                        },
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.notifications_none_rounded,
                          color: AppColors.textDark,
                          size: 24,
                        ),
                        onPressed: () {
                          // TODO: notifications page
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppColors.divider),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Column(
                      children: [
                        const SizedBox(height: 12),

                        // ── صورة اليوزر ──
                        GestureDetector(
                          onTap: () {
                            // TODO: اختيار صورة لاحقاً
                          },
                          child: Stack(
                            children: [
                              Container(
                                width: 90,
                                height: 90,
                                decoration: BoxDecoration(
                                  color: AppColors.fieldBg,
                                  borderRadius: BorderRadius.circular(25),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, 5),
                                    )
                                  ],
                                ),
                                child: const Icon(
                                  Icons.person_rounded,
                                  size: 48,
                                  color: AppColors.textHint,
                                ),
                              ),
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

                        Text(
                          data.fullName.isNotEmpty ? data.fullName : 'المسؤول',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          data.phoneNumber.isNotEmpty ? data.phoneNumber : '',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textGrey,
                          ),
                        ),

                        const SizedBox(height: 32),

                        // ── بيانات المشرف ──
                        _AdminInfoRow(
                          icon: Icons.badge_outlined,
                          label: 'رقم الهوية',
                          value: data.nationalID.isNotEmpty ? data.nationalID : '-',
                        ),
                        _AdminInfoRow(
                          icon: Icons.email_outlined,
                          label: 'البريد الإلكتروني',
                          value: data.email.isNotEmpty ? data.email : '-',
                        ),
                        _AdminInfoRow(
                          icon: Icons.lock_outline_rounded,
                          label: 'كلمة المرور',
                          value: '••••••••',
                          showEditIcon: true,
                          onEdit: () {
                            _controller.onChangePassword(context);
                          },
                        ),

                        const SizedBox(height: 28),

                        // ── أزرار التعديل وتسجيل الخروج ──
                        AppPrimaryButton(
                          text: 'تعديل البيانات',
                          onPressed: () {
                            _controller.onEditProfile(context);
                          },
                        ),
                        
                        const SizedBox(height: 16),
                        
                        AppPrimaryButton(
                          text: 'تسجيل الخروج',
                          onPressed: () {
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
              ],
            );
          },
        ),
      ),
    );
  }
}

// ويجت لعرض سطر معلومات واحد للأدمن (أيقونة + تسمية + قيمة)، مع خيار أيقونة التعديل.
class _AdminInfoRow extends StatelessWidget {
  const _AdminInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.showEditIcon = false,
    this.onEdit,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool showEditIcon;
  final VoidCallback? onEdit;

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
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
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
            if (showEditIcon)
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.textDark),
                onPressed: onEdit,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
          ],
        ),
      ),
    );
  }
}