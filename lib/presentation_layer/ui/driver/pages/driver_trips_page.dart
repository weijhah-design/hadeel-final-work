

import 'dart:async';
import 'package:flutter/material.dart';

import '../../../../data/models/trip_item.dart';
import '../../../shared/widgets/trip_card.dart';
import '../../../shared/widgets/notifications_bell_button.dart';
import '../controllers/driver_trips_list_controller.dart';
import '../trip_live/repositories/trip_firestore_repository.dart';
import '../widgets/driver_support_dialog.dart';
import 'driver_trip_live_page.dart';

import 'package:firebase_auth/firebase_auth.dart';
import '../../../shared/theme/app_theme.dart';

class DriverTripsPage extends StatefulWidget {
  /// UID السائق — يأتي من RoleRouterPage بعد تسجيل الدخول
  final String driverId;

  const DriverTripsPage({
    super.key,
    this.driverId = 'driver_demo_1',
    // required this.driverId,
  });

  @override
  State<DriverTripsPage> createState() => _DriverTripsPageState();
}

class _DriverTripsPageState extends State<DriverTripsPage> {
  // ── الكنترولر الرئيسي للقائمة ────────────────────────────
  late final DriverTripsListController _ctrl;

  // ── Repository صغير فقط لتحديث حالة الرحلة عند البدء ─────
  late final TripFirestoreRepository _tripRepository;

  // ── فلتر التصميم الأصلي ───────────────────────────────
  String selectedFilter = "الكل";

  // =======================================================
  // حماية من الفتح المكرر لصفحة الرحلة الحية
  // =======================================================
  bool _isOpeningLivePage = false;

  // =======================================================
  // مؤقت خفيف لإعادة بناء الصفحة دوريًا
  //
  // السبب:
  // زر البدء يعتمد على DateTime.now()
  // وبالتالي لو لم يحصل rebuild فلن يتحدث الزر عند دخول نافذة الـ 15 دقيقة
  // =======================================================
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    _ctrl = DriverTripsListController(driverId: widget.driverId);
    _tripRepository = TripFirestoreRepository();

    _ctrl.addListener(_onControllerChanged);

    _ctrl.loadDriverTrips();

    // تحديث خفيف للواجهة حتى يتفعّل الزر تلقائيًا مع مرور الوقت
    // بدون المساس ببقية منطق الصفحة
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() {});
    });
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.removeListener(_onControllerChanged);
    _ctrl.dispose();
    super.dispose();
  }

  void _showSupportDialog() {
    showDriverSupportDialog(
      context,
      driverId: FirebaseAuth.instance.currentUser?.uid ?? '',
    );
  }

  // ───────────────────────────────────────────────────────
  // Helper صغير:
  // توحيد قراءة حالة الرحلة لأن بعض البيانات قد تأتي بحروف مختلفة
  // أو بقيم فارغة، فنرجع دائمًا قيمة موحدة يمكن الاعتماد عليها.
  // ───────────────────────────────────────────────────────
  String _normalizedTripStatus(String? rawStatus) {
    final value = (rawStatus ?? '').trim().toUpperCase();

    if (value == 'ACTIVE') return 'ACTIVE';
    if (value == 'COMPLETED') return 'COMPLETED';

    return 'SCHEDULED';
  }

  // ───────────────────────────────────────────────────────
  // هل تحتاج الرحلة إلى startTrip فعلي؟
  // فقط إذا كانت ما زالت مجدولة.
  // ───────────────────────────────────────────────────────
  bool _shouldStartTrip(TripItem trip) {
    return _normalizedTripStatus(trip.tripStatus) == 'SCHEDULED';
  }

  // ───────────────────────────────────────────────────────
  // هل مسموح أصلًا بفتح الرحلة الحية؟
  // هنا ما زلنا نمنع فقط المكتملة.
  // ───────────────────────────────────────────────────────
  bool _canOpenLiveTrip(TripItem trip) {
    return _normalizedTripStatus(trip.tripStatus) != 'COMPLETED';
  }

  // ───────────────────────────────────────────────────────
  // هذه الدالة تحدد هل زر الرحلة يجب أن يكون مفعّلًا أم لا.
  //
  // المنطق:
  // - ACTIVE     → الزر مفعّل دائمًا
  // - COMPLETED  → الزر معطّل
  // - SCHEDULED  → الزر يتفعّل من لحظة الوصول إلى 15 دقيقة قبل startAt
  //
  // ملاحظة:
  // نحن هنا لا نغيّر حالة الرحلة في Firestore
  // فقط نحدد صلاحية الضغط على الزر من الواجهة
  // ───────────────────────────────────────────────────────
  bool _isTripButtonEnabled(Map<String, dynamic> rawTrip) {
    final status = _normalizedTripStatus(rawTrip['status'] as String?);

    if (status == 'ACTIVE') return true;
    if (status == 'COMPLETED') return false;

    final startAt = rawTrip['startAt'];
    if (startAt == null) return false;

    try {
      final rawStartTime = (startAt as dynamic).toDate() as DateTime;
      final rawNow = DateTime.now();

      // نوحّد الدقة إلى مستوى الدقيقة فقط
      // حتى يصبح المنطق مطابقًا لما يراه المستخدم في الواجهة
      final startTime = DateTime(
        rawStartTime.year,
        rawStartTime.month,
        rawStartTime.day,
        rawStartTime.hour,
        rawStartTime.minute,
      );

      final now = DateTime(
        rawNow.year,
        rawNow.month,
        rawNow.day,
        rawNow.hour,
        rawNow.minute,
      );

      // يبدأ التفعيل من لحظة الوصول إلى 15 دقيقة قبل الرحلة
      final enableFrom = startTime.subtract(const Duration(minutes: 15));

      return !now.isBefore(enableFrom);
    } catch (_) {
      return false;
    }
  }

  // ── تحويل بيانات Firestore → TripItem (نموذج صديقتك) ──
  TripItem _mapToTripItem(Map<String, dynamic> data) {
    final tripName = data['tripName'] as String? ?? '';
    final status = _normalizedTripStatus(data['status'] as String?);

    final isReturn =
        tripName.contains('عودة') || (data['routeType'] as String? ?? '') == 'back';

    final startAt = data['startAt'];

    DateTime? startTime;
    if (startAt != null) {
      try {
        startTime = (startAt as dynamic).toDate();
      } catch (_) {}
    }

    String formattedTime = '—';
    if (startTime != null) {
      final hour = startTime.hour;
      final minute = startTime.minute.toString().padLeft(2, '0');

      final isAm = hour < 12;
      final displayHour = hour % 12 == 0 ? 12 : hour % 12;

      formattedTime = '$displayHour:$minute ${isAm ? 'ص' : 'م'}';
    }

    return TripItem(
      type: isReturn ? TripType.back : TripType.go,
      title: tripName,
      destination: data['routeName'] as String? ??
          data['destination'] as String? ??
          tripName,
      time: formattedTime,
      passengers: (data['passengersCount'] as num?)?.toInt() ?? 0,
      isExpanded: true,
      tripId: data['tripId'] as String? ?? '',
      tripStatus: status,
      startAt: startTime,
    );
  }

  // ── إبقاء نفس منطق الفلترة تقريبًا لكن على البيانات الخام ──
  List<Map<String, dynamic>> get filteredRawTrips {
    if (selectedFilter == "الكل") return _ctrl.trips;

    if (selectedFilter == "ذهاب") {
      return _ctrl.trips.where((data) {
        final trip = _mapToTripItem(data);
        return trip.type == TripType.go;
      }).toList();
    }

    return _ctrl.trips.where((data) {
      final trip = _mapToTripItem(data);
      return trip.type == TripType.back;
    }).toList();
  }

  // ───────────────────────────────────────────────────────
  // فتح صفحة الرحلة الحية
  //
  // المنطق الحالي الأساسي لم نكسره:
  // - SCHEDULED  → نبدأ الرحلة أولًا
  // - ACTIVE     → نفتح الصفحة فقط
  // - COMPLETED  → لا نفتحها
  //
  // أضفنا فقط:
  // - حماية خفيفة تمنع الفتح إذا الزر أصلًا غير مسموح
  //   حسب وقت startAt ومنطق التمكين
  // ───────────────────────────────────────────────────────
  Future<void> _openLivePage(TripItem trip) async {
    if (trip.tripId.isEmpty) return;

    final rawTrip = _ctrl.trips.cast<Map<String, dynamic>?>().firstWhere(
          (e) => (e?['tripId'] as String? ?? '') == trip.tripId,
          orElse: () => null,
        );

    if (rawTrip == null) return;

    if (!_isTripButtonEnabled(rawTrip)) return;

    if (_isOpeningLivePage) return;

    if (!_canOpenLiveTrip(trip)) return;

    _isOpeningLivePage = true;

    try {
      if (_shouldStartTrip(trip)) {
        await _tripRepository.startTrip(tripId: trip.tripId);
        await _ctrl.loadDriverTrips();
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DriverTripLivePage(
            tripId: trip.tripId,
            tripName: trip.title,
            driverId: widget.driverId,
            onTripCompleted: () async {
              await _ctrl.loadDriverTrips();
            },
          ),
        ),
      );

      await _ctrl.loadDriverTrips();
    } finally {
      _isOpeningLivePage = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    const Text(
                      'رحلاتي',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            color: AppColors.textDark,
                            size: 24,
                          ),
                          onPressed: _showSupportDialog,
                        ),
                        NotificationsBellButton(
                          userId: FirebaseAuth.instance.currentUser?.uid ?? '',
                          iconColor: AppColors.textDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.divider),
              Expanded(
                child: _ctrl.isLoading
                    ? _buildLoading()
                    : SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildHeaderCard(),
                            const SizedBox(height: 12),
                            Divider(
                              color: Colors.black.withOpacity(0.15),
                              height: 1,
                              thickness: 2.2,
                            ),
                            const SizedBox(height: 12),
                            if (filteredRawTrips.isEmpty)
                              _buildEmpty()
                            else
                              ...filteredRawTrips.map((rawTrip) {
                                final trip = _mapToTripItem(rawTrip);

                                return TripCard.driver(
                                  trip: trip,

                                  // نترك TripCard يعتمد على startAt الداخلي
                                  // بدل فرض التفعيل من الصفحة الأم.
                                  isStartEnabled: null,

                                  onStartTrip: () => _openLivePage(trip),
                                  onToggle: () {
                                    setState(() {
                                      trip.isExpanded = !trip.isExpanded;
                                    });
                                  },
                                );
                              }),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    final now = DateTime.now();

    final days = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];

    final months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];

    final dayName = days[now.weekday - 1];
    final dateLabel = '$dayName — ${now.day} ${months[now.month - 1]}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.fieldBg),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            textDirection: TextDirection.ltr,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  "إجمالي الرحلات ${_ctrl.trips.length}",
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF374151),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        "رحلات اليوم",
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dateLabel,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  "الرحلات المجدولة",
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _FilterDropdown(
                value: selectedFilter,
                onChanged: (v) => setState(() => selectedFilter = v),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: CircularProgressIndicator(
        color: Color(0xFF111827),
      ),
    );
  }

  Widget _buildEmpty() {
    return Container(
      margin: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          Icon(
            Icons.directions_bus_outlined,
            size: 56,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 12),
          Text(
            _ctrl.statusMessage,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _FilterDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final items = ["الكل", "ذهاب", "عودة"];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      height: 34,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            color: Color(0xFF111827),
          ),
          items: items
              .map(
                (e) => DropdownMenuItem<String>(
                  value: e,
                  child: Text(e),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}