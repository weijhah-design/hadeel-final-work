// استيراد مكتبة فلاتر ومديل أحداث التنقل
import 'package:flutter/material.dart';
import '../models/user_navigation_event.dart';

// كنترولر لإدارة أحداث التنقل التلقائي للراكب
class PassengerNavigationController with ChangeNotifier {
  // متغير يحفظ الحدث الحالي (مثلاً: اذهب للرئيسية)
  UserNavigationEvent _navigationEvent = UserNavigationEvent.none;
  UserNavigationEvent get navigationEvent => _navigationEvent;

  // دالة تُستدعى بعد تنفيذ التنقل لمسح الحدث
  void consumeNavigationEvent() {
    if (_navigationEvent != UserNavigationEvent.none) {
      _navigationEvent = UserNavigationEvent.none;
      notifyListeners(); // تنبيه الواجهة
    }
  }
  
  // طلب الانتقال لصفحة الرئيسية
  void setNavigationEventToHome() {
    _navigationEvent = UserNavigationEvent.navigateToHome;
    notifyListeners();
  }
  
  // طلب الانتقال لصفحة الانضمام لشركة
  void setNavigationEventToJoinCompany() {
    _navigationEvent = UserNavigationEvent.navigateToJoinCompany;
    notifyListeners();
  }

  // مسح كل الأحداث
  void clear() {
    _navigationEvent = UserNavigationEvent.none;
    notifyListeners();
  }
}
