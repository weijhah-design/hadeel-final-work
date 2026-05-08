// =============================================================
// نفس التعليقات الأصلية بدون تغيير
// =============================================================

import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';import 'trip_live_primary_button.dart';

class TripLivePassengerCard extends StatelessWidget {
  final dynamic stop;
  final bool isArrived;

  // ── Animation ───────────────────────────────────────────────
  final Animation<double> slideAnimation;
  final Animation<double> fadeAnimation;
  final AnimationController cardAnimCtrl;

  // ── بيانات العرض ────────────────────────────────────────────
  final String passengerName;
  final String passengerInitial;
  final String stopLabel;

  // 🆕 unread messages
  final bool hasUnreadMessage;
  final int unreadCount;

  // ── Callbacks ───────────────────────────────────────────────
  final VoidCallback onCall;
  final VoidCallback onChat;
  final VoidCallback onArrived;
  final VoidCallback onBoarded;
  final VoidCallback onNoShow;

  const TripLivePassengerCard({
    super.key,
    required this.stop,
    required this.isArrived,
    required this.slideAnimation,
    required this.fadeAnimation,
    required this.cardAnimCtrl,
    required this.passengerName,
    required this.passengerInitial,
    required this.stopLabel,

    // 🆕 جديد
    this.hasUnreadMessage = false,
    this.unreadCount = 0,

    required this.onCall,
    required this.onChat,
    required this.onArrived,
    required this.onBoarded,
    required this.onNoShow,
  });

  @override
  Widget build(BuildContext context) {
    final score = (stop.score is num) ? (stop.score as num).toDouble() : 0.0;

    return AnimatedBuilder(
      animation: cardAnimCtrl,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, slideAnimation.value),
        child: Opacity(opacity: fadeAnimation.value, child: child),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: TripLiveColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isArrived
                ? TripLiveColors.orange.withOpacity(0.4)
                : TripLiveColors.border,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: isArrived
                  ? TripLiveColors.orange.withOpacity(0.08)
                  : const Color(0x0A000000),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Avatar
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: TripLiveColors.navy,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    passengerInitial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                    ),
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        passengerName,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 16,
          color: TripLiveColors.dark,
        ),
      ),
      const SizedBox(height: 3),

      // يستخدم أثناء التطوير لرؤية درجة الترتيب في كرت الراكب عند السائق
      // Text(
      //   'DVRP ${score.toStringAsFixed(2)}',
      //   style: const TextStyle(
      //     color: TripLiveColors.sub,
      //     fontSize: 11,
      //     fontWeight: FontWeight.w500,
      //   ),
      // ),
    ],
  ),
),

                // ===============================
                // 🔥 زر الشات + النقطة الحمراء
                // ===============================
                Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _CircleActionBtn(
                          icon: Icons.chat_bubble_outline_rounded,
                          bgColor: const Color(0xFFE3F2FD),
                          iconColor: TripLiveColors.navy,
                          onTap: onChat,
                        ),

                        // 🔴 Badge
                        if (hasUnreadMessage)
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              child: Center(
                                child: Text(
                                  unreadCount > 9
                                      ? '9+'
                                      : unreadCount.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(width: 8),

                    _CircleActionBtn(
                      icon: Icons.phone_rounded,
                      bgColor: TripLiveColors.greenBg,
                      iconColor: TripLiveColors.green,
                      onTap: onCall,
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 14),

            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: TripLiveColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: TripLiveColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 13,
                    color: TripLiveColors.navy,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      stopLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        color: TripLiveColors.navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: stop.stopType == 'pickup'
                          ? TripLiveColors.navy
                          : TripLiveColors.green,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      stop.stopType == 'pickup' ? 'التقاط' : 'إنزال',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    if (!isArrived) {
      return TripLivePrimaryButton(
        label: 'تم الوصول للمحطة',
        color: TripLiveColors.navy,
        shadowColor: const Color(0x400F172A),
        onTap: onArrived,
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: TripLiveColors.navy,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.location_on_rounded,
                color: Color(0xFF7DD3FC),
                size: 14,
              ),
              SizedBox(width: 8),
              Text(
                'أنت في الموقع — هل حضر الراكب؟',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: onNoShow,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: TripLiveColors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.close_rounded,
                          color: Colors.white, size: 18),
                      SizedBox(width: 6),
                      Text(
                        'لم يصعد',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: onBoarded,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: TripLiveColors.green,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_rounded,
                          color: Colors.white, size: 18),
                      SizedBox(width: 6),
                      Text(
                        'صعد',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// نفس الزر بدون تغيير
class _CircleActionBtn extends StatelessWidget {
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _CircleActionBtn({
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
        child: Icon(icon, color: iconColor, size: 20),
      ),
    );
  }
}