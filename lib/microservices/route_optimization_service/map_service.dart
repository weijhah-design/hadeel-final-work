/*
======================================================================
اسم الملف:
map_service.dart

الطبقة:
Microservices / Route Optimization Service

الهدف من الملف:
تجميع كل ما يخص عناصر الخريطة في مكان واحد، مثل:
- إنشاء علامات الخريطة Markers
- إنشاء خط المسار Polyline
- تجهيز العناصر التي ستعرض داخل GoogleMap

مهم جدًا:
هذا الملف لا يقرأ من Firestore
ولا يحسب ETA
ولا يعيد التخطيط
ولا يتصل مباشرة بـ Google Directions API

هو فقط يساعدنا في:
- تحويل البيانات إلى عناصر قابلة للعرض على الخريطة
======================================================================
*/

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapService {
  /// مجموعة العلامات التي ستظهر على الخريطة
  final Set<Marker> markers = {};

  /// مجموعة الخطوط التي تمثل المسار
  final Set<Polyline> polylines = {};

  /*
  ======================================================================
  الدالة: clearMap

  الهدف:
  تنظيف الخريطة من أي markers أو polylines قديمة قبل إعادة الرسم.

  Input:
  - لا يوجد

  Output:
  - حذف كل العناصر القديمة من الخريطة
  ======================================================================
  */
  void clearMap() {
    markers.clear();
    polylines.clear();
  }

  /*
  ======================================================================
  الدالة: buildPickupMarker

  الهدف:
  إنشاء marker خاص بنقطة التقاط.

  Input:
  - id: معرف marker
  - position: موقع marker
  - title: عنوان marker

  Output:
  - Marker جاهز للإضافة إلى الخريطة
  ======================================================================
  */
  Marker buildPickupMarker({
    required String id,
    required LatLng position,
    required String title,
  }) {
    return Marker(
      markerId: MarkerId(id),
      position: position,
      infoWindow: InfoWindow(
        title: title,
        snippet: 'نقطة التقاط',
      ),
      icon: BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueAzure,
      ),
    );
  }

  /*
  ======================================================================
  الدالة: buildDropoffMarker

  الهدف:
  إنشاء marker خاص بنقطة إنزال.

  Input:
  - id: معرف marker
  - position: موقع marker
  - title: عنوان marker

  Output:
  - Marker جاهز للإضافة إلى الخريطة
  ======================================================================
  */
  Marker buildDropoffMarker({
    required String id,
    required LatLng position,
    required String title,
  }) {
    return Marker(
      markerId: MarkerId(id),
      position: position,
      infoWindow: InfoWindow(
        title: title,
        snippet: 'نقطة إنزال',
      ),
      icon: BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueGreen,
      ),
    );
  }

  /*
  ======================================================================
  الدالة: buildBusMarker

  الهدف:
  إنشاء marker يمثل موقع الباص الحالي.

  Input:
  - position: موقع الباص الحالي

  Output:
  - Marker جاهز للإضافة إلى الخريطة
  ======================================================================
  */
  Marker buildBusMarker({
    required LatLng position,
  }) {
    return Marker(
      markerId: const MarkerId('bus'),
      position: position,
      infoWindow: const InfoWindow(
        title: 'موقع الباص',
      ),
      icon: BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueOrange,
      ),
    );
  }

  /*
  ======================================================================
  الدالة: buildRoutePolyline

  الهدف:
  إنشاء خط المسار الذي يربط النقاط ببعضها.

  ملاحظة:
  هذه الدالة لا تحسب الطريق بنفسها،
  بل تستقبل نقاطًا جاهزة تم استخراجها مسبقًا
  من Google Directions API أو أي مصدر آخر.

  Input:
  - points: قائمة النقاط التي سيمر بها الخط
  - polylineId: اسم معرف للخط حتى نميز بين عدة خطوط لاحقًا لو أردنا

  Output:
  - Polyline جاهز للإضافة إلى الخريطة
  ======================================================================
  */
  Polyline buildRoutePolyline({
    required List<LatLng> points,
    String polylineId = 'route_polyline',
  }) {
    return Polyline(
      polylineId: PolylineId(polylineId),
      color: const Color(0xFF2F3E4D),
      width: 5,
      points: points,
    );
  }
}