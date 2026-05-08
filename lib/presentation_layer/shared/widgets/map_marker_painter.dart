/*
======================================================================
اسم الملف: map_marker_painter.dart

الطبقة: Presentation Layer / Driver / Trip Live / Helpers

الهدف:
رسم أيقونات الخريطة المخصصة باستخدام Canvas:
- أيقونة الباص الكحلي للسائق
- أيقونة نقطة المحطة (الحالية / العادية)

مهم:
هذا الملف لا يحتوي على أي state أو منطق تشغيلي.
كل الدوال هنا هي static utilities خالصة.
======================================================================
*/

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart'
    show
        BlurStyle,
        Canvas,
        Color,
        Colors,
        MaskFilter,
        Offset,
        Paint,
        PaintingStyle,
        Radius,
        RRect,
        Rect;

/*
======================================================================
الدالة: createBusMarkerBytes

الهدف:
رسم أيقونة الباص الكحلي التي تظهر على الخريطة لتمثيل موقع السائق.
======================================================================
*/
Future<Uint8List> createBusMarkerBytes() async {
  const int w = 120;
  const int h = 80;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
  );

  final double cx = w / 2;
  final double cy = h / 2;
  const Color navy = Color(0xFF0F172A);

  // ظل الباص
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + 4), width: 100, height: 56),
      const Radius.circular(14),
    ),
    Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
  );

  // جسم الباص
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: 96, height: 52),
      const Radius.circular(12),
    ),
    Paint()..color = navy,
  );

  // شريط السقف
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - 44, cy - 26, 88, 18),
      const Radius.circular(12),
    ),
    Paint()..color = const Color(0xFF1E293B),
  );

  // نوافذ الباص (4 نوافذ)
  for (int i = 0; i < 4; i++) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 42 + (i * 22), cy - 23, 16, 12),
        const Radius.circular(3),
      ),
      Paint()..color = const ui.Color.fromARGB(255, 172, 185, 215),
    );
  }

  // شريط الباب الأوسط
  canvas.drawRect(
    Rect.fromLTWH(cx - 44, cy - 4, 88, 2),
    Paint()..color = const Color(0xFF1E293B),
  );

  // الباب الأمامي
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(cx + 22, cy - 2, 18, 20),
      const Radius.circular(3),
    ),
    Paint()..color = const Color(0xFF1E293B),
  );

  // العجلات
  for (final ex in [cx - 24.0, cx + 24.0]) {
    // حافة العجلة الخارجية
    canvas.drawCircle(
      Offset(ex, cy + 26),
      10,
      Paint()..color = const Color(0xFF1E293B),
    );
    // الجزء الرمادي
    canvas.drawCircle(
      Offset(ex, cy + 26),
      5,
      Paint()..color = const Color(0xFF64748B),
    );
    // المركز
    canvas.drawCircle(
      Offset(ex, cy + 26),
      2,
      Paint()..color = navy,
    );
  }

  // الضوء الأمامي الأصفر
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(cx + 38, cy - 8, 6, 10),
      const Radius.circular(2),
    ),
    Paint()..color = const Color(0xFFFEF08A),
  );

  // الضوء الخلفي الأحمر
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - 44, cy - 8, 6, 10),
      const Radius.circular(2),
    ),
    Paint()..color = const Color(0xFFFC8181),
  );

  final img = await recorder.endRecording().toImage(w, h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/*
======================================================================
الدالة: createStopDotBytes

الهدف:
رسم أيقونة نقطة المحطة على الخريطة.

المعاملات:
- isCurrent: هل هذه المحطة هي الهدف الحالي للسائق؟
- isDropoff: هل هذه محطة إنزال؟ (محجوز للاستخدام المستقبلي)
======================================================================
*/
Future<Uint8List> createStopDotBytes({
  required bool isCurrent,
  required bool isDropoff,
}) async {
  const int size = 80;
  final double cx = size / 2;
  final double cy = size / 2;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  if (isCurrent) {
    // ظل خارجي
    canvas.drawCircle(
      Offset(cx, cy),
      28,
      Paint()
        ..color = const Color(0x330F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // دائرة بيضاء خارجية
    canvas.drawCircle(
      Offset(cx, cy),
      22,
      Paint()..color = Colors.white,
    );

    // دائرة كحلية داخلية
    canvas.drawCircle(
      Offset(cx, cy),
      16,
      Paint()..color = const Color(0xFF0F172A),
    );

    // نقطة بيضاء مركزية
    canvas.drawCircle(
      Offset(cx, cy),
      6,
      Paint()..color = Colors.white,
    );
  } else {
    // ظل خفيف
    canvas.drawCircle(
      Offset(cx, cy + 2),
      14,
      Paint()
        ..color = const Color(0x220F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // دائرة بيضاء
    canvas.drawCircle(
      Offset(cx, cy),
      13,
      Paint()..color = Colors.white,
    );

    // حافة كحلية
    canvas.drawCircle(
      Offset(cx, cy),
      13,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // نقطة مركزية صغيرة
    canvas.drawCircle(
      Offset(cx, cy),
      5,
      Paint()..color = const Color(0xFF0F172A),
    );
  }

  final img = await recorder.endRecording().toImage(size, size);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}