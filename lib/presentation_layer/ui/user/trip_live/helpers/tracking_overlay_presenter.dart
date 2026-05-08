/*
======================================================================
اسم الملف: tracking_overlay_presenter.dart

المسار المقترح:
lib/presentation_layer/ui/user/trip_live/helpers/tracking_overlay_presenter.dart

الطبقة:
Presentation Layer / User / Trip Live / Helpers

الهدف:
عزل منطق حساب حالة التعتيم (overlay) في pure static functions.
======================================================================
*/

import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/ui/user/controllers/user_live_trip_controller.dart';
import 'package:flutter_weijhah_app/presentation_layer/ui/user/trip_live/helpers/map_display_state.dart';

class TrackingOverlayData {
  final bool show;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final bool dimBackground;

  const TrackingOverlayData({
    required this.show,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    this.dimBackground = true,
  });

  static const TrackingOverlayData hidden = TrackingOverlayData(
    show: false,
    icon: Icons.location_on_rounded,
    iconColor: Color(0xFF0F172A),
    title: '',
    description: '',
  );
}

abstract final class TrackingOverlayPresenter {
  static TrackingOverlayData resolve(UserLiveTripController ctrl) {
    final mapState = MapDisplayResolver.resolve(ctrl);

    if (!MapDisplayResolver.showOverlay(mapState)) {
      return TrackingOverlayData.hidden;
    }

    if (ctrl.isBookingCancelled) {
      return const TrackingOverlayData(
        show: true,
        icon: Icons.cancel_rounded,
        iconColor: Color(0xFFDC2626),
        title: 'تم إلغاء الحجز',
        description: 'تم إلغاء هذا الحجز، لذلك تم إيقاف التتبع الحي لهذه الرحلة.',
      );
    }

    return TrackingOverlayData(
      show: true,
      icon: Icons.location_off_rounded,
      iconColor: const Color(0xFF0F172A),
      title: 'التتبع غير متاح حالياً',
      description: ctrl.mapMessage,
      dimBackground: false,
    );
  }
}