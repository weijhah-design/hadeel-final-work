// ======================================================================
// اسم الملف: user_home_page.dart
// الطبقة: Presentation Layer / User / Pages
//
// الهدف من الصفحة:
// الصفحة الرئيسية للراكب وتحتوي على ثلاثة تبويبات:
//   0 = الرئيسية  → تعرض بطاقة الشركة + الحجوزات النشطة مباشرة من Firestore
//   1 = رحلاتي   → صفحة MyBookingsPage الكاملة
//   2 = حسابي    → صفحة UserProfilePage
//
// ملاحظات منطقية مهمة:
// 1) حالة العضوية تُقرأ عبر Stream من CompanyService لضمان التحديث الفوري.
// 2) الحجوزات النشطة في تبويب "الرئيسية" تُبنى عبر _ActiveBookingsSection
//    الذي يقرأ مباشرة من Firestore بدل الاعتماد على الكنترولر المحلي.
//    → هذا يضمن ظهور الحجز فور إتمامه دون الحاجة لأي setState يدوي.
// 3) بطاقة الحجز تُبنى عبر _BookingCardLoader التي تقرأ بيانات الرحلة
//    من collection trips باستخدام tripId الموجود في وثيقة الحجز.
// 4) التنقل بين الصفحات يُدار عبر PassengerNavigationController.
// 5) إلغاء الحجز من الصفحة الرئيسية يتم عبر BookingService.cancelBooking
//    الذي يحدّث وثيقة booking ويحذف tripstops ويُنقص عدادات الرحلة.
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/trip_card.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../../microservices/company_service/company_service.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import '../../../../microservices/booking_service/booking_service.dart';
import '../controllers/passenger_membership_controller.dart';
import '../controllers/passenger_navigation_controller.dart';
import '../models/user_navigation_event.dart';
import '../../../shared/pages/support_page.dart';
import 'join_company_page.dart';
import 'my_bookings_page.dart';
import 'user_profile_page.dart';
import 'company_details_page.dart';
import 'tracking_page.dart';

// ══════════════════════════════════════════════════════════════════════
// الصفحة الرئيسية للراكب
// ══════════════════════════════════════════════════════════════════════
class UserHomePage extends StatefulWidget {
  const UserHomePage({super.key});

  @override
  State<UserHomePage> createState() => _UserHomePageState();
}

class _UserHomePageState extends State<UserHomePage> {
  // رقم التبويب المفتوح حالياً في شريط التنقل السفلي
  int _currentIndex = 0;

  late PassengerNavigationController _navigationController;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // نبدأ Stream العضوية فور بناء الصفحة
      context.read<PassengerMembershipController>().initStream();

      // نربط listener التنقل التلقائي
      _navigationController = context.read<PassengerNavigationController>();
      _navigationController.addListener(_onNavigationUpdate);
    });
  }

  @override
  void dispose() {
    // نزيل listener لتجنب memory leak
    _navigationController.removeListener(_onNavigationUpdate);
    super.dispose();
  }

  // تعالج طلبات التنقل القادمة من PassengerNavigationController
  void _onNavigationUpdate() {
    if (!mounted) return;

    if (_navigationController.navigationEvent ==
        UserNavigationEvent.navigateToJoinCompany) {
      _navigationController.consumeNavigationEvent();
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const JoinCompanyPage()),
      );
    } else if (_navigationController.navigationEvent ==
        UserNavigationEvent.navigateToHome) {
      _navigationController.consumeNavigationEvent();
      // نرجع للتبويب الأول (الرئيسية)
      setState(() => _currentIndex = 0);
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // قائمة التبويبات المرتبطة بالشريط السفلي
    final List<Widget> pages = [
      const _HomeTab(),     // 0 - الرئيسية
      const _TripsTab(),    // 1 - رحلاتي
      const _ProfileTab(),  // 2 - حسابي
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,

        // يعرض التبويب المحدد حالياً
        body: pages[_currentIndex],

        // شريط التنقل السفلي
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: AppColors.textDark,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  AppNavItem(
                    icon: Icons.home_rounded,
                    label: 'الرئيسية',
                    isActive: _currentIndex == 0,
                    onTap: () => setState(() => _currentIndex = 0),
                  ),
                  AppNavItem(
                    icon: Icons.calendar_today_rounded,
                    label: 'رحلاتي',
                    isActive: _currentIndex == 1,
                    onTap: () => setState(() => _currentIndex = 1),
                  ),
                  AppNavItem(
                    icon: Icons.person_outline_rounded,
                    label: 'حسابي',
                    isActive: _currentIndex == 2,
                    onTap: () => setState(() => _currentIndex = 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// تبويب "الرئيسية"
// يعرض:
//   - بطاقة الشركة المتعاقد معها وحالة الاشتراك
//   - الحجوزات النشطة عبر _ActiveBookingsSection (Stream مباشر من Firestore)
//   - أو banner مناسب حسب حالة الطلب (pending / rejected / none)
// ══════════════════════════════════════════════════════════════════════
class _HomeTab extends StatelessWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context) {
    // نقرأ حالة طلب الانضمام مباشرة من السيرفر بشكل حي
    return StreamBuilder<Map<String, dynamic>?>(
      stream: CompanyService.instance.streamUserJoinRequest(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: AppColors.btnStart),
            ),
          );
        }

        final requestData = snapshot.data;
        final bool hasRequest = requestData != null;

        // نوحّد حالة الطلب لتجنب مشاكل الحروف الكبيرة/الصغيرة
        final String rawStatus =
            (requestData?['status'] as String? ?? '').toLowerCase().trim();

        final String companyName =
            requestData?['companyName'] as String? ?? 'شركة النقل';

        final String companyId =
            requestData?['companyId'] as String? ?? '';

        // userId مأخوذ من UserSession لاستخدامه في Stream الحجوزات
        final String userId = UserSession.instance.uid ?? '';

        return SafeArea(
          child: Column(
            children: [
              // ── الشريط العلوي ──
              AppTopBar(
                title: 'الرئيسية',
                showActions: true,
                onSupportTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SupportPage()),
                ),
                onNotificationsTap: () {},
              ),

              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.divider),

              // ── بطاقة الشركة: تظهر فقط إذا يوجد طلب وليس ملغياً ──
              if (hasRequest && rawStatus != 'cancelled')
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: _CompanyCard(
                    companyName: companyName,
                    rawStatus: rawStatus,
                  ),
                ),

              // ── المحتوى المتغير حسب حالة الاشتراك ──
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // لا يوجد طلب أو تم إلغاؤه → زر الانضمام
                      if (!hasRequest || rawStatus == 'cancelled')
                        AppStatusBanner(
                          status: 'none',
                          actionLabel: 'البحث عن شركة نقل والانضمام',
                          onAction: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const JoinCompanyPage(),
                            ),
                          ),
                        )

                      // الطلب قيد المراجعة
                      else if (rawStatus == 'pending')
                        const AppStatusBanner(status: 'pending')

                      // الشركة طلبت تجديد الاشتراك
                      else if (rawStatus == 'renew_pending')
                        _RenewalBanner(
                          companyId: companyId,
                          requestData: requestData,
                        )

                      // الطلب مرفوض
                      else if (rawStatus == 'rejected')
                        AppStatusBanner(
                          status: 'rejected',
                          actionLabel: 'البحث عن شركة أخرى',
                          onAction: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const JoinCompanyPage(),
                            ),
                          ),
                        )

                      // الطلب مقبول → نعرض الحجوزات النشطة من Firestore مباشرة
                      else if (rawStatus == 'approved')
                        _ActiveBookingsSection(userId: userId),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// بطاقة معلومات الشركة وحالة الاشتراك
// مستخلصة في widget مستقل للحفاظ على نظافة الكود
// ══════════════════════════════════════════════════════════════════════
class _CompanyCard extends StatelessWidget {
  final String companyName;
  final String rawStatus;

  const _CompanyCard({
    required this.companyName,
    required this.rawStatus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: AppColors.fieldBg),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // أيقونة الشركة
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.textDark,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.business,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      companyName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'شركة النقل المتعاقد معها',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // شارة حالة الاشتراك (مقبول / معلق / ...)
          Row(
            children: [
              const Text(
                'حالة الاشتراك:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(width: 8),
              AppMembershipBadge(status: rawStatus),
            ],
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// قسم الحجوزات النشطة في تبويب "الرئيسية"
//
// السبب في إنشاء هذا القسم بدلاً من الاعتماد على PassengerBookingController:
// - الكنترولر المحلي يحتاج setState يدوي لتحديث الواجهة بعد الحجز.
// - هنا نقرأ مباشرة من Firestore بـ Stream فتظهر البطاقة فور إتمام الحجز
//   في أي مكان داخل التطبيق دون أي تدخل.
//
// الفلترة:
// - نعرض فقط الحجوزات بحالة CONFIRMED
// - نستبعد الحجوزات التي rideStatus == COMPLETED (الرحلة انتهت)
// ══════════════════════════════════════════════════════════════════════
class _ActiveBookingsSection extends StatelessWidget {
  /// معرف المستخدم الحالي، مأخوذ من UserSession
  final String userId;

  const _ActiveBookingsSection({required this.userId});

  @override
  Widget build(BuildContext context) {
    // نتحقق من وجود userId قبل أي استعلام
    if (userId.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: 'CONFIRMED')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        // حالة التحميل الأولي
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.only(top: 40),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.btnStart),
            ),
          );
        }

        // نستبعد الحجوزات التي اكتملت رحلتها
        final activeDocs = (snapshot.data?.docs ?? []).where((doc) {
          final rideStatus =
              (doc.data()['rideStatus'] as String? ?? '').trim();
          return rideStatus != 'COMPLETED';
        }).toList();

        // لا توجد حجوزات نشطة
        if (activeDocs.isEmpty) {
          return _buildEmptyState();
        }

        // عرض الحجوزات
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: Text(
                'حجوزاتي القادمة',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // كل حجز يُبنى عبر _BookingCardLoader الذي يجلب بيانات الرحلة
            // ويبني البطاقة الكاملة بما فيها زر تتبع الرحلة
            ...activeDocs.map(
              (doc) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _BookingCardLoader(
                  // نمرر بيانات الحجز + معرف وثيقة Firestore الحقيقي.
                  // مهم: bookingId داخل الداتا قد يكون مجرد field، لذلك نستخدم doc.id
                  // عند الإلغاء لضمان تحديث الوثيقة الصحيحة في collection bookings.
                  bookingData: {
                    ...doc.data(),
                    '_bookingDocId': doc.id,
                  },
                  // selectedTab = -1 يعني "اعرض الكل" بدون فلتر تبويب ذهاب/عودة
                  selectedTab: -1,
                  userId: userId,
                  onTrackTap: (booking) => _openTracking(context, booking),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // فتح صفحة التتبع الحي إذا كان الحجز يدعم ذلك
  Future<void> _openTracking(
    BuildContext context,
    BookingTripCardData booking,
  ) async {
    if (!booking.canOpenTracking) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TrackingPage(
          tripId: booking.tripId,
          bookingId: booking.bookingId,
          userId: booking.userId,
        ),
      ),
    );
  }

  // حالة فارغة: لا توجد حجوزات نشطة
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Column(
          children: [
            Icon(
              Icons.calendar_month_outlined,
              size: 48,
              color: AppColors.textGrey.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            const Text(
              'لا توجد حجوزات نشطة حالياً',
              style: TextStyle(
                fontSize: 15,
                color: AppColors.textGrey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// _BookingCardLoader
//
// يقرأ بيانات الرحلة المرتبطة بالحجز من collection trips باستخدام tripId،
// ثم يبني BookingTripCardData ويمرره لـ TripCard.booking().
//
// الـ selectedTab هنا يُستخدم لتحديد هل نعرض الحجز في تبويب ذهاب أو عودة.
// قيمة -1 تعني "اعرض دائماً" (مستخدمة في تبويب الرئيسية).
// ══════════════════════════════════════════════════════════════════════
class _BookingCardLoader extends StatelessWidget {
  final Map<String, dynamic> bookingData;

  /// -1 = اعرض الكل (الرئيسية)، 0 = ذهاب، 1 = عودة (رحلاتي)
  final int selectedTab;

  final String userId;
  final void Function(BookingTripCardData) onTrackTap;

  const _BookingCardLoader({
    required this.bookingData,
    required this.selectedTab,
    required this.userId,
    required this.onTrackTap,
  });

  @override
  Widget build(BuildContext context) {
    final String tripId = bookingData['tripId'] as String? ?? '';
    final String bookingDocId = bookingData['_bookingDocId'] as String? ?? '';

    // لا يمكن بناء البطاقة بدون tripId
    if (tripId.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('trips')
          .doc(tripId)
          .snapshots(),
      builder: (context, tripSnap) {
        // نعرض skeleton أثناء التحميل
        if (!tripSnap.hasData) return const BookingTripCardSkeleton();

        final tripData = tripSnap.data?.data() ?? {};
        final String tripStatus =
            (tripData['status'] as String? ?? '').trim();

        // إذا اكتملت الرحلة لا نعرض البطاقة
        if (tripStatus == 'COMPLETED') return const SizedBox.shrink();

        // ── تنسيق وقت البداية ──
        final startAt = tripData['startAt'];
        DateTime? startTime;
        if (startAt != null) {
          try {
            startTime = (startAt as dynamic).toDate();
          } catch (_) {}
        }

        String formattedTime = '--:--';
        if (startTime != null) {
          final hour = startTime.hour;
          final minute = startTime.minute.toString().padLeft(2, '0');
          final isAm = hour < 12;
          final displayHour = hour % 12 == 0 ? 12 : hour % 12;
          formattedTime = '$displayHour:$minute ${isAm ? 'ص' : 'م'}';
        }

        // ── بناء موديل البطاقة ──
       final item = BookingTripCardData(
  // مهم جدًا:
  // نعتمد doc.id الحقيقي حتى الإلغاء والتتبع يستخدمون نفس وثيقة الحجز
  bookingId: bookingDocId.isNotEmpty
      ? bookingDocId
      : (bookingData['bookingId'] as String? ?? ''),

  tripId: tripId,
  userId: bookingData['userId'] as String? ?? userId,

  tripName: tripData['tripName'] as String? ?? 'رحلة',
  startTimeLabel: formattedTime,

  // يدعم go / return بعد تعديل TripCard
  tripType: tripData['trip_type'] as String? ??
      tripData['tripType'] as String? ??
      'go',

  status: bookingData['status'] as String? ?? 'CONFIRMED',
  rideStatus: bookingData['rideStatus'] as String? ?? 'WAITING',
  canTrackLive: bookingData['canTrackLive'] as bool? ?? false,

  tripStatus: tripData['status'] as String? ?? '',
  routePhase: tripData['routePhase'] as String? ?? '',
  currentTargetPassengerId:
      tripData['currentTargetPassengerId'] as String? ?? '',

  createdAt: (bookingData['createdAt'] as Timestamp?)?.toDate(),

  // الحقول الجديدة الاختيارية
  companyId: bookingData['companyId'] as String? ??
      tripData['companyId'] as String?,
 // companyName: bookingData['companyName'] as String?,
  routeName: tripData['routeName'] as String?,
  departureAddress: bookingData['departureAddress'] as String?,
  arrivalAddress: bookingData['arrivalAddress'] as String?,
);

        // ── فلترة التبويب ──
        // إذا selectedTab == -1 نعرض الكل (الرئيسية)
        // وإلا نعرض فقط في التبويب الصحيح (ذهاب/عودة)
        if (selectedTab != -1) {
          final bool showInTab = (selectedTab == 0 && !item.isReturn) ||
              (selectedTab == 1 && item.isReturn);
          if (!showInTab) return const SizedBox.shrink();
        }

        return _HomeBookingCard(
          bookingData: item,
          bookingDocId: bookingDocId,
          userId: userId,
          onTrackTap: onTrackTap,
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// كرت الحجز في الصفحة الرئيسية
//
// الهدف:
// - نستخدم نفس TripCard.booking لعرض بيانات الحجز بدون تغيير شكل الكرت الأصلي.
// - نضيف زر إلغاء مستقل وآمن أسفل الكرت.
// - الإلغاء هنا لا يعتمد على TrackingPage ولا UserLiveTripController،
//   بل يحدّث وثيقة الحجز مباشرة في Firestore.
//
// لماذا هذا آمن؟
// لأن _ActiveBookingsSection يعرض فقط الحجوزات التي status == CONFIRMED.
// بمجرد تحويل status إلى CANCELLED، سيختفي الحجز من الرئيسية تلقائياً عبر Stream،
// وستعود الرحلة للظهور في صفحة رحلاتي إذا كانت صفحة رحلاتي تستبعد فقط الحجوزات المؤكدة.
// ══════════════════════════════════════════════════════════════════════
class _HomeBookingCard extends StatefulWidget {
  final BookingTripCardData bookingData;
  final String bookingDocId;
  final String userId;
  final void Function(BookingTripCardData) onTrackTap;

  const _HomeBookingCard({
    required this.bookingData,
    required this.bookingDocId,
    required this.userId,
    required this.onTrackTap,
  });

  @override
  State<_HomeBookingCard> createState() => _HomeBookingCardState();
}

class _HomeBookingCardState extends State<_HomeBookingCard> {
  bool _isCancelling = false;

  Future<void> _onCancelPressed() async {
    if (_isCancelling) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _CancelBookingConfirmDialog(),
    );

    if (!mounted || confirmed != true) return;

    setState(() => _isCancelling = true);

    final success = await _cancelBookingFromHome();

    if (!mounted) return;
    setState(() => _isCancelling = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'تم إلغاء الحجز بنجاح'
              : 'تعذر إلغاء الحجز، حاول مرة أخرى.',
        ),
        backgroundColor: success ? null : const Color(0xFFDC2626),
      ),
    );
  }

  Future<bool> _cancelBookingFromHome() async {
    try {
      if (widget.bookingDocId.isEmpty) return false;

      // نستخدم BookingService لضمان حذف tripstops وتنقيص عدادات الرحلة
      final result = await BookingService.instance.cancelBooking(widget.bookingDocId);
      return result.$1;
    } catch (e) {
      debugPrint('Cancel booking from home failed: $e');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TripCard.booking(
  bookingData: widget.bookingData,
  onBookingTrackTap: () => widget.onTrackTap(widget.bookingData),
  onCancel: _onCancelPressed,
),
       
      ],
    );
  }
}

class _CancelBookingConfirmDialog extends StatelessWidget {
  const _CancelBookingConfirmDialog();

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'إلغاء الحجز',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        content: const Text(
          'هل أنت متأكد من رغبتك في إلغاء هذا الحجز؟',
          style: TextStyle(
            color: AppColors.textGrey,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('نعم، إلغاء'),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// banner تجديد الاشتراك
// يظهر عند حالة renew_pending ويوجّه المستخدم لصفحة تفاصيل الشركة
// مستخلص كـ StatelessWidget للحفاظ على نظافة _HomeTab
// ══════════════════════════════════════════════════════════════════════
class _RenewalBanner extends StatelessWidget {
  final String companyId;
  final Map<String, dynamic>? requestData;

  const _RenewalBanner({
    required this.companyId,
    required this.requestData,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFEDD5)),
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: Color(0xFFC2410C),
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'انتهى اشتراكك الحالي، يرجى تجديد الاشتراك لمتابعة الخدمة.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF9A3412),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppPrimaryButton(
            text: 'جدد اشتراكك',
            onPressed: () async {
              if (companyId.isEmpty) return;

              // نعرض مؤشر تحميل أثناء جلب بيانات الشركة
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (ctx) => const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.btnStart,
                  ),
                ),
              );

              try {
                final company = await CompanyService.instance
                    .fetchCompanyById(companyId);

                if (context.mounted) Navigator.pop(context); // نغلق التحميل

                if (company != null && context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CompanyDetailsPage(
                        company: company,
                        isRenewal: true,
                      ),
                    ),
                  );
                } else if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'تعذر جلب بيانات الشركة، يرجى المحاولة لاحقاً',
                      ),
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('حدث خطأ أثناء تحميل البيانات'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// تبويب "رحلاتي" — يعرض MyBookingsPage كاملة
// ══════════════════════════════════════════════════════════════════════
class _TripsTab extends StatelessWidget {
  const _TripsTab();

  @override
  Widget build(BuildContext context) {
    return const MyBookingsPage();
  }
}

// ══════════════════════════════════════════════════════════════════════
// تبويب "حسابي" — يعرض UserProfilePage
// ══════════════════════════════════════════════════════════════════════
class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) {
    return const UserProfilePage();
  }
}