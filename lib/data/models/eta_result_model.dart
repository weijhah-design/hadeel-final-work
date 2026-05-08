/*
========================================================
اسم الملف: eta_result_model.dart
المسار: lib/data

الهدف من الملف:
هذا الملف يمثل نموذج البيانات الناتجة من عملية حساب
الوقت المتوقع للوصول ETA.

هذا النموذج يجمع:
1- زمن القيادة من Google
2- زمن التوقف المتوقع
3- التصحيح التاريخي
4- وقت الوصول النهائي
========================================================
*/

class EtaResultModel {
  /// زمن القيادة من Google Directions API بالثواني
  final int driveSeconds;

  /// زمن التوقف المتوقع عند نقطة الصعود/النزول
  final int dwellSeconds;

  /// التصحيح التاريخي المبني على سلوك الراكب
  final int biasSeconds;

  /// وقت الوصول النهائي
  final DateTime eta;

  EtaResultModel({
    required this.driveSeconds,
    required this.dwellSeconds,
    required this.biasSeconds,
    required this.eta,
  });
}