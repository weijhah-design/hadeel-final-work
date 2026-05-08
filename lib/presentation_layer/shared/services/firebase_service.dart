import 'package:cloud_firestore/cloud_firestore.dart';

/// خدمة عامة للوصول لـ FirebaseFirestore من مكان واحد
/// (بدال ما نسوي FirebaseFirestore.instance بكل ملف)
class FirebaseService {
  // Singleton (اختياري لكنه ممتاز) عشان ما ننشئ كذا نسخة
  static final FirebaseService _instance = FirebaseService._internal();

  factory FirebaseService() => _instance;

  FirebaseService._internal();

  /// الـ instance الرئيسي لـ Firestore
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
}