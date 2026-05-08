// استيراد المكتبات اللازمة للواجهات، الرسوم البيانية، وقاعدة البيانات
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart'; // مكتبة رسم المخططات البيانية (زي الدائرة اللي تورينا التقييمات)
import 'package:cloud_firestore/cloud_firestore.dart'; // عشان نقرأ البيانات حية من فايربيز
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart'; // الألوان الموحدة للتطبيق
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/app_top_bar.dart'; // شريط العنوان اللي فوق
import 'package:flutter_weijhah_app/presentation_layer/shared/widgets/app_widgets.dart'; // أزرار وودجتات جاهزة
import '../../../../microservices/company_service/company_service.dart'; // الخدمة اللي تسوي عمليات الشركة
import '../controllers/company_home_controller.dart'; // المتحكم اللي يدير بيانات الصفحة الرئيسية
import 'company_profile_page.dart'; // صفحة ملف الشركة
import 'company_add_page.dart'; // صفحة الإدارة (إضافة سائقين/ركاب)
import 'company_complaints_page.dart'; // صفحة استقبال الشكاوى
import 'company_drivers_page.dart'; // عشان نستخدم AddDriverForm اللي موجودة هنا
import 'company_passengers_page.dart'; // عشان نستخدم AddPassengerForm اللي موجودة هنا
import 'add_trip_page.dart'; // صفحة إضافة رحلة جديدة
import '../../../shared/pages/support_page.dart'; // صفحة الدعم الفني
import '../../../shared/pages/notifications_page.dart'; // صفحة التنبيهات
import '../../../../microservices/auth_service/data/user_session.dart'; // معلومات الجلسة الحالية للمستخدم

// الصفحة الرئيسية لشركة النقل، وهي "لوحة التحكم" (Dashboard)
class CompanyHomePage extends StatefulWidget {
  const CompanyHomePage({super.key});

  @override
  State<CompanyHomePage> createState() => _CompanyHomePageState();
}

class _CompanyHomePageState extends State<CompanyHomePage> {
  // متغير يحفظ إحنا في أي تبويب (الرئيسية، الإدارة، الخ)
  int _currentIndex = 0;
  // نسخة من المتحكم عشان نجيب منه الإحصائيات
  final CompanyHomeController _controller = CompanyHomeController();

  @override
  void initState() {
    super.initState();
    // أول ما تفتح الصفحة، نطلب من المتحكم يجيب لنا أرقام الإحصائيات من السيرفر
    _controller.fetchOverviewStats();
  }

  @override
  Widget build(BuildContext context) {
    // هذي القائمة فيها الصفحات اللي تطلع لما نضغط على الأيقونات اللي تحت (Bottom Nav)
    final List<Widget> pages = [
      _HomeTab(controller: _controller), // تبويب الإحصائيات
      const CompanyAddPage(), // تبويب الإدارة
      const CompanyComplaintsPage(), // تبويب الشكاوى
      const CompanyProfilePage(), // تبويب الملف الشخصي
    ];

    return Directionality(
      textDirection: TextDirection.rtl, // تحديد الاتجاه للعربية
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FB), // لون خلفية هادئ ونظيف
        body: SafeArea(
          child: Column(
            children: [
              // شريط العنوان اللي فوق، يتغير اسمه حسب الصفحة اللي إحنا فيها
              AppTopBar(
                title: _getTitle(),
                showActions: _currentIndex == 0, // نطلع أيقونات الدعم والتنبيهات بس في الصفحة الرئيسية
                onSupportTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportPage(hideFaq: true))),
  onNotificationsTap: () {},
              ),
              // نعرض الصفحة المختارة من القائمة فوق
              Expanded(child: pages[_currentIndex]),
            ],
          ),
        ),
        // شريط التنقل السفلي الملون بالأسود الفخم
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  // دالة ترجع اسم الصفحة اللي المستخدم فاتحها الحين
  String _getTitle() {
    switch (_currentIndex) {
      case 0: return 'الرئيسية';
      case 1: return 'الإدارة';
      case 2: return 'الشكاوى';
      case 3: return 'حسابي';
      default: return 'وجهة';
    }
  }

  // بناء شريط التنقل السفلي بشكل أنيق
  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.textDark,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // كل أيقونة تحت هي AppNavItem، ونمرر لها لو هي نشطة أو لا
              AppNavItem(icon: Icons.home_rounded, label: 'الرئيسية', isActive: _currentIndex == 0, onTap: () => setState(() => _currentIndex = 0)),
              AppNavItem(icon: Icons.grid_view_rounded, label: 'الإدارة', isActive: _currentIndex == 1, onTap: () => setState(() => _currentIndex = 1)),
              AppNavItem(icon: Icons.chat_bubble_outline_rounded, label: 'الشكاوى', isActive: _currentIndex == 2, onTap: () => setState(() => _currentIndex = 2)),
              AppNavItem(icon: Icons.person_outline_rounded, label: 'حسابي', isActive: _currentIndex == 3, onTap: () => setState(() => _currentIndex = 3)),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════
//  محتوى تبويب "الرئيسية" (Home Tab)
// ══════════════════════════════════════════════
class _HomeTab extends StatefulWidget {
  const _HomeTab({required this.controller});
  final CompanyHomeController controller;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  // متغيرات عشان نتحكم في فتح وقفل أقسام الطلبات والتقييمات
  bool _joinRequestsExpanded = false;
  bool _ratingsExpanded = false;

  CompanyHomeController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      // ميزة "اسحب لتحدث": لما المستخدم يسحب لتحت، نحدث البيانات
      onRefresh: () async => controller.fetchOverviewStats(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildQuickOverview(context), // قسم كروت الإحصائيات (السائقين، الرحلات، الخ)
            const SizedBox(height: 20),
            _buildQuickActions(context), // قسم الأزرار السريعة (إضافة رحلة، سائق..)
            const SizedBox(height: 20),
            _buildJoinRequests(context), // قسم طلبات الانضمام الجديدة
            const SizedBox(height: 20),
            _buildRatingsChart(), // قسم الرسم البياني للتقييمات
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // بناء الأزرار السريعة الملونة بتدرج ألوان جميل
  Widget _buildQuickActions(BuildContext context) {
    final actions = [
      (label: 'إضافة رحلة', icon: Icons.route_rounded, onTap: () => _showAddTripModal(context)),
      (label: 'إضافة سائق', icon: Icons.drive_eta_rounded, onTap: () => _showAddDriverModal(context)),
      (label: 'إضافة راكب', icon: Icons.person_add_alt_1_rounded, onTap: () => _showAddPassengerModal(context)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('إجراءات سريعة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark)),
        const SizedBox(height: 12),
        Row(
          children: actions.map((action) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: GestureDetector(
                  onTap: action.onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                    decoration: BoxDecoration(
                      gradient: AppGradients.primaryButton,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: AppColors.btnStart.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 6))],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(action.icon, color: Colors.white, size: 28),
                        const SizedBox(height: 8),
                        Text(action.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // بناء قسم الإحصائيات (الأرقام)
  Widget _buildQuickOverview(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: ListenableBuilder(
        listenable: controller, // نسمع للمتحكم، لو تغيرت الأرقام تتحدث الواجهة تلقائياً
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('نظرة سريعة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              const SizedBox(height: 8),
              const Text('توفر هذه النظرة السريعة ملخصاً لحالة النظام الحالية.', style: TextStyle(fontSize: 12, color: AppColors.textGrey, height: 1.5)),
              const SizedBox(height: 20),
              if (controller.isLoadingStats)
                const SizedBox(height: 150, child: Center(child: CircularProgressIndicator())) // دائرة تحميل لو لسه البيانات ما جات
              else
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildStatCard(title: 'إجمالي السائقين', value: controller.totalDrivers.toString(), icon: Icons.airport_shuttle_outlined)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildStatCard(title: 'الرحلات النشطة', value: controller.activeTrips.toString(), icon: Icons.directions_bus_filled_outlined)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildStatCard(title: 'الشكاوى', value: controller.totalComplaints.toString(), icon: Icons.chat_bubble_outline)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildStatCard(title: 'الاشتراكات', value: controller.totalSubscriptions.toString(), icon: Icons.person_outline)),
                      ],
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  // ودجت صغيرة تعرض "رقم + عنوان + أيقونة" (زي عدد السائقين)
  Widget _buildStatCard({required String title, required String value, required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider, width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text(title, textAlign: TextAlign.right, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textGrey), maxLines: 2))),
          Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: const Color(0xFFE8EEF4), borderRadius: BorderRadius.circular(8)), child: Icon(icon, size: 20, color: AppColors.textDark)),
        ],
      ),
    );
  }

  // دوال تفتح "نافذة من الأسفل" (BottomSheet) عشان نضيف رحلة أو سائق أو راكب
  void _showAddTripModal(BuildContext context) {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => Directionality(
              textDirection: TextDirection.rtl,
              child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  child: SizedBox(
                      height: MediaQuery.of(context).size.height * 0.9,
                      child: const AddTripPage())),
            ));
  }

  void _showAddDriverModal(BuildContext context) {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                child: Container(
                    height: MediaQuery.of(context).size.height * 0.85,
                    color: const Color(0xFFF8F9FB),
                    child: Column(children: [
                      _buildModalHeader(ctx, 'إضافة سائق جديد'),
                      Expanded(
                          child: AddDriverForm(
                              companyId: UserSession.instance.uid!,
                              onCancel: () => Navigator.pop(ctx),
                              onSuccess: () => Navigator.pop(ctx)))
                    ]))),
          );
        });
  }

  void _showAddPassengerModal(BuildContext context) {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                child: Container(
                    height: MediaQuery.of(context).size.height * 0.85,
                    color: const Color(0xFFF8F9FB),
                    child: Column(children: [
                      _buildModalHeader(ctx, 'إضافة راكب جديد'),
                      Expanded(
                          child: AddPassengerForm(
                              companyId: UserSession.instance.uid!,
                              onCancel: () => Navigator.pop(ctx),
                              onSuccess: () => Navigator.pop(ctx)))
                    ]))),
          );
        });
  }

  // رأس النافذة المنبثقة
  Widget _buildModalHeader(BuildContext ctx, String title) {
    return Container(color: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(title, style: const TextStyle(color: AppColors.textDark, fontSize: 18, fontWeight: FontWeight.bold)), IconButton(icon: const Icon(Icons.close_rounded, color: AppColors.textDark), onPressed: () => Navigator.pop(ctx))]));
  }

  // دالة تفتح صورة الإيصال اللي رفعه المستخدم عشان الشركة تتأكد منه
  void _viewReceipt(String userId, String requestId) async {
    showDialog(context: context, barrierDismissible: false, builder: (ctx) => const Center(child: CircularProgressIndicator(color: AppColors.btnStart)));
    try {
      final details = await CompanyService.instance.getJoinRequestDetails(userId, requestId);
      final imageUrl = details['imageUrl'];
      if (!mounted) return;
      Navigator.pop(context); // نشيل دائرة التحميل
      if (imageUrl == null || imageUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا توجد صورة إيصال مرفقة')));
        return;
      }
      // نعرض الصورة في ديالوج أنيق
      showDialog(context: context, builder: (ctx) => Dialog(insetPadding: const EdgeInsets.all(20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), child: Column(mainAxisSize: MainAxisSize.min, children: [AppBar(backgroundColor: Colors.transparent, elevation: 0, title: const Text('صورة الإيصال', style: TextStyle(color: AppColors.textDark, fontSize: 16, fontWeight: FontWeight.bold)), centerTitle: true, leading: IconButton(icon: const Icon(Icons.close_rounded, color: AppColors.textDark), onPressed: () => Navigator.pop(ctx))), Flexible(child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(imageUrl, fit: BoxFit.contain, loadingBuilder: (context, child, loadingProgress) { if (loadingProgress == null) return child; return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: AppColors.btnStart))); }, errorBuilder: (context, error, stackTrace) => const SizedBox(height: 200, child: Center(child: Text('تعذر تحميل الصورة')))))))])));
    } catch (e) {
      if (mounted) { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('حدث خطأ: $e'))); }
    }
  }

  // بناء قسم طلبات الانضمام اللي فيها أزرار "صح" و "خطأ"
  Widget _buildJoinRequests(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => setState(() => _joinRequestsExpanded = !_joinRequestsExpanded),
            behavior: HitTestBehavior.opaque,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('طلبات الإنضمام', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)), Icon(_joinRequestsExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up, color: AppColors.textDark)]),
          ),
          if (_joinRequestsExpanded) ...[
            const SizedBox(height: 16),
            StreamBuilder<QuerySnapshot>(
              stream: controller.joinRequestsStream, // بث مباشر للطلبات من فايربيز
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(16.0), child: Text('لا توجد طلبات انضمام حالياً', style: TextStyle(color: AppColors.textGrey, fontSize: 14))));
                final requests = snapshot.data!.docs;
                return Column(
                  children: requests.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final name = data['driverName'] ?? data['userName'] ?? 'مستخدم جديد';
                    final requestId = doc.id;
                    final userId = data['userId'] as String? ?? '';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: AppColors.divider), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFFDE68A), borderRadius: BorderRadius.circular(12)), child: const Text('بإنتظار الموافقة', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFB45309)))),
                          const SizedBox(width: 12),
                          InkWell(onTap: () => _viewReceipt(userId, requestId), borderRadius: BorderRadius.circular(8), child: const Padding(padding: EdgeInsets.all(4.0), child: Icon(Icons.remove_red_eye_outlined, size: 22, color: AppColors.btnStart))),
                          const Spacer(),
                          Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                          const SizedBox(width: 12),
                          Row(children: [
                            InkWell(onTap: () => controller.approveJoinRequest(requestId), child: const Icon(Icons.check_circle, color: AppColors.green, size: 28)),
                            const SizedBox(width: 8),
                            InkWell(onTap: () => controller.rejectJoinRequest(requestId), child: const Icon(Icons.cancel, color: Colors.red, size: 28)),
                          ]),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // بناء قسم التقييمات (الرسم البياني الدائري)
  Widget _buildRatingsChart() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => setState(() => _ratingsExpanded = !_ratingsExpanded),
            behavior: HitTestBehavior.opaque,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('التقييمات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)), Icon(_ratingsExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up, color: AppColors.textDark)]),
          ),
          if (_ratingsExpanded) ...[
            const SizedBox(height: 4),
            const Text('بيان مدى رضى الركاب عن السائقين', style: TextStyle(fontSize: 12, color: AppColors.textGrey)),
            const SizedBox(height: 24),
            StreamBuilder<QuerySnapshot>(
              stream: controller.ratingsStream, // بث مباشر للتقييمات
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
                final ratingDocs = snapshot.hasData ? snapshot.data!.docs.map((d) => d.data() as Map<String, dynamic>).toList() : <Map<String, dynamic>>[];
                final stats = controller.computeRatingStats(ratingDocs); // دالة تحسب النسبة المئوية لكل تقييم
                if (stats.total == 0) return const SizedBox(height: 200, child: Center(child: Text('لا توجد تقييمات حالياً', style: TextStyle(color: AppColors.textGrey, fontSize: 14))));
                final p5 = stats.p5; final p4 = stats.p4; final p3 = stats.p3; final p2 = stats.p2; final p1 = stats.p1;
                return Row(
                  children: [
                    Expanded(flex: 3, child: SizedBox(height: 180, child: PieChart(PieChartData(sectionsSpace: 0, centerSpaceRadius: 0, sections: [
                      if (p5 > 0) PieChartSectionData(color: const Color(0xFF6B9DF7), value: p5, radius: 90, title: ''),
                      if (p4 > 0) PieChartSectionData(color: const Color(0xFFA5E6C1), value: p4, radius: 90, title: ''),
                      if (p3 > 0) PieChartSectionData(color: const Color(0xFFF29C9F), value: p3, radius: 90, title: ''),
                      if (p2 > 0) PieChartSectionData(color: const Color(0xFFF8B554), value: p2, radius: 90, title: ''),
                      if (p1 > 0) PieChartSectionData(color: const Color(0xFFA794F5), value: p1, radius: 90, title: ''),
                    ])))),
                    Expanded(flex: 2, child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (p5 > 0) _buildLegendItem('ممتاز (${p5.toStringAsFixed(0)}%)', const Color(0xFF6B9DF7)),
                      if (p4 > 0) _buildLegendItem('راضي (${p4.toStringAsFixed(0)}%)', const Color(0xFFA5E6C1)),
                      if (p3 > 0) _buildLegendItem('مقبول (${p3.toStringAsFixed(0)}%)', const Color(0xFFF29C9F)),
                      if (p2 > 0) _buildLegendItem('ضعيف (${p2.toStringAsFixed(0)}%)', const Color(0xFFF8B554)),
                      if (p1 > 0) _buildLegendItem('غير راضي (${p1.toStringAsFixed(0)}%)', const Color(0xFFA794F5)),
                    ])),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ودجت صغيرة تورينا مفتاح الرسم البياني (كل لون وإيش معناه)
  Widget _buildLegendItem(String label, Color color) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 8), Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textGrey, fontWeight: FontWeight.w600))]));
  }
}
