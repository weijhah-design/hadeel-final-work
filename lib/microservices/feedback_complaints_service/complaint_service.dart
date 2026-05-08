import 'package:cloud_firestore/cloud_firestore.dart';
import '../../api_gateway/gateway.dart';
import '../company_service/company_service.dart';
import '../notification_service/notification_service.dart';

/// خدمة الشكاوى والدعم الفني: مسؤولة عن معالجة وإرسال شكاوى المستخدمين للشركات.
class ComplaintService {
  /// دالة تقديم شكوى جديدة
  // Updated submitComplaint to handle company role and optional subject
  Future<void> submitComplaint({
    required String userId, // معرف المستخدم مرسل الشكوى
    required String message, // نص الشكوى
    String? subject, // عنوان الموضوع (اختياري)
  }) async {
    // التحقق من وجود معرف مستخدم صحيح
    if (userId.isEmpty || userId == 'unknown_user') {
      throw Exception('UserId is required and must not be unknown_user');
    }

    // 1. جلب بيانات المستخدم لمعرفة دوره (سائق أو راكب أو شركة) واسمه
    final userData = await ApiGateway.instance.getUserData(userId);
    if (userData == null) {
      throw Exception('بيانات المستخدم غير موجودة');
    }

    final roleStr = (userData['role']?.toString() ?? '').toUpperCase();
    final name = (userData['name'] ?? userData['fullName'] ?? 'مستخدم').toString();

    String? companyId;
    String? companyName;
    String senderRole;
    String? driverId;
    String? passengerId;

    // 2. تحديد مصدر الشكوى وبيانات الشركة التابع لها
    if (roleStr == 'DRIVER') {
      senderRole = 'driver'; // الدور: سائق
      driverId = userId;
      passengerId = null;
      companyId = userData['companyId']?.toString();

      // جلب اسم الشركة لو كان السائق مرتبطاً بواحدة
      if (companyId != null && companyId.isNotEmpty) {
        final compDoc = await FirebaseFirestore.instance.collection('companies').doc(companyId).get();
        if (compDoc.exists) {
          companyName = compDoc.data()?['companyName']?.toString();
        }
      }
    } else if (roleStr == 'COMPANY') {
      // دعم الشركة مباشرة
      senderRole = 'company'; // الدور: شركة
      driverId = null;
      passengerId = null;
      // نفترض أن معرف الشركة هو userId أو أن الحقل companyId موجود
      companyId = userData['companyId']?.toString() ?? userId;
      companyName = userData['companyName']?.toString() ?? 'شركة';
    } else {
      senderRole = 'passenger'; // الدور: راكب
      driverId = null;
      passengerId = userId;

      // البحث عن بيانات الشركة في مستند الركاب أولاً
      final passDoc = await FirebaseFirestore.instance.collection('passengers').doc(userId).get();
      if (passDoc.exists && passDoc.data()?['companyId'] != null) {
        companyId = passDoc.data()!['companyId']?.toString();
        // جلب اسم الشركة باستخدام المعرف المكتشف
        if (companyId != null && companyId.isNotEmpty) {
          final compDoc = await FirebaseFirestore.instance.collection('companies').doc(companyId).get();
          if (compDoc.exists) {
            companyName = compDoc.data()?['companyName']?.toString();
          }
        }
      }
      // لو لم نجد شركة، نبحث في أحدث طلب انضمام للراكب
      if (companyId == null || companyId.isEmpty || companyName == null || companyName.isEmpty) {
        final joinRequest = await CompanyService.instance.fetchUserJoinRequest();
        if (joinRequest != null) {
          companyId = joinRequest['companyId']?.toString();
          companyName = joinRequest['companyName']?.toString();
        }
      }
    }

    // 3. إنشاء مستند الشكوى في الفايرستور
    final doc = FirebaseFirestore.instance.collection('complaints').doc();
    final now = FieldValue.serverTimestamp();

    await doc.set({
      'complaintId': doc.id,
      'complaintType': 'SUPPORT', // نوع الشكوى (دعم فني)
      'subject': subject ?? '',
      'description': message,
      'status': 'UNDER_REVIEW', // الحالة: قيد المراجعة
      'createdAt': now,
      'submittedAt': now,
      'updatedAt': now,
      'resolvedAt': null,
      'bookingId': null,
      'tripId': null,
      'companyId': companyId,
      'companyName': companyName,
      'senderId': userId,
      'senderName': name,
      'senderRole': senderRole,
      'driverId': driverId,
      'passengerId': passengerId,
    });

    // 4. إرسال تنبيه فوري للشركة بوجود شكوى جديدة (يتعامل مع شركة أو سائق/راكب بنفس الطريقة)
    if (companyId != null) {
      await NotificationService.instance.addNotification(
        userId: companyId, // حساب الشركة يستلم التنبيه
        title: 'شكوى جديدة',
        message: 'قام $name بإرسال شكوى/طلب دعم جديد.',
        type: 'complaint',
      );
    }
  }

}
