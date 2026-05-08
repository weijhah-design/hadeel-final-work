// استيراد المكتبات اللازمة للواجهة وقاعدة البيانات والجلسة
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../../microservices/auth_service/data/user_session.dart';

// متحكم نموذج الرحلة لإضافة أو تعديل بيانات الرحلات
class TripFormController extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance; // نسخة قاعدة البيانات

  final formKey = GlobalKey<FormState>(); // مفتاح النموذج للتحقق من الصحة

  // متحكمات حقول النصوص
  final titleController = TextEditingController(); // حقل اسم الرحلة
  final timeController = TextEditingController(); // حقل عرض الوقت المختار
  final seatsController = TextEditingController(); // حقل عدد المقاعد

  String tripType = 'ذهاب'; // نوع الرحلة الافتراضي
  String? selectedDriverId; // معرف السائق المختار
  DateTime? selectedStartAt; // تاريخ ووقت الانطلاق المختار
  List<Map<String, dynamic>> selectedCoverageAreas = []; // قائمة أحياء التغطية المختارة

  bool isLoading = false; // حالة حفظ البيانات
  bool isLoadingDrivers = true; // حالة جلب قائمة السائقين
  List<Map<String, dynamic>> companyDrivers = []; // قائمة سائقي الشركة

  String? _companyCity; // مدينة الشركة الحالية

  String? get companyCity => _companyCity; // جيتير لمدينة الشركة

  // التحقق مما إذا كانت جميع الحقول المطلوبة مملوءة وبشكل صحيح
  bool get isFormValid {
    return titleController.text.trim().isNotEmpty &&
        tripType.isNotEmpty &&
        selectedStartAt != null &&
        seatsController.text.trim().isNotEmpty &&
        int.tryParse(seatsController.text.trim()) != null &&
        (int.tryParse(seatsController.text.trim()) ?? 0) > 0 &&
        selectedCoverageAreas.isNotEmpty;
  }

  // تهيئة المتحكم لعملية إضافة رحلة جديدة
  void initForAdd() {
    _clearFields(); // مسح الحقول السابقة
    _fetchDrivers(); // جلب السائقين المتاحين
    _loadCompanyCity(); // معرفة مدينة الشركة لاختيار الأحياء
  }

  // تهيئة المتحكم لعملية تعديل رحلة موجودة ببياناتها القديمة
  void initForEdit(Map<String, dynamic> tripData, String tripId) {
    titleController.text = tripData['tripName'] ?? '';
    timeController.text = tripData['startTimeLabel'] ?? '';
    tripType = tripData['trip_type'] == 'return' ? 'عودة' : 'ذهاب';
    selectedDriverId = tripData['driverId'];
    if (selectedDriverId != null && selectedDriverId!.isEmpty) {
      selectedDriverId = null;
    }
    seatsController.text = (tripData['seats'] ?? '').toString();

    // معالجة قائمة أحياء التغطية المحفوظة
    if (tripData['coverageAreas'] is List) {
      selectedCoverageAreas = (tripData['coverageAreas'] as List).map((e) {
        if (e is Map) {
          return Map<String, dynamic>.from(e);
        }
        return {'name': e.toString(), 'lat': 0.0, 'lng': 0.0};
      }).toList();
    }

    // تحويل التايم ستامب إلى ديت تايم
    if (tripData['startAt'] is Timestamp) {
      selectedStartAt = (tripData['startAt'] as Timestamp).toDate();
    }

    _fetchDrivers();
    _loadCompanyCity();
  }

  // دالة لمسح جميع الحقول
  void _clearFields() {
    titleController.clear();
    timeController.clear();
    seatsController.clear();
    tripType = 'ذهاب';
    selectedDriverId = null;
    selectedStartAt = null;
    selectedCoverageAreas = [];
  }

  // جلب مدينة الشركة لعرض الأحياء الخاصة بها فقط
  Future<void> _loadCompanyCity() async {
    final companyId = UserSession.instance.uid;
    if (companyId == null) return;

    try {
      final doc = await _db.collection('companies').doc(companyId).get();
      if (doc.exists) {
        _companyCity = doc.data()?['city'] as String?;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[TripForm] Error loading company city: $e');
    }
  }

  // جلب قائمة السائقين التابعين للشركة
  Future<void> _fetchDrivers() async {
    final companyId = UserSession.instance.uid;
    if (companyId == null) return;

    isLoadingDrivers = true;
    notifyListeners();

    try {
      final snapshot = await _db
          .collection('drivers')
          .where('companyId', isEqualTo: companyId)
          .where('status', isEqualTo: 'active')
          .get();

      companyDrivers = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['name'] ?? 'بدون اسم',
        };
      }).toList();

      // التحقق لو السائق المختار لسه موجود في القائمة
      final validIds = companyDrivers.map((e) => e['id'] as String).toList();
      if (selectedDriverId != null && selectedDriverId!.isNotEmpty && !validIds.contains(selectedDriverId)) {
        selectedDriverId = null;
      }
    } catch (e) {
      debugPrint("Error fetching drivers: $e");
    } finally {
      isLoadingDrivers = false;
      notifyListeners();
    }
  }

  // تعيين وقت الانطلاق
  void setStartAt(DateTime date) {
    selectedStartAt = date;
    notifyListeners();
  }

  // تعيين نوع الرحلة
  void setTripType(String type) {
    tripType = type;
    notifyListeners();
  }

  // تعيين السائق المختار
  void setSelectedDriver(String? driverId) {
    selectedDriverId = driverId;
    notifyListeners();
  }

  // تعيين قائمة أحياء التغطية
  void setCoverageAreas(List<Map<String, dynamic>> areas) {
    selectedCoverageAreas = areas;
    notifyListeners();
  }

  // حذف حي واحد من القائمة المختارة
  void removeCoverageArea(Map<String, dynamic> area) {
    selectedCoverageAreas.removeWhere((a) => a['name'] == area['name']);
    notifyListeners();
  }

  // حفظ الرحلة الجديدة في قاعدة البيانات
  Future<bool> saveTrip() async {
    if (!formKey.currentState!.validate()) return false; // التأكد من صحة الحقول
    if (!isFormValid) return false;

    final companyId = UserSession.instance.uid;
    if (companyId == null) return false;

    isLoading = true;
    notifyListeners();

    try {
      final docRef = _db.collection('trips').doc(); // إنشاء معرف جديد
      final now = FieldValue.serverTimestamp();

      // تجهيز بيانات الرحلة الكاملة (بيانات مدخلة + بيانات افتراضية للنظام)
      final tripData = {
        'tripId': docRef.id,
        'tripName': titleController.text.trim(),
        'trip_type': tripType == 'عودة' ? 'return' : 'go',
        'companyId': companyId,
        'driverId': selectedDriverId ?? '',
        'startAt': selectedStartAt != null
            ? Timestamp.fromDate(selectedStartAt!)
            : now,
        'startTimeLabel': timeController.text.trim(),
        'seats': int.tryParse(seatsController.text.trim()) ?? 0,
        'coverageAreas': selectedCoverageAreas,

        'status': 'SCHEDULED', // الحالة المجدولة

        // بيانات تقنية لازمة لخوارزمية تتبع الرحلة (قيم افتراضية)
        'activePassengerCount': 0,
        'algorithmDistanceMeters': 0,
        'algorithmEtaMinutes': 0,
        'authorizedPassengerIds': <String>[],
        'completedStopsCount': 0,
        'currentDriverLocation': null,
        'currentTargetPassengerId': '',
        'currentTargetStopId': '',
        'endedAt': null,
        'lastLocationUpdatedAt': now,
        'livePassengerEtas': <String, dynamic>{},
        'needsReplanning': false,
        'planVersion': 1,
        'replanningReason': null,
        'routePhase': 'pickup',
        'routeVersion': 1,
        'startedAt': null,
        'totalStopsCount': 0,
        'userLiveView': <String, dynamic>{},

        'createdAt': now,
        'updatedAt': now,
      };

      await docRef.set(tripData); // حفظ في الفايرستور
      _clearFields(); // تفريغ الحقول بعد الإضافة الناجحة
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("Error saving trip: $e");
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // تحديث بيانات رحلة موجودة مسبقاً
  Future<bool> updateTrip(String tripId) async {
    if (!formKey.currentState!.validate()) return false;

    isLoading = true;
    notifyListeners();

    try {
      // تجهيز البيانات التي تغيرت فقط
      final tripData = <String, dynamic>{
        'tripName': titleController.text.trim(),
        'trip_type': tripType == 'عودة' ? 'return' : 'go',
        'driverId': selectedDriverId ?? '',
        'startTimeLabel': timeController.text.trim(),
        'seats': int.tryParse(seatsController.text.trim()) ?? 0,
        'coverageAreas': selectedCoverageAreas,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (selectedStartAt != null) {
        tripData['startAt'] = Timestamp.fromDate(selectedStartAt!);
      }

      await _db.collection('trips').doc(tripId).update(tripData); // تحديث المستند
      return true;
    } catch (e) {
      debugPrint("Error updating trip: $e");
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    // تنظيف الذاكرة من المتحكمات عند إغلاق الصفحة
    titleController.dispose();
    timeController.dispose();
    seatsController.dispose();
    super.dispose();
  }
}
