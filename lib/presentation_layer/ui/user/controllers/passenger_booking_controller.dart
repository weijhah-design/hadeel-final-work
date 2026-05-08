// استيراد المكتبات والخدمات والمديلات
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/booked_trip.dart';
// استيراد خدمة الحجز من المايكروسيرفس
import 'package:flutter_weijhah_app/microservices/booking_service/booking_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import '../../../../microservices/notification_service/notification_service.dart';
import 'passenger_notification_facade.dart';

// كنترولر إدارة عمليات حجز الرحلات للراكب
class PassengerBookingController with ChangeNotifier {
  // حالة تحميل الحجز
  bool _isBookingLoading = false;
  bool get isBookingLoading => _isBookingLoading;

  // لستة الرحلات النشطة المحجوزة
  final List<BookedTrip> _activeTrips = [];
  List<BookedTrip> get activeTrips => List.unmodifiable(_activeTrips);

  // اشتراك للاستماع لتحديثات الحجوزات من قاعدة البيانات
  StreamSubscription<List<Map<String, dynamic>>>? _bookingsSubscription;

  // دالة تشغل مراقبة الحجوزات
  void initBookingStream() {
    if (_bookingsSubscription != null) return; // لو شغالة خلاص

    // الاستماع لخدمة الحجز (Stream)
    _bookingsSubscription = BookingService.instance.streamPassengerBookings().listen(
      (bookingsData) {
        _activeTrips.clear(); // أمسح القديم
        for (var data in bookingsData) {
          // أضيف كل حجز جديد للستة
          _activeTrips.add(BookedTrip(
            bookingId: data['bookingId'] ?? data['id'],
            tripId: data['tripId'],
            companyId: data['companyId'],
            title: data['tripName'] ?? 'رحلة',
            university: data['university'] ?? '',
            time: data['startTimeLabel'] ?? '',
            departureAddress: data['pickupLocation'] ?? '',
            departureLatLng: const LatLng(0, 0),
            arrivalAddress: data['destinationLocation'] ?? '',
            arrivalLatLng: const LatLng(0, 0),
          ));
        }
        notifyListeners(); // تنبيه الواجهة بالتغيير
      },
    );
  }

  // دالة تنفيذ عملية حجز رحلة جديدة
  Future<(bool, String?)> bookTrip({
    required String tripId,
    required String companyId,
    required String title,
    required String university,
    required String time,
    required LatLng departureLatLng,
    required String departureAddress,
    required LatLng arrivalLatLng,
    required String arrivalAddress,
  }) async {
    _isBookingLoading = true;
    notifyListeners();

    // استدعاء خدمة إنشاء الحجز
    final result = await BookingService.instance.createBooking(
      tripId: tripId,
      companyId: companyId,
      tripName: title,
      university: university,
      startTimeLabel: time,
      pickupLocation: departureAddress,
      destinationLocation: arrivalAddress,
      pickupLatLng: {'lat': departureLatLng.latitude, 'lng': departureLatLng.longitude},
      destinationLatLng: {'lat': arrivalLatLng.latitude, 'lng': arrivalLatLng.longitude},
    );

    // لو نجح الحجز، أظهر إشعار محلي
    if (result.$1) {
      PassengerNotificationFacade.notifyBookingSuccess(title);
    }

    _isBookingLoading = false;
    notifyListeners();

    return result; // (نجاح، رسالة خطأ)
  }

  // دالة إلغاء حجز رحلة
  Future<void> cancelTrip(BookedTrip trip) async {
    if (trip.bookingId == null) return;
    await BookingService.instance.cancelBooking(trip.bookingId!);
  }

  // دالة مسح البيانات (عند تسجيل الخروج مثلاً)
  void clear() {
    _isBookingLoading = false;
    _activeTrips.clear();
    _bookingsSubscription?.cancel();
    _bookingsSubscription = null;
    notifyListeners();
  }

  // دالة طلب رحلة إضافية من الشركة (لما تكون المقاعد ممتلئة)
  Future<(bool, String?)> requestFullTrip({
    required String companyId,
    required String tripName,
  }) async {
    _isBookingLoading = true;
    notifyListeners();

    try {
      final uid = UserSession.instance.uid;
      if (uid == null) throw Exception('No active session.');

      // أجيب اسم الراكب من قاعدة البيانات
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final userName = userDoc.data()?['name'] ?? 'راكب';

      // إرسال إشعار للشركة بالطلب
      await NotificationService.instance.addNotification(
        userId: companyId,
        title: 'طلب رحلة (بسبب نفاد المقاعد)',
        message: 'قام $userName بطلب الرحلة $tripName بسبب نفاد المقاعد',
        type: 'trip',
      );

      _isBookingLoading = false;
      notifyListeners();
      return (true, null);
    } catch(e) {
      _isBookingLoading = false;
      notifyListeners();
      return (false, e.toString());
    }
  }

  @override
  void dispose() {
    _bookingsSubscription?.cancel(); // إيقاف المراقبة عند حذف الكنترولر
    super.dispose();
  }
}
