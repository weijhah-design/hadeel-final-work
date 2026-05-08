import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_weijhah_app/data/models/user_live_trip_models.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/repository/user_live_trip_repository.dart';

class UserDriverStreamService {
  // ──────────────────────────────────────────────────────────────────────
  // الـ Repository والـ Subscription
  // ──────────────────────────────────────────────────────────────────────

  /// البوابة الوحيدة للتواصل مع Firestore
  final UserLiveTripRepository _repository;

  /// اشتراك stream السائق الحي
  StreamSubscription<DriverInfoModel?>? _driverSub;

  // ──────────────────────────────────────────────────────────────────────
  // البيانات المحفوظة
  // ──────────────────────────────────────────────────────────────────────

  /// بيانات السائق الحالية (اسم، تقييم، موقع)
  DriverInfoModel? _driver;

  /// getter عام لقراءة بيانات السائق
  DriverInfoModel? get driver => _driver;

  /// رقم هاتف السائق (يُجلب مرة واحدة فقط)
  String _cachedPhone = '';

  /// آخر driverId تم ربط الخدمة عليه
  String _currentDriverId = '';

  // ──────────────────────────────────────────────────────────────────────
  // Callback للإخطار بتغيير البيانات
  // ──────────────────────────────────────────────────────────────────────

  /// يُستدعى عند كل تغيير في بيانات السائق (اسم، تقييم، هاتف)
  /// الكنترولر يمرر هنا: notifyListeners()
  final VoidCallback onDriverUpdated;

  // ──────────────────────────────────────────────────────────────────────
  // Constructor
  // ──────────────────────────────────────────────────────────────────────
  UserDriverStreamService({
    required UserLiveTripRepository repository,
    required this.onDriverUpdated,
  }) : _repository = repository;

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: startListening
  //
  // الهدف:
  // بدء الاستماع لبيانات السائق من drivers/{driverId}.
  // ثم جلب رقم هاتفه من users/{driverId} مرة واحدة.
  //
  // تعديل مهم:
  // إذا تغيّر driverId يجب تصفير الكاش حتى لا يظهر رقم سائق سابق
  // مع اسم سائق جديد.
  // ──────────────────────────────────────────────────────────────────────
  void startListening(String driverId) {
    if (driverId.isEmpty) return;

    // إذا تغيّر السائق فعلًا، صفّر البيانات المرتبطة بالسائق السابق
    if (_currentDriverId != driverId) {
      _currentDriverId = driverId;
      _cachedPhone = '';
      _driver = null;
    }

    // إلغاء الاشتراك القديم أولاً
    _driverSub?.cancel();

    _driverSub = _repository.watchDriver(driverId).listen(
      (value) async {
        // السائق غير موجود → امسح بياناته
        if (value == null) {
          _driver = null;
          onDriverUpdated();
          return;
        }

        // هل عندنا رقم هاتف محفوظ مسبقاً؟
        if (_cachedPhone.isNotEmpty) {
          // حدّث الاسم والتقييم واحتفظ بالرقم المحفوظ
          _driver = value.copyWith(phone: _cachedPhone);
          onDriverUpdated();
        } else {
          // أول مرة: أظهر البيانات المتاحة فوراً (بدون رقم)
          _driver = value;
          onDriverUpdated();

          // ثم اجلب الرقم بشكل غير متزامن
          final phone = await _repository.fetchDriverPhone(driverId);

          // تأكد أن الخدمة ما زالت على نفس السائق قبل التحديث
          if (_currentDriverId != driverId) return;

          if (phone.isNotEmpty && _driver != null) {
            _cachedPhone = phone;
            _driver = _driver!.copyWith(phone: phone);
            onDriverUpdated();
          }
        }
      },
      onError: (error) {
        debugPrint('⚠️ [DriverStream] خطأ في stream السائق: $error');
        // لا نمسح بيانات السائق عند خطأ مؤقت في الشبكة
      },
    );
  }

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: stopListening
  // ──────────────────────────────────────────────────────────────────────
  Future<void> stopListening() async {
    await _driverSub?.cancel();
    _driverSub = null;
  }

  // ──────────────────────────────────────────────────────────────────────
  // Getters مساعدة للكنترولر
  // ──────────────────────────────────────────────────────────────────────
  String get driverPhone => _cachedPhone;

  // ──────────────────────────────────────────────────────────────────────
  // الدالة: dispose
  // ──────────────────────────────────────────────────────────────────────
  Future<void> dispose() async {
    await stopListening();
    _driver = null;
    _cachedPhone = '';
    _currentDriverId = '';
  }
}