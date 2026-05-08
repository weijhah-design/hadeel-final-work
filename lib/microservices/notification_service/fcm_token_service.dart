/*
======================================================================
اسم الملف: fcm_token_service.dart

المسار المقترح:
lib/shared/services/notification_service/fcm_token_service.dart

الهدف:
إدارة FCM Token بشكل موحد داخل التطبيق

المسؤوليات:
1) طلب صلاحية الإشعارات عند الحاجة
2) جلب FCM token من Firebase Messaging
3) حفظ التوكن داخل users/{userId}
4) تحديث التوكن تلقائيًا عند تغيّره

مهم:
- هذا الملف لا يتعامل مع Authentication
- بل يعمل بعد معرفة المستخدم الحالي فقط
- اعتمدنا users/{userId} كمصدر موحد للتوكن
======================================================================
*/

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class FcmTokenService {
  FcmTokenService._();
  static final FcmTokenService instance = FcmTokenService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  StreamSubscription<String>? _refreshSub;

  /*
  ======================================================================
  initForUser
  ======================================================================

  تُستدعى بعد معرفة المستخدم الحالي.
  الهدف:
  - طلب الصلاحية
  - جلب token
  - حفظه في Firestore
  - متابعة تغيّره لاحقًا
  */
  Future<void> initForUser(String userId) async {
    try {
      // على Android غالبًا تُقبل مباشرة،
      // وعلى iOS هذه الخطوة مهمة جدًا.
      await _messaging.requestPermission();

      final token = await _messaging.getToken();

      if (token != null && token.trim().isNotEmpty) {
        await _saveTokenToUsers(userId, token);
      }

      // نتأكد ألا نكرر الاشتراك أكثر من مرة
      await _refreshSub?.cancel();
      _refreshSub = _messaging.onTokenRefresh.listen((newToken) async {
        if (newToken.trim().isEmpty) return;
        await _saveTokenToUsers(userId, newToken);
      });
    } catch (e) {
      debugPrint('❌ [FCM] initForUser failed: $e');
    }
  }

  /*
  ======================================================================
  clearLocalListener
  ======================================================================

  هذه الدالة لا تحذف التوكن من Firestore،
  بل فقط تلغي الاستماع المحلي داخل التطبيق.
  */
  Future<void> clearLocalListener() async {
    await _refreshSub?.cancel();
    _refreshSub = null;
  }

  /*
  ======================================================================
  _saveTokenToUsers
  ======================================================================

  نعتمد users/{userId} كمصدر موحد للتوكن.
  وهذا يتوافق مع الاتجاه الصحيح الذي نريد أن نعتمده لاحقًا
  داخل Cloud Functions أيضًا.
  */
  Future<void> _saveTokenToUsers(String userId, String token) async {
    try {
      await _db.collection('users').doc(userId).set({
        'fcmToken': token,
        'fcmUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('✅ [FCM] token saved in users/$userId');
    } catch (e) {
      debugPrint('❌ [FCM] save token failed: $e');
    }
  }
}