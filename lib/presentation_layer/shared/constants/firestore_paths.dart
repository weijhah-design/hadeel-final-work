/// هذا الملف يجمع "أسماء" Collections/Subcollections في Firestore
/// عشان ما نكررها في كل مكان (وتقل الأخطاء الإملائية).
library;

class FirestorePaths {
  // =========================
  // Main collections (رئيسية)
  // =========================
  static const String users = "users";
  static const String companies = "companies";
  static const String drivers = "drivers";
  static const String passengers = "passengers";

  static const String trips = "trips";
  static const String bookings = "bookings";
  static const String subscriptions = "subscriptions";

  static const String paymentEvidence = "paymentEvidence";
  static const String complaints = "complaints";
  static const String ratings = "ratings";
  static const String notifications = "notifications";

  static const String companyJoinRequests = "companyJoinRequests";

  // =========================
  // Subcollections (داخل docs)
  // =========================
  /// داخل trips/{tripId}/tripstops
  static const String tripStops = "tripstops";

  /// مثال لو مستقبلاً سويتي:
  /// chats/{chatId}/messages
  static const String messages = "messages";

  static const String tripEvents = "events";
}
