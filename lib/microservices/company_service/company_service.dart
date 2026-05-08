import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../data/models/company_model.dart';
import '../../microservices/auth_service/data/user_session.dart';
import 'package:firebase_auth/firebase_auth.dart'; // أضيفي هذا فوق

/// خدمة الشركات: مسؤولة عن جميع عمليات قاعدة البيانات لمجموعة الشركات (companies) وطلبات الانضمام (joinRequests).
class CompanyService {
  // نمط السينجلتون (Singleton) لضمان نسخة واحدة من الخدمة
  CompanyService._();
  static final CompanyService instance = CompanyService._();

  final _db = FirebaseFirestore.instance;
  // الوصول السريع لمجموعات الشركات، طلبات الانضمام، وإثباتات الدفع
  CollectionReference<Map<String, dynamic>> get _companies => _db.collection('companies');
  CollectionReference<Map<String, dynamic>> get _joinRequests => _db.collection('joinRequests');
  CollectionReference<Map<String, dynamic>> get _paymentEvidence => _db.collection('paymentEvidence');

  /// جلب جميع الشركات النشطة من الفايرستور
  Future<List<CompanyModel>> fetchCompanies() async {
    try {
      final snapshot = await _companies.get();
      debugPrint('[CompanyService] Total docs in companies: ${snapshot.docs.length}');

      final companies = <CompanyModel>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final company = CompanyModel.fromFirestore(doc.id, data);

        // إضافة الشركات المقبولة فقط (Approved) أو التي لديها حالة نشطة
        final isApproved = company.approvalStatus?.toLowerCase() == 'approved';
        if (isApproved || (company.isActive && company.approvalStatus == null)) {
          companies.add(company);
        }
      }

      debugPrint('[CompanyService] Active/Approved companies loaded: ${companies.length}');
      return companies;
    } catch (e) {
      debugPrint('[CompanyService] Error fetching companies: $e');
      return [];
    }
  }

  /// جلب بيانات شركة واحدة بواسطة معرفها
  Future<CompanyModel?> fetchCompanyById(String companyId) async {
    try {
      final doc = await _companies.doc(companyId).get();
      if (!doc.exists) return null;
      return CompanyModel.fromFirestore(doc.id, doc.data()!);
    } catch (e) {
      debugPrint('[CompanyService] Error fetching company $companyId: $e');
      return null;
    }
  }

  /// تقديم طلب انضمام لشركة معينة مع إمكانية رفع صورة الإيصال
  Future<(bool, String?)> submitJoinRequest({
    required String companyId, // معرف الشركة
    required String companyName, // اسم الشركة
    File? receiptImage, // ملف صورة الإيصال
    String? note, // ملاحظة إضافية
  }) async {
 /// جلب UID من Firebase (فقط إذا المستخدم مسجل دخول فعلي)
final uid = UserSession.instance.uid;

if (uid == null) {
  return (false, 'المستخدم غير مسجل دخول فعليًا في Firebase');
}

try {
  String imageUrl = '';
      
      // 1. رفع صورة الإيصال لـ Firebase Storage لو كانت موجودة
      if (receiptImage != null) {
        final String fileName = '${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final storageRef = FirebaseStorage.instance.ref().child('receipts/$fileName');
        
        final fileBytes = await receiptImage.readAsBytes();
        final metadata = SettableMetadata(contentType: 'image/jpeg');
/// جلب المستخدم الحالي من Firebase
final user = FirebaseAuth.instance.currentUser;

/// طباعة UID للتأكد 100% أنه موجود
debugPrint('[CompanyService] currentUser before upload: ${user?.uid}');

/// 🔥 مهم:
/// تحديث الـ token الخاص بالمستخدم
/// أحياناً Firebase يحتاج token حديث قبل عمليات Storage
await user?.getIdToken(true);

/// الآن نبدأ رفع الصورة
final uploadTask = storageRef.putData(fileBytes, metadata);
        
        
        // استخدام مهلة زمنية (Timeout) للرفع لضمان استجابة التطبيق
        final snapshot = await Future.any<TaskSnapshot>([
          uploadTask,
          Future<TaskSnapshot>.delayed(const Duration(seconds: 20), () => throw Exception('تعذر رفع الصورة. تأكد من اتصالك بالإنترنت.')),
        ]);
        
        imageUrl = await snapshot.ref.getDownloadURL(); // الحصول على رابط الصورة
      }

      // 2. إنشاء مستند طلب الانضمام في الفايرستور
      final joinRequestDoc = await _joinRequests.add({
        'userId': uid,
        'companyId': companyId,
        'companyName': companyName,
        'status': 'pending', // الحالة الافتراضية: قيد الانتظار
        'requestedAt': FieldValue.serverTimestamp(),
      });

      // 3. حفظ بيانات إثبات الدفع في مجموعة منفصلة للتوثيق
      final evidenceDocRef = _paymentEvidence.doc();
      await evidenceDocRef.set({
        'paymentEvidenceId': evidenceDocRef.id,
        'userId': uid,
        'companyId': companyId,
        'joinRequestId': joinRequestDoc.id,
        'imageUrl': imageUrl,
        'note': note ?? '',
        'status': 'pending',
        'uploadedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return (true, null);
    } catch (e) {
      debugPrint('[CompanyService] Error submitting join request: $e');
      return (false, 'حدث خطأ أثناء الإرسال: $e');
    }
  }

  /// جلب أحدث طلب انضمام للمستخدم الحالي (لمعرفة حالته)
  Future<Map<String, dynamic>?> fetchUserJoinRequest() async {
    final uid = UserSession.instance.uid;
    if (uid == null) return null;

    try {
      final snapshot = await _joinRequests.where('userId', isEqualTo: uid).get();
      if (snapshot.docs.isEmpty) return null;

      // ترتيب الطلبات محلياً لإحضار الأحدث (لتجنب الحاجة لفهرس مركب في الفايرستور)
      final docs = snapshot.docs.toList();
      docs.sort((a, b) {
        final aTime = (a.data()['requestedAt'] as Timestamp?)?.toDate();
        final bTime = (b.data()['requestedAt'] as Timestamp?)?.toDate();
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return bTime.compareTo(aTime);
      });

      final data = docs.first.data();
      return {
        'status': (data['status'] as String?)?.toLowerCase(),
        'companyName': data['companyName'],
        'companyId': data['companyId'],
      };
    } catch (e) {
      debugPrint('[CompanyService] Error fetching join request: $e');
      return null;
    }
  }

  /// جلب بث مباشر لأحدث طلب انضمام للمستخدم (لتحديث الواجهة تلقائياً)
  Stream<Map<String, dynamic>?> streamUserJoinRequest() {
    final uid = UserSession.instance.uid;
    if (uid == null) return Stream.value(null);

    return _joinRequests
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;

      final docs = snapshot.docs.toList();
      docs.sort((a, b) {
        final aTime = (a.data()['requestedAt'] as Timestamp?)?.toDate();
        final bTime = (b.data()['requestedAt'] as Timestamp?)?.toDate();
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return bTime.compareTo(aTime);
      });

      final data = docs.first.data();
      return {
        'status': (data['status'] as String?)?.toLowerCase(),
        'companyName': data['companyName'],
        'companyId': data['companyId'],
      };
    });
  }

  /// جلب بث مباشر لطلبات الانضمام لشركة معينة بناءً على الحالة (للوحة تحكم الشركة)
  Stream<List<Map<String, dynamic>>> streamCompanyJoinRequests(String companyId, String status) {
    return _joinRequests
        .where('companyId', isEqualTo: companyId)
        .where('status', isEqualTo: status)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
  }

  /// قبول طلب انضمام وإنشاء مستند "راكب" (passenger) مرتبط بالشركة
  Future<void> approveJoinRequest(String requestId) async {
    final requestRef = _joinRequests.doc(requestId);
    
    // 1. تحديث حالة الطلب إلى مقبول
    await requestRef.update({
      'status': 'approved', 
      'approvedAt': FieldValue.serverTimestamp()
    });

    // 2. جلب بيانات الطلب لمعرفة معرف المستخدم والشركة
    final snap = await requestRef.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final userId = data['userId'] as String? ?? '';
    final companyId = data['companyId'] as String? ?? '';
    if (userId.isEmpty || companyId.isEmpty) return;

    // 3. جلب الملف الشخصي للمستخدم لنقل بياناته لمستند الراكب
    final userDoc = await _db.collection('users').doc(userId).get();
    final userData = userDoc.data() ?? {};

    // 4. إنشاء أو تحديث مستند الراكب في الشركة
    await _db.collection('passengers').doc(userId).set({
      'passengerId': userId,
      'userId': userId,
      'companyId': companyId,
      'name': userData['name'] ?? userData['fullName'] ?? '',
      'phone': userData['phone'] ?? userData['phoneNumber'] ?? '',
      'nationalId': userData['nationalId'] ?? '',
      'city': userData['city'] ?? '',
      'district': userData['district'] ?? '',
      'latitude': userData['latitude'],
      'longitude': userData['longitude'],
      'status': 'active', // تفعيل الراكب في الشركة
      'joinRequestId': requestId,
      'approvedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// رفض طلب انضمام راكب
  Future<void> rejectJoinRequest(String requestId) async {
    await _joinRequests.doc(requestId).update({
      'status': 'rejected', 
      'rejectedAt': FieldValue.serverTimestamp()
    });
  }

  /// جلب تفاصيل طلب الانضمام (بيانات المستخدم + صورة إيصال الدفع) للعرض للشركة
  Future<Map<String, String?>> getJoinRequestDetails(String userId, String requestId) async {
    String? name = 'مستخدم';
    String? phone = '';
    String? imageUrl;

    try {
      // جلب بيانات التواصل
      final userDoc = await _db.collection('users').doc(userId).get();
      if (userDoc.exists) {
        final data = userDoc.data()!;
        name = (data['name'] ?? data['fullName'] ?? 'مستخدم').toString();
        phone = (data['phone'] ?? '').toString();
      }

      // جلب صورة الإيصال المرتبطة بهذا الطلب
      final paymentDocs = await _paymentEvidence
          .where('joinRequestId', isEqualTo: requestId)
          .limit(1)
          .get();

      if (paymentDocs.docs.isNotEmpty) {
        imageUrl = paymentDocs.docs.first.data()['imageUrl'] as String?;
      }
    } catch (e) {
      debugPrint('[CompanyService] Error fetching details: $e');
    }
    return {'name': name, 'phone': phone, 'imageUrl': imageUrl};
  }
}
