// هنا أستورد مكتبات الزمن والواجهة
import 'dart:async';
import 'package:flutter/material.dart';
// هنا أستورد مكتبة خرائط جوجل
import 'package:google_maps_flutter/google_maps_flutter.dart';
// هنا أستورد مكتبة تحديد الموقع الجغرافي
import 'package:geolocator/geolocator.dart';

// هنا أستورد الثيم والويدجت والخدمات الخاصة بالموقع
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../services/location_service.dart';

// هنا أنشئ صفحة اختيار الموقع (Stateful)
class LocationPickerPage extends StatefulWidget {
  // هنا المتغيرات اللي ممكن تجينا من الصفحة السابقة
  final String? title; // عنوان البحث
  final LatLng? initialCenter; // إحداثيات البداية

  // هنا المنشئ
  const LocationPickerPage({super.key, this.title, this.initialCenter});

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

// هنا حالة صفحة اختيار الموقع
class _LocationPickerPageState extends State<LocationPickerPage> {
  // هنا متحكم خريطة جوجل
  GoogleMapController? _mapController;

  // هنا المتغيرات الحالية للموقع والعنوان
  LatLng _currentCenter = LocationService.defaultLocation; // الموقع الافتراضي (جدة)
  String _currentAddress = 'جاري تحديد الموقع...'; // نص العنوان

  // هنا متغيرات الحالة (تحميل، بحث، خطأ)
  bool _isLoading = true;
  bool _isSearching = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // هنا أبدأ تجهيز الخريطة والموقع
    _bootstrap();
  }

  // هنا دالة التجهيز الأساسية
  Future<void> _bootstrap() async {
    // 1) لو فيه موقع بداية محدد من قبل
    if (widget.initialCenter != null) {
      _currentCenter = widget.initialCenter!;
      setState(() => _isLoading = false);
      _reverseGeocode(_currentCenter); // أحول الإحداثيات لعنوان نصي
      return;
    }

    // 2) أتأكد من صلاحيات الموقع وتفعيل الخدمة
    final ok = await _ensurePermissionAndService();
    if (!mounted) return;

    if (!ok) {
      // لو ما فيه صلاحية، أفتح على الموقع الافتراضي
      _currentCenter = LocationService.defaultLocation;
      setState(() {
        _isLoading = false;
        _errorMessage ??= 'تعذر الوصول للموقع. سيتم فتح جدة افتراضيًا.';
      });
      _reverseGeocode(_currentCenter);
      return;
    }

    // 3) أجيب الموقع الحالي للمستخدم قبل ما أبني الخريطة
    final LatLng? loc = await LocationService.getCurrentLocation();
    if (!mounted) return;

    _currentCenter = loc ?? LocationService.defaultLocation;
    setState(() => _isLoading = false);
    _reverseGeocode(_currentCenter);
  }

  // هنا دالة التأكد من الصلاحيات والخدمة
  Future<bool> _ensurePermissionAndService() async {
    // هل خدمة الموقع مفعلة في الجوال؟
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _errorMessage = 'خدمات الموقع غير مفعلة. يرجى تفعيلها.';
      return false;
    }

    // فحص الصلاحية
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      _errorMessage = 'تم رفض صلاحية الوصول للموقع.';
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      _errorMessage =
          'صلاحية الموقع مرفوضة بشكل دائم. يرجى تفعيلها من الإعدادات.';
      return false;
    }

    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  // هنا دالة تحويل الإحداثيات لعنوان نصي
  Future<void> _reverseGeocode(LatLng pos) async {
    final address = await LocationService.getAddressFromLatLng(pos);
    if (!mounted) return;
    setState(() {
      _currentAddress = address ?? 'موقع غير معروف';
    });
  }

  // هنا دالة توسيط الخريطة على موقع المستخدم
  Future<void> _centerOnUser() async {
    final loc = await LocationService.getCurrentLocation();
    if (!mounted) return;

    if (loc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الحصول على موقعك الحالي')),
      );
      return;
    }

    _currentCenter = loc;
    // أحرك الكاميرا لموقع المستخدم
    _mapController?.animateCamera(CameraUpdate.newLatLngZoom(loc, 16));
    _reverseGeocode(loc);
  }

  // هنا دالة البحث عن مكان بالاسم
  Future<void> _searchPlace(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return;

    setState(() => _isSearching = true);

    // صيغ مختلفة للبحث لتحسين النتائج
    final candidates = <String>[
      clean,
      '$clean جدة',
      '$clean المملكة العربية السعودية',
      '$clean السعودية',
    ];

    LatLng? found;
    for (final q in candidates) {
      found = await LocationService.getLatLngFromAddress(q);
      if (found != null) break;
    }

    if (!mounted) return;
    setState(() => _isSearching = false);

    if (found == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لم يتم العثور على موقع مطابق')),
      );
      return;
    }

    _currentCenter = found;
    // أحرك الكاميرا للمكان اللي لقيناه
    _mapController?.animateCamera(CameraUpdate.newLatLngZoom(found, 16));
    _reverseGeocode(found);
  }

  // هنا دالة تتنفذ لما تتحرك الكاميرا في الخريطة
  void _onCameraMove(CameraPosition position) {
    _currentCenter = position.target;
  }

  // هنا دالة تتنفذ لما توقف الكاميرا عن الحركة
  void _onCameraIdle() {
    _reverseGeocode(_currentCenter);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // منع تغيير حجم الواجهة عند ظهور الكيبورد
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // ── واجهة التحميل ──
          if (_isLoading)
            Container(
              color: Colors.white.withValues(alpha: 0.9),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'جاري فتح الخريطة على موقعك...',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            // ── خريطة جوجل ──
            GoogleMap(
              mapType: MapType.normal,
              initialCameraPosition: CameraPosition(
                target: _currentCenter,
                zoom: 16,
              ),
              onMapCreated: (controller) {
                _mapController = controller;
              },
              onCameraMove: _onCameraMove,
              onCameraIdle: _onCameraIdle,
              myLocationEnabled: true, // إظهار نقطة موقعي
              myLocationButtonEnabled: false, // إخفاء زر الموقع الافتراضي
              zoomControlsEnabled: false, // إخفاء أزرار التكبير
            ),

          // ── دبوس التثبيت في المنتصف ──
          if (!_isLoading)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 35),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 50,
                  color: _isSearching ? AppColors.btnStart : AppColors.textDark,
                ),
              ),
            ),

          // ── شريط البحث ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 20,
            right: 20,
            child: Row(
              children: [
                // زر الرجوع
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 20,
                      color: Colors.black,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // حقل إدخال البحث
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: TextField(
                      textDirection: TextDirection.rtl,
                      enabled: !_isLoading,
                      decoration: InputDecoration(
                        hintText:
                            widget.title ??
                            'ابحث عن موقع (مثال: جامعة الملك عبدالعزيز)',
                        hintStyle: const TextStyle(
                          color: AppColors.textHint,
                          fontSize: 13,
                        ),
                        // أيقونة البحث أو التحميل
                        prefixIcon: _isSearching
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : const Icon(
                                Icons.search,
                                color: AppColors.textGrey,
                              ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      onSubmitted: _searchPlace,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── زر "موقعي الحالي" ──
          if (!_isLoading)
            Positioned(
              bottom: 150,
              right: 20,
              child: FloatingActionButton(
                backgroundColor: Colors.white,
                onPressed: _centerOnUser,
                tooltip: 'تحديد موقعي',
                child: const Icon(Icons.my_location, color: AppColors.textDark),
              ),
            ),

          // ── لوحة التأكيد السفلية ──
          if (!_isLoading)
            Positioned(
              bottom: 30,
              left: 20,
              right: 20,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // رسالة الخطأ إن وجدت
                  if (_errorMessage != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _errorMessage!,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  ],
                  // عرض العنوان الحالي
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _currentAddress,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.location_on,
                          color: AppColors.btnStart,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // زر تأكيد الموقع والعودة للصفحة السابقة
                  AppPrimaryButton(
                    text: 'تأكيد الموقع',
                    onPressed: () {
                      Navigator.pop(context, {
                        'latLng': _currentCenter,
                        'address': _currentAddress,
                      });
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
