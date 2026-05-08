import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

/// خدمة جوجل للخرائط (Google Places): مسؤولة عن جلب اقتراحات العناوين وتفاصيل المواقع.
class GooglePlacesService {
  // مفتاح برمجة تطبيقات جوجل (API Key) المستخرج من إعدادات المشروع
  static const String _apiKey = 'AIzaSyCXvzam-OB4ENQqJvlyHBiLSB3JeXclHcs';
  static const String _baseUrl = 'https://maps.googleapis.com/maps/api/place';

  /// جلب اقتراحات العناوين (Autocomplete) بناءً على ما يكتبه المستخدم، محصوراً في السعودية.
  static Future<List<Map<String, dynamic>>> getSuggestions(String query) async {
    if (query.isEmpty) return [];

    // بناء الرابط مع بارامترات البحث (اللغة العربية، الدولة: السعودية، مفتاح البرمجة)
    final url = Uri.parse(
      '$_baseUrl/autocomplete/json'
      '?input=${Uri.encodeComponent(query)}'
      '&components=country:sa'
      '&language=ar'
      '&key=$_apiKey'
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK') {
          // إرجاع قائمة التوقعات (predictions)
          return List<Map<String, dynamic>>.from(data['predictions']);
        } else {
          debugPrint('Places API Error: ${data['status']}');
        }
      }
    } catch (e) {
      debugPrint('Error fetching suggestions: $e');
    }
    return [];
  }

  /// جلب تفاصيل موقع محدد (إحداثيات، مدينة، حي) باستخدام معرف المكان (placeId).
  static Future<Map<String, dynamic>?> getPlaceDetails(String placeId) async {
    // بناء رابط تفاصيل المكان لطلب الإحداثيات ومكونات العنوان
    final url = Uri.parse(
      '$_baseUrl/details/json'
      '?place_id=$placeId'
      '&fields=address_component,geometry'
      '&language=ar'
      '&key=$_apiKey'
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK') {
          final result = data['result'];
          
          // استخراج خطوط الطول والعرض
          double lat = result['geometry']['location']['lat'];
          double lng = result['geometry']['location']['lng'];
          
          String city = '';
          String district = '';
          
          // تحليل مكونات العنوان لاستخراج المدينة والحي بشكل دقيق
          final components = result['address_components'] as List;
          for (var component in components) {
            final types = List<String>.from(component['types']);
            
            // استخراج الحي (District) - غالباً ما يكون sublocality أو neighborhood
            if (types.contains('sublocality') || types.contains('neighborhood') || types.contains('sublocality_level_1')) {
              district = component['long_name'];
            }
            
            // استخراج المدينة (City) - locality أو administrative_area_level_2
            if (types.contains('locality') || types.contains('administrative_area_level_2')) {
              city = component['long_name'];
            }
          }
          
          return {
            'lat': lat,
            'lng': lng,
            'city': city.isNotEmpty ? city : 'غير محدد',
            'district': district.isNotEmpty ? district : 'غير محدد',
          };
        }
      }
    } catch (e) {
      debugPrint('Error fetching place details: $e');
    }
    return null;
  }
}
