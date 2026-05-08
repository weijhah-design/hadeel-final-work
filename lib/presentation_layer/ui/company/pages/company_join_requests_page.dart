// استيراد مكتبات الواجهات وقاعدة البيانات والثيم والجلسة والمتحكم الخاص بالطلبات
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import '../controllers/join_requests_controller.dart';

// صفحة عرض طلبات الانضمام للشركة (تبويبات: معلق، مقبول، مرفوض)
class CompanyJoinRequestsPage extends StatefulWidget {
  const CompanyJoinRequestsPage({super.key});

  @override
  State<CompanyJoinRequestsPage> createState() =>
      _CompanyJoinRequestsPageState();
}

// حالة صفحة طلبات الانضمام مع استخدام Ticker للتبويبات
class _CompanyJoinRequestsPageState extends State<CompanyJoinRequestsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController; // متحكم التبويبات

  // تعريف التبويبات الثلاثة وحالاتها في قاعدة البيانات
  static const List<Map<String, dynamic>> _tabs = [
    {'label': 'بإنتظار القبول', 'status': 'pending'},
    {'label': 'مقبولة', 'status': 'approved'},
    {'label': 'مرفوضة', 'status': 'rejected'},
  ];

  @override
  void initState() {
    super.initState();
    // تهيئة متحكم التبويبات بطول القائمة
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    // تنظيف المتحكم من الذاكرة
    _tabController.dispose();
    super.dispose();
  }

  // إنشاء نسخة من متحكم منطق الطلبات
  final JoinRequestsController _controller = JoinRequestsController();

  @override
  Widget build(BuildContext context) {
    final companyId = UserSession.instance.uid; // معرف الشركة الحالي

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه الواجهة عربي
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'طلبات الانضمام',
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
          // الجزء السفلي من الأبار يحتوي على أزرار التبويبات
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: Container(
              color: Colors.white,
              child: TabBar(
                controller: _tabController,
                indicatorColor: AppColors.btnStart,
                indicatorWeight: 3,
                labelColor: AppColors.btnStart,
                unselectedLabelColor: AppColors.textGrey,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                tabs: _tabs
                    .map((t) => Tab(text: t['label'] as String))
                    .toList(),
              ),
            ),
          ),
        ),
        body: companyId == null
            ? const Center(child: Text('يجب تسجيل الدخول')) // لو مو مسجل دخول
            : TabBarView(
                controller: _tabController,
                children: _tabs
                    .map((t) => _RequestsList(
                          companyId: companyId,
                          status: t['status'] as String,
                          controller: _controller,
                          onViewReceipt: (imageUrl) =>
                              _viewReceipt(context, imageUrl), // دالة عرض الإيصال
                        ))
                    .toList(),
              ),
      ),
    );
  }

  // دالة لعرض صورة إيصال الدفع في نافذة منبثقة
  void _viewReceipt(BuildContext context, String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا يوجد إيصال مرفق'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // عرض الصورة مع إمكانية التكبير والتصغير
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InteractiveViewer(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.btnStart),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(20),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.broken_image_rounded,
                            size: 48, color: Colors.grey),
                        SizedBox(height: 12),
                        Text('فشل تحميل الإيصال',
                            style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // زر إغلاق النافذة
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 32),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

}

// ── ويدجت عرض قائمة الطلبات لكل تبويب ──
class _RequestsList extends StatelessWidget {
  const _RequestsList({
    required this.companyId,
    required this.status,
    required this.controller,
    required this.onViewReceipt,
  });

  final String companyId;
  final String status;
  final JoinRequestsController controller;
  final void Function(String? imageUrl) onViewReceipt;

  // تنسيق التاريخ والوقت للعرض
  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')} - ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  // بناء شارة الحالة (أخضر للمقبول، أحمر للمرفوض، أصفر للمعلق)
  Widget _buildStatusBadge(String status) {
    Color bg;
    Color text;
    String label;
    switch (status) {
      case 'approved':
        bg = const Color(0xFFD1FAE5);
        text = const Color(0xFF065F46);
        label = 'مقبول';
        break;
      case 'rejected':
        bg = const Color(0xFFFFE4E6);
        text = const Color(0xFF9B1C1C);
        label = 'مرفوض';
        break;
      default:
        bg = const Color(0xFFFDE68A);
        text = const Color(0xFFB45309);
        label = 'بإنتظار الموافقة';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // جلب لستة الطلبات بناءً على الحالة من المتحكم
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: controller.streamRequests(companyId, status),
      builder: (context, snapshot) {
        final requests = snapshot.data ?? [];
        if (requests.isEmpty) {
          // عرض واجهة لو القائمة فاضية
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  status == 'pending'
                      ? Icons.person_add_alt_1_outlined
                      : status == 'approved'
                          ? Icons.check_circle_outline_rounded
                          : Icons.cancel_outlined,
                  size: 64,
                  color: AppColors.textGrey.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 16),
                Text(
                  status == 'pending'
                      ? 'لا توجد طلبات انضمام حالياً'
                      : status == 'approved'
                          ? 'لا توجد طلبات مقبولة'
                          : 'لا توجد طلبات مرفوضة',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          );
        }

        // عرض قائمة الطلبات باستخدام ListView
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: requests.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final data = requests[index];
            final userId = data['userId'] as String? ?? '';
            final requestId = data['id'] as String? ?? '';
            final requestedAt = data['requestedAt'] as Timestamp?;
            final currentStatus = data['status'] as String? ?? 'pending';

            // جلب تفاصيل المستخدم الإضافية (مثل الاسم والجوال)
            return FutureBuilder<Map<String, String?>>(
              future: controller.getDetails(userId, requestId),
              builder: (context, snap) {
                final userName =
                    snap.data?['name'] ?? 'جاري التحميل...';
                final userPhone = snap.data?['phone'] ?? '';
                final imageUrl = snap.data?['imageUrl'];

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // أيقونة المستخدم في الطلب
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: const Color(0xFFA794F5)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.person_add_alt_1_rounded,
                              color: Color(0xFFA794F5),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  userName,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                if (userPhone.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    userPhone,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textGrey,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                _buildStatusBadge(currentStatus),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (requestedAt != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.access_time_rounded,
                                size: 14, color: AppColors.textGrey),
                            const SizedBox(width: 4),
                            Text(
                              _formatDate(requestedAt.toDate()),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textGrey,
                              ),
                            ),
                          ],
                        ),
                      ],
                      // أزرار التحكم (تظهر فقط لو كان الطلب معلق)
                      if (currentStatus == 'pending') ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            // زر الرفض
                            Expanded(
                              child: SizedBox(
                                height: 40,
                                child: OutlinedButton.icon(
                                  onPressed: () => controller.reject(requestId),
                                  icon: const Icon(Icons.close_rounded,
                                      size: 18),
                                  label: const Text('رفض'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(
                                        color: Colors.red, width: 1.2),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(10),
                                    ),
                                    textStyle: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // زر القبول
                            Expanded(
                              child: SizedBox(
                                height: 40,
                                child: ElevatedButton.icon(
                                  onPressed: () => controller.approve(requestId),
                                  icon: const Icon(Icons.check_rounded,
                                      size: 18),
                                  label: const Text('قبول'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.green,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(10),
                                    ),
                                    textStyle: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // زر رؤية إيصال الدفع
                            SizedBox(
                              width: 44,
                              height: 40,
                              child: OutlinedButton(
                                onPressed: () => onViewReceipt(imageUrl),
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  foregroundColor: AppColors.btnStart,
                                  side: const BorderSide(
                                      color: AppColors.btnStart, width: 1.2),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Icon(
                                    Icons.visibility_rounded,
                                    size: 20),
                                ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // للطلبات المقبولة أو المرفوضة، نعرض فقط زر رؤية الإيصال
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 44,
                            height: 40,
                            child: OutlinedButton(
                              onPressed: () => onViewReceipt(imageUrl),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                foregroundColor: AppColors.btnStart,
                                side: const BorderSide(
                                    color: AppColors.btnStart, width: 1.2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Icon(Icons.visibility_rounded,
                                  size: 20),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
