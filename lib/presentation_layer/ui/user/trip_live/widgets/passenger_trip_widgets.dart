
import 'package:flutter/material.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

// ======================================================================
// 1. PassengerDriverCard
//
// الهدف:
// عرض بيانات السائق + أزرار الدردشة والاتصال
//
// لماذا passenger-specific؟
// بطاقة السائق من منظور الراكب مختلفة عن منظور السائق:
// - الراكب يرى: اسم السائق + تقييمه + زر chat + زر call
// - السائق يرى: قائمة ركاب + أزرار إجراءات (صعود/غياب/...)
// ======================================================================
class PassengerDriverCard extends StatelessWidget {
  final String driverName;
  final double rating;
  final bool canChat;
  // ══════════════════════════════════════════════════════════════════════
  // [إضافة] hasUnreadMessage + unreadCount — badge الشات
  //
  // hasUnreadMessage → يُظهر الـ badge
  // unreadCount      → العدد داخل الـ badge (مثل أيقونة الإشعارات)
  // اختياريان بـ default=false/0
  // ══════════════════════════════════════════════════════════════════════
  final bool hasUnreadMessage;
  final int  unreadCount;
  final VoidCallback onChatTap;
  final VoidCallback onCallTap;

  const PassengerDriverCard({
    super.key,
    required this.driverName,
    required this.rating,
    required this.canChat,
    this.hasUnreadMessage = false,
    this.unreadCount      = 0,
    required this.onChatTap,
    required this.onCallTap,
  });

  @override
  Widget build(BuildContext context) {
    // الحرف الأول من اسم السائق للأفاتار
    final initial = driverName.isNotEmpty ? driverName[0] : 'س';
    // ألوان زر الدردشة — تُستخدم فقط عند canChat = true
    const Color chatBg   = Color(0xFFE3F2FD);
    const Color chatIcon = AppColors.textDark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // ── الأفاتار ──────────────────────────────────────────────
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppColors.textDark,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),

          const SizedBox(width: 12),

          // ── الاسم + التقييم ───────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  driverName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                    const SizedBox(width: 3),
                    Text(
                      rating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── زر الدردشة ──────────────────────────────────────────
          // يظهر فقط عندما السائق متجه للراكب (canChat = true)
          // عند canChat = false لا يظهر إطلاقاً (بدون disabled state)
          if (canChat) ...[
            // ══════════════════════════════════════════════════════
            // [إضافة] Stack لعرض النقطة الحمراء فوق أيقونة الشات
            // ══════════════════════════════════════════════════════
            Stack(
              clipBehavior: Clip.none,
              children: [
                ActionCircleButton(
                  icon     : Icons.chat_bubble_outline_rounded,
                  bgColor  : chatBg,
                  iconColor: chatIcon,
                  onTap    : onChatTap,
                ),
                if (hasUnreadMessage)
                  Positioned(
                    top : -2,
                    left: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      constraints: const BoxConstraints(
                        minWidth: 16, minHeight: 16,
                      ),
                      decoration: BoxDecoration(
                        color : const Color(0xFFEF4444),
                        shape : BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        unreadCount > 9 ? '9+' : '$unreadCount',
                        style: const TextStyle(
                          color     : Colors.white,
                          fontSize  : 9,
                          fontWeight: FontWeight.w800,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
          ],

          // ── زر الاتصال ────────────────────────────────────────────
          ActionCircleButton(
            icon: Icons.phone_rounded,
            bgColor: const Color(0xFFE8F5E9),
            iconColor: const Color(0xFF16A34A),
            onTap: onCallTap,
          ),
        ],
      ),
    );
  }
}

// ======================================================================
// 2. PassengerStatusBanner
//
// الهدف:
// شريط يعرض رسالة الحالة الحالية للراكب
// اللون يتغير بناءً على isActive (السائق في الطريق أم لا)
// ======================================================================
class PassengerStatusBanner extends StatelessWidget {
  final String message;
  final bool isActive; // true = السائق في الطريق للراكب

  const PassengerStatusBanner({
    super.key,
    required this.message,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(20),
        color: isActive ? const Color(0xFFF0FDF4) : Colors.white,
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: isActive ? const Color(0xFF16A34A) : AppColors.textDark,
        ),
      ),
    );
  }
}

// ======================================================================
// 3. PassengerCancelButton
//
// الهدف:
// زر إلغاء الحجز مع دعم حالة التحميل (spinner)
// ======================================================================
class PassengerCancelButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback? onTap; // null = معطّل

  const PassengerCancelButton({
    super.key,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFC62828),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Text(
                'إلغاء الحجز',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}

// ======================================================================
// 4. PassengerCancelledBanner
//
// الهدف:
// بانر أحمر يظهر عند إلغاء الحجز بدل زر الإلغاء
// ======================================================================
class PassengerCancelledBanner extends StatelessWidget {
  const PassengerCancelledBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cancel_rounded, color: Color(0xFFC62828), size: 18),
          SizedBox(width: 8),
          Text(
            'تم إلغاء الحجز',
            style: TextStyle(
              color: Color(0xFFC62828),
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================================
// 5. PassengerRatingButton
//
// الهدف:
// زر تقييم الرحلة — يظهر فقط بعد اكتمال الرحلة
// ======================================================================
class PassengerRatingButton extends StatelessWidget {
  final VoidCallback onTap;

  const PassengerRatingButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      child: const Text(
        'تقييم الرحلة',
        style: TextStyle(
          color: AppColors.textDark,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}

// ======================================================================
// 9. CircleIconButton
//
// الهدف:
// زر دائري أبيض مع ظل — يُستخدم في الشريط العلوي
//
// ملاحظة مشاركة:
// لو كان هناك widget مشابه في driver side (مثل trip_live_top_nav)
// يمكن نقل هذا الـ widget لـ shared/widgets وحذف النسختين.
// ======================================================================
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        child: Icon(icon, color: AppColors.textDark, size: 20),
      ),
    );
  }
}

// ======================================================================
// 10. ActionCircleButton
//
// الهدف:
// زر دائري ملوّن (للدردشة والاتصال)
//
// ملاحظة مشاركة:
// نفس فكرة _ActionCircle في النسخة القديمة.
// لو كان في driver side widget مشابه → ينقل لـ shared/widgets.
// ======================================================================
class ActionCircleButton extends StatelessWidget {
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  const ActionCircleButton({
    super.key,
    required this.icon,
    required this.bgColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }
}

// ======================================================================
// 11. TripTimelineWidget
//
// الهدف:
// شريط التقدم المرئي للرحلة (5 نقاط + 4 خطوط)
//
// لماذا passenger-specific؟
// خطوات timeline الراكب مختلفة عن السائق.
// السائق لا يحتاج timeline — يرى قائمة ركاب وأزرار.
// ======================================================================
class TripTimelineWidget extends StatelessWidget {
  /// رقم الخطوة الحالية (0 → 6) من UserTripViewHelper.currentStepIndex
  final int currentStepIndex;

  const TripTimelineWidget({super.key, required this.currentStepIndex});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _dot(currentStepIndex >= 1),
        _line(currentStepIndex >= 2),
        _dot(currentStepIndex >= 2),
        _line(currentStepIndex >= 3),
        _dot(currentStepIndex >= 3),
        _line(currentStepIndex >= 5),
        _dot(currentStepIndex >= 5),
        _line(currentStepIndex >= 6),
        _dot(currentStepIndex >= 6),
      ],
    );
  }

  Widget _dot(bool active) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: active ? AppColors.textDark : const Color(0xFFE0E0E0),
        shape: BoxShape.circle,
        border: active ? Border.all(color: Colors.white, width: 2) : null,
        boxShadow: active
            ? [const BoxShadow(color: Colors.black12, blurRadius: 4)]
            : null,
      ),
    );
  }

  Widget _line(bool active) {
    return Expanded(
      child: Container(
        height: 2,
        color: active ? AppColors.textDark : const Color(0xFFE0E0E0),
      ),
    );
  }
}

// ======================================================================
// 12. MapDimOverlay
//
// الهدف:
// طبقة التعتيم فوق الخريطة مع بطاقة رسالة مركزية
// ======================================================================
class MapDimOverlay extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  /// إذا true → خلفية سوداء شفافة (إلغاء / انتهاء الرحلة)
  /// إذا false → بدون تعتيم — نص فوق الخريطة مباشرة (انتظار السائق)
  final bool dimBackground;

  const MapDimOverlay({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    this.dimBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    // ── محتوى البطاقة / النص ─────────────────────────────────────────
    final content = dimBackground
        // حالة الإلغاء أو انتهاء الرحلة — بطاقة بيضاء فوق تعتيم
        ? Container(
            margin : const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              color        : Colors.white.withValues(alpha: 0.94),
              borderRadius : BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: iconColor, size: 46),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize  : 18,
                    fontWeight: FontWeight.w800,
                    color     : Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize  : 15,
                    fontWeight: FontWeight.w500,
                    color     : AppColors.textDark,
                    height    : 1.5,
                  ),
                ),
              ],
            ),
          )
        // حالة الانتظار — نص شفاف فوق الخريطة مباشرة بدون تعتيم
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // أيقونة داخل دائرة بيضاء شفافة
                Container(
                  width : 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color : Colors.white.withValues(alpha: 0.85),
                    shape : BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color     : Colors.black.withValues(alpha: 0.10),
                        blurRadius: 16,
                        offset    : const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: iconColor, size: 34),
                ),
                const SizedBox(height: 18),
                // نص على خلفية شفافة مقروءة
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color        : Colors.white.withValues(alpha: 0.82),
                    borderRadius : BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color     : Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset    : const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize  : 16,
                          fontWeight: FontWeight.w800,
                          color     : Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize  : 13,
                          fontWeight: FontWeight.w500,
                          color     : const Color(0xFF0F172A).withValues(alpha: 0.65),
                          height    : 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );

    return dimBackground
        ? Container(
            color: Colors.black.withValues(alpha: 0.48),
            child: Center(child: content),
          )
        : Center(child: content);
  }
}