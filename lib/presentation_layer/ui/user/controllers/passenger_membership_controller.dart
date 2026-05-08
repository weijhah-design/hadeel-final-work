// استيراد المكتبات والمديلات والخدمات
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/user_subscription_status.dart';
import 'package:flutter_weijhah_app/microservices/company_service/company_service.dart';
import 'passenger_notification_facade.dart';
import 'passenger_navigation_controller.dart';
import 'passenger_booking_controller.dart';

// كنترولر إدارة حالة عضوية الراكب مع شركة نقل
class PassengerMembershipController with ChangeNotifier {
  final PassengerNavigationController _navigationController;
  final PassengerBookingController _bookingController;

  // استلام المتحكمات الأخرى عند الإنشاء (Dependency Injection)
  PassengerMembershipController(this._navigationController, this._bookingController);

  final CompanyService _companyService = CompanyService.instance;
  // اشتراك لمراقبة طلب الانضمام
  StreamSubscription<Map<String, dynamic>?>? _joinRequestSubscription;
  String? _lastSubscriptionStatus; 
  
  bool _hasJoinedCompany = false;
  bool get hasJoinedCompany => _hasJoinedCompany;

  String? _joinedCompanyName;
  String? get joinedCompanyName => _joinedCompanyName;
  
  String? _joinRequestStatus; 
  String? get joinRequestStatus => _joinRequestStatus;

  bool _isInitialLoading = false;
  bool get isInitialLoading => _isInitialLoading;

  // تحويل نص الحالة من السيرفر إلى Enum لسهولة التعامل في الأكواد
  UserSubscriptionStatus get subscriptionStatus {
    if (!_hasJoinedCompany || _joinRequestStatus == null) return UserSubscriptionStatus.none;
    switch (_joinRequestStatus) {
      case 'approved': return UserSubscriptionStatus.approved;
      case 'rejected': return UserSubscriptionStatus.rejected;
      case 'pending':
      default: return UserSubscriptionStatus.pending;
    }
  }

  // دالة تُستدعى عند إرسال طلب انضمام جديد
  void setJoinRequestPending(String companyName) {
    _hasJoinedCompany = true;
    _joinedCompanyName = companyName;
    _joinRequestStatus = 'pending';
    
    // توجيه اليوزر لصفحة الرئيسية بعد إرسال الطلب
    _navigationController.setNavigationEventToHome();
    
    notifyListeners();
  }

  // دالة تجلب بيانات الطلب (مغلفة لاستخدامات مستقبلية)
  Future<String?> fetchUserJoinRequestData() async {
    initStream();
    return null;
  }

  // دالة تشغيل مراقبة حالة الطلب من السيرفر (Stream)
  void initStream() {
    if (_joinRequestSubscription != null) return; // لو شغالة خلاص

    _isInitialLoading = true;
    notifyListeners();

    // الاستماع لتغييرات حالة الطلب في الفايربيز
    _joinRequestSubscription = _companyService.streamUserJoinRequest().listen(
      (requestData) {
        if (requestData != null) {
          _hasJoinedCompany = true;
          _joinedCompanyName = requestData['companyName'] as String?;
          final newStatus = requestData['status'] as String?;

          // لو الحالة تغيرت، أرسل إشعار لليوزر (زي: تم قبولك)
          if (newStatus != null && newStatus != _lastSubscriptionStatus) {
            if (_lastSubscriptionStatus != null) {
              PassengerNotificationFacade.notifySubscriptionStatus(newStatus, _joinedCompanyName);
            }
            _lastSubscriptionStatus = newStatus;
          }

          _joinRequestStatus = newStatus;
        } else {
          // لو مافيه بيانات، يعني ما انضم لشركة لسه
          _hasJoinedCompany = false;
          _joinedCompanyName = null;
          _joinRequestStatus = null;
          _lastSubscriptionStatus = null;
        }
        _isInitialLoading = false; 
        notifyListeners();
      },
      onError: (error) {
        debugPrint('Error listening to join request stream: $error');
        _isInitialLoading = false;
        notifyListeners();
      },
    );

    // تشغيل مراقبة الحجوزات تلقائياً مع العضوية
    _bookingController.initBookingStream();
  }

  // مسح البيانات عند تسجيل الخروج
  void clear() {
    _hasJoinedCompany = false;
    _joinedCompanyName = null;
    _joinRequestStatus = null;
    _lastSubscriptionStatus = null;
    _isInitialLoading = false;
    _joinRequestSubscription?.cancel();
    _joinRequestSubscription = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _joinRequestSubscription?.cancel(); // إيقاف المراقبة عند الحذف
    super.dispose();
  }
}
