// ======================================================================
// اسم الملف: my_bookings_page.dart
// الطبقة: Presentation Layer / User / Pages
//
// الهدف من الصفحة:
// عرض الرحلات المجدولة المتاحة للراكب حسب الشركة المقبول فيها.
//
// ملاحظات منطقية مهمة:
// 1) تتحقق الصفحة أولاً من حالة طلب الانضمام للشركة:
//    pending / approved / rejected / none
// 2) إذا كان الطلب approved:
//    تعرض الصفحة فقط الرحلات المجدولة من collection trips للشركة الحالية.
// 3) يتم تقسيم الرحلات المجدولة حسب النوع:
//    go     → تظهر في تبويب رحلات الذهاب
//    return → تظهر في تبويب رحلات العودة
// 4) تم حذف منطق عرض كروت الحجوزات الحالية بعد الحجز.
//    لذلك لم تعد الصفحة تعرض TripCard.booking أو كرت التتبع الخاص بالحجز.
// 5) بقي منطق حجز الرحلة من الكرت المجدول كما هو، لأنه جزء من كرت الرحلة المتاحة.
// 6) إذا حجز المستخدم رحلة مجدولة، تُستبعد من هذه الصفحة تلقائياً
//    اعتماداً على وثائق bookings المؤكدة الخاصة بالمستخدم الحالي.
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../shared/pages/location_picker_page.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../../microservices/booking_service/booking_service.dart';
import '../../../../microservices/company_service/company_service.dart';
import '../controllers/passenger_booking_controller.dart';
import '../controllers/passenger_membership_controller.dart';
import 'join_company_page.dart';
import '../../../../microservices/auth_service/data/user_session.dart';

class MyBookingsPage extends StatefulWidget {
  const MyBookingsPage({super.key});

  @override
  State<MyBookingsPage> createState() => _MyBookingsPageState();
}

class _MyBookingsPageState extends State<MyBookingsPage> {
  // يتحكم في التبويب الحالي داخل الصفحة:
  // 0 = رحلات الذهاب
  // 1 = رحلات العودة
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();

    // بعد بناء الصفحة لأول مرة نبدأ Stream العضوية.
    // السبب: لا نستخدم Provider قبل اكتمال build context.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PassengerMembershipController>().initStream();
    });
  }

  @override
  Widget build(BuildContext context) {
    // يتم جلب userId من UserSession لأن التطبيق يعتمد على session بعد تسجيل الدخول.
    // وجوده هنا فقط لحماية الصفحة والتأكد أن المستخدم مسجل دخول.
    final userId = UserSession.instance.uid;

    // حماية الصفحة:
    // إذا لم يوجد userId فهذا يعني أن المستخدم غير مسجل دخول أو أن الجلسة غير مهيأة.
    if (userId == null || userId.isEmpty) {
      return _buildScaffold(
        const Center(
          child: Text('يجب تسجيل الدخول أولاً'),
        ),
      );
    }

    // Stream لمتابعة طلب الانضمام الخاص بالمستخدم الحالي.
    // بناءً على حالة الطلب نحدد هل نعرض زر الانضمام أو حالة الانتظار أو الرحلات المجدولة.
    return StreamBuilder<Map<String, dynamic>?>(
      stream: CompanyService.instance.streamUserJoinRequest(),
      builder: (context, snapshot) {
        final bool loading =
            snapshot.connectionState == ConnectionState.waiting;
        final requestData = snapshot.data;
        final bool hasRequest = requestData != null;

        // توحيد حالة الطلب إلى lower-case حتى لا تتأثر المقارنة باختلاف الكتابة.
        final String rawStatus =
            (requestData?['status'] as String? ?? '').toLowerCase().trim();

        Widget body;

        // أثناء تحميل حالة الاشتراك/العضوية.
        if (loading) {
          body = const Center(
            child: CircularProgressIndicator(color: AppColors.btnStart),
          );
        }

        // لا يوجد طلب انضمام، أو الحالة فارغة:
        // هنا يظهر زر الانضمام لشركة نقل.
        else if (!hasRequest || rawStatus.isEmpty) {
          body = AppStatusBanner(
            status: 'none',
            actionLabel: 'الانضمام لشركة نقل',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const JoinCompanyPage()),
            ),
          );
        }

        // الطلب ما زال قيد المراجعة.
        else if (rawStatus == 'pending') {
          body = const AppStatusBanner(status: 'pending');
        }

        // الطلب مرفوض، لذلك نسمح للمستخدم بالبحث عن شركة أخرى.
        else if (rawStatus == 'rejected') {
          body = AppStatusBanner(
            status: 'rejected',
            actionLabel: 'البحث عن شركة أخرى',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const JoinCompanyPage()),
            ),
          );
        }

        // الطلب مقبول:
        // هنا لا يظهر زر الانضمام، ويتم عرض الرحلات المجدولة الخاصة بالشركة فقط.
        else if (rawStatus == 'approved') {
          final String companyId =
              (requestData?['companyId'] as String? ?? '').trim();

          body = _buildBody(userId, companyId);
        }

        // fallback لأي حالة غير متوقعة.
        else {
          body = AppStatusBanner(
            status: 'none',
            actionLabel: 'الانضمام لشركة نقل',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const JoinCompanyPage()),
            ),
          );
        }

        return _buildScaffold(body);
      },
    );
  }

  // يبني الشكل العام للصفحة مع AppBar واتجاه RTL.
  Widget _buildScaffold(Widget body) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          leading: const SizedBox(),
          actions: const [SizedBox(width: 48)],
          title: const Text(
            'حجوزاتي',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
        ),
        body: body,
      ),
    );
  }

  // جسم الصفحة بعد قبول المستخدم في شركة نقل.
  // لا نعرض كروت الحجوزات هنا، لكن نقرأ حجوزات المستخدم فقط لاستخدامها كفلتر إخفاء.
  Widget _buildBody(String userId, String companyId) {
    if (companyId.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لا توجد شركة نقل مرتبطة بحسابك حالياً',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textGrey),
          ),
        ),
      );
    }

    return _buildScheduledTripsList(userId, companyId);
  }

  // يبني قائمة الرحلات المجدولة فقط، مع التبويبات الخاصة بالذهاب والعودة.
  Widget _buildScheduledTripsList(String userId, String companyId) {
    return Column(
      children: [
        const SizedBox(height: 10),

        // التبويبات الخاصة برحلات الذهاب والعودة.
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.fieldBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: _TabButton(
                  text: 'رحلات الذهاب',
                  isActive: _selectedTab == 0,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
              ),
              Expanded(
                child: _TabButton(
                  text: 'رحلات العودة',
                  isActive: _selectedTab == 1,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            // Stream للحجوزات المؤكدة الخاصة بالمستخدم الحالي.
            // الهدف منه هنا ليس عرض كروت الحجز، بل معرفة الرحلات التي حجزها المستخدم
            // حتى لا تبقى ظاهرة ضمن الرحلات المجدولة القابلة للحجز.
            stream: FirebaseFirestore.instance
                .collection('bookings')
                .where('userId', isEqualTo: userId)
                .where('status', isEqualTo: 'CONFIRMED')
                .snapshots(),
            builder: (context, bookingSnapshot) {
              if (bookingSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.btnStart),
                );
              }

              if (bookingSnapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'حدث خطأ أثناء التحقق من الحجوزات\n${bookingSnapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                );
              }

              // نجمع معرفات الرحلات التي حجزها المستخدم وما زالت نشطة.
              // أي رحلة موجودة هنا يتم إخفاؤها من صفحة رحلاتي،
              // وستظهر بدلاً من ذلك في قسم الحجوزات القادمة في الصفحة الرئيسية.
              final Set<String> bookedTripIds = (bookingSnapshot.data?.docs ?? [])
    .where((doc) {
      final data = doc.data();

      final status =
          (data['status'] as String? ?? '').toUpperCase().trim();

      final rideStatus =
          (data['rideStatus'] as String? ?? '').toUpperCase().trim();

      // نخفي الرحلة فقط إذا الحجز مؤكد وليس مكتمل/ملغي
      return status == 'CONFIRMED' &&
          rideStatus != 'COMPLETED' &&
          rideStatus != 'CANCELLED';
    })
    .map((doc) => (doc.data()['tripId'] as String? ?? '').trim())
    .where((tripId) => tripId.isNotEmpty)
    .toSet();

              return StreamBuilder<List<Map<String, dynamic>>>(
                // Stream للرحلات المجدولة الخاصة بالشركة التي تم قبول المستخدم فيها.
                // هذا يمنع عرض رحلات شركات أخرى.
                stream: FirebaseFirestore.instance
                    .collection('trips')
                    .where('companyId', isEqualTo: companyId)
                    .where('status', isEqualTo: 'SCHEDULED')
                    .snapshots()
                    .map((snapshot) {
                  return snapshot.docs.map((doc) {
                    final data = doc.data();

                    return {
                      ...data,

                      // إضافة id لأن Firestore doc.id لا يكون داخل data بشكل تلقائي.
                      'id': doc.id,
                    };
                  }).toList();
                }),
                builder: (context, tripSnapshot) {
                  if (tripSnapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.btnStart),
                    );
                  }

                  if (tripSnapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: Color(0xFFC62828),
                              size: 48,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'حدث خطأ أثناء تحميل الرحلات\n${tripSnapshot.error}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final allTrips = tripSnapshot.data ?? [];

                  // تصفية الرحلات حسب التبويب، مع استبعاد أي رحلة سبق للمستخدم حجزها.
                  // عند إلغاء الحجز تتغير وثيقة booking من CONFIRMED إلى CANCELLED،
                  // فيُزال tripId من bookedTripIds تلقائياً وتعود الرحلة للظهور هنا.
                  final filteredTrips = allTrips.where((trip) {
                    final String tripId = (trip['id'] as String? ?? '').trim();
                    if (bookedTripIds.contains(tripId)) return false;

                    final String type =
                        (trip['trip_type'] ?? trip['tripType'] ?? 'go')
                            .toString()
                            .toLowerCase()
                            .trim();

                    return _selectedTab == 0 ? type == 'go' : type == 'return';
                  }).toList();

                  if (filteredTrips.isEmpty) return _buildEmptyState();

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    children: [
                      // عرض الرحلات المجدولة المتاحة للحجز فقط.
                      // الرحلات المحجوزة للمستخدم الحالي لا تظهر هنا حتى لا تتكرر.
                      ...filteredTrips.map((trip) {
                        final int? totalSeats = (trip['seats'] as num?)?.toInt();

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _TripCard(
                            tripId: trip['id'] ?? '',
                            companyId: trip['companyId'] ?? '',
                            title: trip['tripName'] ?? 'رحلة بدون اسم',
                            university:
                                trip['routeName'] ?? 'إلى الوجهة المحددة',
                            time: trip['startTimeLabel'] ?? '--:-- --',
                            totalSeats: totalSeats,
                            isReturn: _selectedTab == 1,
                          ),
                        );
                      }),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // تظهر عندما لا توجد رحلات مجدولة في التبويب الحالي.
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: AppColors.fieldBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.event_available_rounded,
                size: 40,
                color: AppColors.textGrey,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'لا توجد رحلات مجدولة حالياً',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'عند إضافة الشركة لرحلات مجدولة جديدة ستظهر هنا حسب نوعها في تبويب الذهاب أو العودة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                height: 1.6,
                color: AppColors.textGrey,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// كرت الرحلة المجدولة المتاحة للحجز.
// هذا الكرت يعرض تفاصيل الرحلة، المقاعد، نقاط الانطلاق والوصول، وزر الحجز أو طلب رحلة.
class _TripCard extends StatefulWidget {
  const _TripCard({
    required this.tripId,
    required this.companyId,
    required this.title,
    required this.university,
    required this.time,
    required this.totalSeats,
    required this.isReturn,
  });

  final String tripId;
  final String companyId;
  final String title;
  final String university;
  final String time;
  final int? totalSeats;
  final bool isReturn;

  @override
  State<_TripCard> createState() => _TripCardState();
}

class _TripCardState extends State<_TripCard> {
  // نقطة الانطلاق التي يحددها الراكب قبل الحجز.
  String? _selectedDeparture;
  LatLng? _departureLatLng;

  // نقطة الوصول التي يحددها الراكب قبل الحجز.
  String? _selectedArrival;
  LatLng? _arrivalLatLng;

  // حالة تحميل زر الحجز أو طلب الرحلة.
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      // عدد الحجوزات النشطة للرحلة لحساب المقاعد المتاحة.
      stream: BookingService.instance.streamActiveBookingsCount(widget.tripId),
      builder: (context, countSnapshot) {
        final activeBookingCount = countSnapshot.data ?? 0;

        final int? availableSeats = widget.totalSeats != null
            ? (widget.totalSeats! - activeBookingCount)
                .clamp(0, widget.totalSeats!)
            : null;

        final bool isFull = availableSeats == 0;

        final String formattedSeatsText =
            availableSeats != null ? '$availableSeats مقعد متاح' : 'غير محدد';

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.divider.withValues(alpha: 0.6),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: widget.isReturn
                          ? const Color(0xFFE3F2FD)
                          : const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      widget.isReturn
                          ? Icons.keyboard_return_rounded
                          : Icons.directions_bus_rounded,
                      color: widget.isReturn
                          ? const Color(0xFF1E88E5)
                          : const Color(0xFF43A047),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.university,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textGrey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.fieldBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          size: 14,
                          color: AppColors.textDark,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.time,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // عرض المقاعد المتاحة بناءً على العدد الكلي وعدد الحجوزات النشطة.
              Row(
                children: [
                  const Icon(
                    Icons.airline_seat_recline_normal,
                    size: 16,
                    color: AppColors.textGrey,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'المقاعد: $formattedSeatsText',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),

              const Divider(height: 32),

              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'نقاط الرحلة:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // اختيار نقطة الانطلاق من صفحة LocationPickerPage.
              _PointSelector(
                icon: Icons.circle_outlined,
                iconColor: AppColors.btnStart,
                text: _selectedDeparture ?? 'نقطة الانطلاق',
                isSelected: _selectedDeparture != null,
                onTap: isFull
                    ? () {}
                    : () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LocationPickerPage(
                              title: 'تحديد نقطة الانطلاق',
                            ),
                          ),
                        );

                        if (result != null && result is Map) {
                          setState(() {
                            _selectedDeparture = result['address'];
                            _departureLatLng = result['latLng'];
                          });
                        }
                      },
              ),

              const SizedBox(height: 8),

              // اختيار نقطة الوصول من صفحة LocationPickerPage.
              _PointSelector(
                icon: Icons.location_on,
                iconColor: AppColors.btnStart,
                text: _selectedArrival ?? 'نقطة الوصول',
                isSelected: _selectedArrival != null,
                onTap: isFull
                    ? () {}
                    : () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LocationPickerPage(
                              title: 'تحديد نقطة الوصول',
                            ),
                          ),
                        );

                        if (result != null && result is Map) {
                          setState(() {
                            _selectedArrival = result['address'];
                            _arrivalLatLng = result['latLng'];
                          });
                        }
                      },
              ),

              const SizedBox(height: 24),

              // إذا المقاعد ممتلئة، يتحول الزر إلى طلب رحلة بدلاً من الحجز المباشر.
              if (isFull)
                AppPrimaryButton(
                  text: 'طلب رحلة',
                  isLoading: _isLoading,
                  onPressed: () async {
                    setState(() => _isLoading = true);

                    final result = await context
                        .read<PassengerBookingController>()
                        .requestFullTrip(
                          companyId: widget.companyId,
                          tripName: widget.title,
                        );

                    if (!mounted) return;
                    setState(() => _isLoading = false);

                    if (context.mounted && result.$1) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم إرسال الطلب للشركة بنجاح'),
                        ),
                      );
                    }
                  },
                )

              // إذا المقاعد متاحة، يظهر زر الحجز.
              // لا يتفعل إلا بعد اختيار نقطة الانطلاق ونقطة الوصول.
              else
                AppPrimaryButton(
                  text: 'حجز الرحلة',
                  isLoading: _isLoading,
                  onPressed:
                      (_selectedDeparture != null &&
                              _selectedArrival != null &&
                              _departureLatLng != null &&
                              _arrivalLatLng != null)
                          ? () async {
                              setState(() => _isLoading = true);

                              final result = await context
                                  .read<PassengerBookingController>()
                                  .bookTrip(
                                    tripId: widget.tripId,
                                    companyId: widget.companyId,
                                    title: widget.title,
                                    university: widget.university,
                                    time: widget.time,
                                    departureAddress: _selectedDeparture!,
                                    departureLatLng: _departureLatLng!,
                                    arrivalAddress: _selectedArrival!,
                                    arrivalLatLng: _arrivalLatLng!,
                                  );

                              if (!mounted) return;
                              setState(() => _isLoading = false);

                              if (context.mounted && result.$1) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم حجز الرحلة بنجاح!'),
                                  ),
                                );

                                Navigator.popUntil(
                                  context,
                                  (route) => route.isFirst,
                                );
                              }
                            }
                          : null,
                ),
            ],
          ),
        );
      },
    );
  }
}

// زر التبويب المستخدم بين الذهاب والعودة.
class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.text,
    required this.isActive,
    required this.onTap,
  });

  final String text;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isActive ? AppColors.textDark : AppColors.textGrey,
            ),
          ),
        ),
      ),
    );
  }
}

// عنصر اختيار نقطة الانطلاق أو الوصول داخل كرت الرحلة.
// يستخدم نفس الشكل للنقطتين مع اختلاف الأيقونة والنص فقط.
class _PointSelector extends StatelessWidget {
  const _PointSelector({
    required this.icon,
    required this.iconColor,
    required this.text,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String text;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF9F9F9) : Colors.white,
          border: Border.all(
            color: isSelected ? AppColors.textDark : AppColors.divider,
            width: isSelected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? AppColors.textDark : iconColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.textDark
                      : AppColors.textHint,
                ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                size: 18,
                color: AppColors.textDark,
              ),
          ],
        ),
      ),
    );
  }
}
