import 'package:flutter/material.dart';

/// =============================================================
/// الملف: app_theme.dart
/// الطبقة: Presentation Layer / shared / widgets
///
/// الهدف:
/// توحيد ألوان وثيمات التطبيق في مكان واحد.
///
/// يحتوي على:
/// 1) AppColors      -> ألوان التطبيق العامة
/// 2) AppGradients   -> التدرجات العامة
/// 3) TripLiveColors -> ألوان خاصة بميزة الرحلة الحية للسائق
///
/// ملاحظة مهمة:
/// أبقينا TripLiveColors كـ class مستقلة داخل نفس الملف
/// حتى نجمع الثيم في مكان واحد بدون أي تعارض مع AppColors.
/// =============================================================

/// ألوان التطبيق الرئيسية العامة
/// ألوان التطبيق الرئيسية
class AppColors {
  AppColors._();

  // ── الخلفية الداكنة ──
  static const Color darkBg1 = Color(0xFF0B1520);
  static const Color darkBg2 = Color(0xFF0E2233);
  static const Color darkBg3 = Color(0xFF07121C);

  // ── تدرج الخلفية الداكنة ──
  static const List<Color> darkGradient = [darkBg1, darkBg2, darkBg3];

  // ── أزرار (داكنة كما في التصميم) ──
  static const Color btnStart = Color(0xFF1A2A3A);
  static const Color btnEnd = Color(0xFF0E1A26);
  static const List<Color> btnGradient = [btnStart, btnEnd];

  // ── أزرار زرقاء (للصلاحيات) ──
  static const Color btnBlueStart = Color(0xFF2D6AA3);
  static const Color btnBlueEnd = Color(0xFF1F4D78);

  // ── أبيض / بطاقات ──
  static const Color white = Colors.white;
  static const Color cardBg = Colors.white;
  static const Color fieldBg = Color(0xFFF3F6FA);
  static const Color divider = Color(0xFFE8ECF0);

  // ── نصوص ──
  static const Color textDark = Color(0xFF0E2233);
  static const Color textGrey = Color(0xFF6B7B8D);
  static const Color textHint = Color(0xFF9CA3AF);

  // ── تاب بار ──
  static const Color navActive = Color(0xFF0E2233);
  static const Color navInactive = Color(0xFF9CA3AF);

  // ── أخضر ──
  static const Color green = Color(0xFF4CAF50);
}

/// التدرجات المستخدمة
class AppGradients {
  AppGradients._();

  static const LinearGradient darkBackground = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: AppColors.darkGradient,
  );

  static const LinearGradient primaryButton = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: AppColors.btnGradient,
  );

  static const LinearGradient blueButton = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.btnBlueStart, AppColors.btnBlueEnd],
  );
}

/// =============================================================
/// ألوان خاصة بميزة الرحلة الحية للسائق
///
/// أبقيناها كـ class مستقلة داخل نفس الملف:
/// - لمنع تعارض الأسماء مع AppColors
/// - وللحفاظ على الوضوح الدلالي
/// - ولعدم كسر أي كود قديم يعتمد على TripLiveColors
/// =============================================================
class TripLiveColors {
  TripLiveColors._();

  // ── أساسية ─────────────────────────────────────────────────
  static const Color navy = Color(0xFF0F172A);
  static const Color navyMid = Color(0xFF1E3A5F);
  static const Color white = Color(0xFFFFFFFF);
  static const Color bg = Color(0xFFF8FAFC);
  static const Color dark = Color(0xFF0F172A); // نفس navy — للوضوح الدلالي

  // ── رمادي ──────────────────────────────────────────────────
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFF1F5F9);
  static const Color sub = Color(0xFF94A3B8);
  static const Color mid = Color(0xFF64748B);
  static const Color greyLine = Color(0xFFE2E8F0);
  static const Color greyDot = Color(0xFFCBD5E1);
  static const Color greyLight = Color(0xFF94A3B8);

  // ── أزرق ───────────────────────────────────────────────────
  static const Color blue = Color(0xFF2563EB);
  static const Color blueSoft = Color(0xFFEFF6FF);
  static const Color blueBg = Color(0xFFDBEAFE);
  static const Color blueBrd = Color(0xFFBFDBFE);

  // ── أخضر ───────────────────────────────────────────────────
  static const Color green = Color(0xFF16A34A);
  static const Color greenBg = Color(0xFFF0FDF4);
  static const Color greenBrd = Color(0xFFBBF7D0);

  // ── أحمر ───────────────────────────────────────────────────
  static const Color red = Color(0xFFDC2626);
  static const Color redBg = Color(0xFFFFF1F2);
  static const Color redBrd = Color(0xFFFFCDD2);

  // ── برتقالي ────────────────────────────────────────────────
  static const Color orange = Color(0xFFEA580C);
  static const Color orangeBg = Color(0xFFFFF7ED);
  static const Color orangeBrd = Color(0xFFFED7AA);

  // ── نجمة / تقييم ───────────────────────────────────────────
  static const Color star = Color(0xFFF59E0B);
}
