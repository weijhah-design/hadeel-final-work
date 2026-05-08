/*
======================================================================
اسم الملف: live_trip_shared_widgets.dart

المسار:
lib/presentation_layer/shared/widgets/live_trip_shared_widgets.dart

الطبقة:
Presentation Layer / Shared / Widgets

الهدف:
توحيد العناصر البصرية المشتركة بين صفحة السائق وصفحة الراكب.
التصميم من جانب الراكب — أبيض شفاف + كحلي + backdropFilter.

يحتوي على:
1. LiveTripTopNav    — شريط التنقل العلوي (يستبدل TripLiveTopNav + LiveMapTopNav)
2. LiveTripEtaPill   — chip الـ ETA (يستبدل TripLiveEtaPill + EtaPill)
3. LiveTripDragHandle — مؤشر السحب (يستبدل الكود inline عند السائق)

الاستخدام من السائق:
  LiveTripTopNav(
    title   : widget.tripName,
    subtitle: _ctrl.phase == 'pickup' ? 'مرحلة الالتقاط' : 'مرحلة الإنزال',
    onBack  : () => Navigator.of(context).pop(),
  )
  LiveTripEtaPill(
    etaText : _ctrl.currentEtaText,
    stopName: stopName,
    isBusy  : _isBusy,
  )

الاستخدام من الراكب:
  LiveTripTopNav(
    title : 'تتبع الرحلة',
    onBack: () => Navigator.pop(context),
  )
  LiveTripEtaPill(etaText: ctrl.displayedEtaText)
  const LiveTripDragHandle()
======================================================================
*/

import 'dart:ui';

import 'package:flutter/material.dart';

// ── ألوان الملف ──────────────────────────────────────────────────────
// تصميم الراكب: أبيض شفاف فوق الخريطة، كحلي للنصوص
const Color _navy   = Color(0xFF0F172A);
const Color _sub    = Color(0xFF94A3B8);
const Color _border = Color(0xFFE2E8F0);
const Color _blue   = Color(0xFF2563EB);
const Color _blueBg = Color(0xFFE3F2FD);

// ======================================================================
// 1. LiveTripTopNav
//
// شريط التنقل العلوي الموحد.
//
// يستبدل:
//   - TripLiveTopNav  (السائق) — كان كحلي صلب
//   - LiveMapTopNav   (الراكب) — كان أبيض شفاف + backdropFilter
//
// التصميم الموحد: أبيض شفاف + backdropFilter من تصميم الراكب
// يمتزج مع الخريطة بشكل أنيق في الحالتين
//
// الفرق:
//   السائق يمرر subtitle (مرحلة الالتقاط / مرحلة الإنزال)
//   الراكب لا يمرر subtitle
// ======================================================================
class LiveTripTopNav extends StatelessWidget {
  /// العنوان الرئيسي
  final String title;

  /// نص ثانوي اختياري — يُستخدم عند السائق لعرض المرحلة
  final String? subtitle;

  final VoidCallback onBack;

  const LiveTripTopNav({
    super.key,
    required this.title,
    required this.onBack,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final double topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top  : 0,
      left : 0,
      right: 0,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: EdgeInsets.fromLTRB(16, topPadding + 10, 16, 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.80),
              border: Border(
                bottom: BorderSide(
                  color: Colors.black.withValues(alpha: 0.06),
                  width: 0.5,
                ),
              ),
            ),
            child: Row(
              children: [

                // ── زر الرجوع ──────────────────────────────────
                GestureDetector(
                  onTap: onBack,
                  child: Container(
                    width : 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color : Colors.white.withValues(alpha: 0.85),
                      shape : BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color     : Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset    : const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: _navy,
                      size : 16,
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // ── العنوان + subtitle اختياري ─────────────────
                Expanded(
                  child: subtitle != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color     : _navy,
                                fontWeight: FontWeight.w800,
                                fontSize  : 16,
                                letterSpacing: -0.3,
                              ),
                              maxLines : 1,
                              overflow : TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical  : 2,
                              ),
                              decoration: BoxDecoration(
                                color       : _navy.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '● $subtitle',
                                style: const TextStyle(
                                  color     : _navy,
                                  fontSize  : 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Text(
                          title,
                          style: const TextStyle(
                            fontSize  : 17,
                            fontWeight: FontWeight.w700,
                            color     : _navy,
                          ),
                          textAlign: TextAlign.center,
                        ),
                ),

                // ── spacer لمحاذاة العنوان المنفرد ───────────────
                if (subtitle == null)
                  const SizedBox(width: 40, height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ======================================================================
// 2. LiveTripEtaPill
//
// Chip الـ ETA الموحد.
//
// يستبدل:
//   - TripLiveEtaPill (السائق) — كان يعرض etaText + stopName + isBusy
//   - EtaPill         (الراكب) — كان يعرض etaText فقط
//
// التصميم من الراكب: خلفية زرقاء فاتحة + نص كحلي
// مع إضافة stopName و isBusy كـ optional عند السائق
// ======================================================================
class LiveTripEtaPill extends StatelessWidget {
  /// النص الرئيسي للـ ETA (مثل "حوالي ٨ دقائق")
  final String etaText;

  /// اسم المحطة — يظهر عند السائق فقط
  final String? stopName;

  /// مؤشر التحميل — يظهر عند حساب ETA عند السائق
  final bool isBusy;

  const LiveTripEtaPill({
    super.key,
    required this.etaText,
    this.stopName,
    this.isBusy = false,
  });

  bool get _hasEta => etaText != '--' && etaText.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    // لو لا يوجد stopName → تصميم الراكب البسيط
    if (stopName == null) return _buildSimplePill();

    // لو يوجد stopName → تصميم السائق الموسع
    return _buildExtendedPill();
  }

  // ── تصميم الراكب: chip بسيط ──────────────────────────────────────
  Widget _buildSimplePill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color       : _blueBg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color     : Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset    : const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        'الوقت: $etaText',
        style: const TextStyle(
          fontSize  : 13,
          fontWeight: FontWeight.bold,
          color     : _navy,
        ),
      ),
    );
  }

  // ── تصميم السائق: pill موسع مع stopName ──────────────────────────
  Widget _buildExtendedPill() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color       : Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color     : Colors.black.withValues(alpha: 0.12),
              blurRadius: 10,
              offset    : const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [

            // أيقونة الوقت
            const Icon(Icons.schedule_rounded, size: 13, color: _blue),

            const SizedBox(width: 6),

            // نص ETA
            Text(
              _hasEta ? etaText : '--',
              style: TextStyle(
                color     : _hasEta ? _navy : _sub,
                fontSize  : 14,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),

            // فاصل
            Container(
              width : 1,
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color : _border,
            ),

            // اسم المحطة
            Flexible(
              child: Text(
                stopName!,
                style: const TextStyle(
                  color     : _sub,
                  fontSize  : 11,
                  fontWeight: FontWeight.w500,
                ),
                maxLines : 1,
                overflow : TextOverflow.ellipsis,
              ),
            ),

            // مؤشر التحميل
            if (isBusy) ...[
              const SizedBox(width: 8),
              SizedBox(
                width : 10,
                height: 10,
                child : CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color      : _sub,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// 3. LiveTripDragHandle
//
// مؤشر السحب الموحد للـ DraggableScrollableSheet.
// متطابق بين الطرفين — كان inline عند السائق.
// ======================================================================
class LiveTripDragHandle extends StatelessWidget {
  const LiveTripDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width : 40,
        height: 4,
        margin: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color       : Colors.grey[300],
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}