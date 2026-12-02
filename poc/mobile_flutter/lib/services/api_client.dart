import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/poc_models.dart';

class ApiClient {
  // On Web, empty string uses same-origin relative URLs (/api/v1/...).
  // On Android Emulator, 10.0.2.2 maps to host localhost.
  // Override via --dart-define=API_BASE_URL=https://your-server.com or in-app settings.
  String baseUrl;

  ApiClient({
    String? initialBaseUrl,
  }) : baseUrl = initialBaseUrl ?? _resolveDefaultBaseUrl();

  static String _resolveDefaultBaseUrl() {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    return kIsWeb ? '' : 'http://10.0.2.2:8000';
  }

  Uri _uri(String path, [Map<String, String>? queryParameters]) {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    if (cleanBase.isEmpty) {
      return Uri(path: path, queryParameters: queryParameters);
    }
    return Uri.parse('$cleanBase$path').replace(queryParameters: queryParameters);
  }

  Future<UserProfile> createOnboarding({
    required String name,
    required List<String> preferredFlavors,
    required List<String> allergies,
    required int budgetAvg,
  }) async {
    final res = await http
        .post(
          _uri('/api/v1/users/onboarding'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'name': name,
            'preferred_flavors': preferredFlavors,
            'allergies': allergies,
            'budget_avg': budgetAvg,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Onboarding lỗi (${res.statusCode}): ${res.body}');
    }
    return UserProfile.fromJson(
        jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
  }

  Future<List<Restaurant>> fetchNearbyRestaurants({
    required double lat,
    required double lng,
    double maxDistanceKm = 10.0,
  }) async {
    final res = await http
        .get(
          _uri('/api/v1/restaurants', {
            'lat': lat.toString(),
            'lng': lng.toString(),
            'max_distance_km': maxDistanceKm.toString(),
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Tải danh sách quán lỗi (${res.statusCode})');
    }
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
    return list
        .map((e) => Restaurant.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<RecommendationResponse> fetchRecommendations({
    required String userId,
    required String mealTime,
    required String weather,
    required double lat,
    required double lng,
    double maxDistanceKm = 5.0,
    int topK = 15,
    String search = '',
  }) async {
    final res = await http
        .get(
          _uri('/api/v1/recommendations', {
            'user_id': userId,
            'meal_time': mealTime,
            'weather': weather,
            'lat': lat.toString(),
            'lng': lng.toString(),
            'max_distance_km': maxDistanceKm.toString(),
            'top_k': topK.toString(),
            if (search.trim().isNotEmpty) 'search': search.trim(),
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Tải gợi ý lỗi (${res.statusCode}): ${res.body}');
    }
    return RecommendationResponse.fromJson(
        jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
  }

  /// Free OpenStreetMap Nominatim geocoding for address search in PoC.
  Future<({String displayName, double lat, double lng})?> searchAddress(
      String query) async {
    final q = query.trim();
    if (q.isEmpty) return null;
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': '$q, Ho Chi Minh City, Vietnam',
        'format': 'json',
        'limit': '1',
      });
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'FoodSmartPoc/0.1 (DATN student project)'},
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
      if (list.isEmpty) return null;
      final first = list.first as Map<String, dynamic>;
      return (
        displayName: (first['display_name'] as String?) ?? q,
        lat: double.parse(first['lat'] as String),
        lng: double.parse(first['lon'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> logInteraction({
    required String userId,
    required String itemId,
    required String eventType,
    required String mealTime,
    required String weather,
  }) async {
    try {
      await http
          .post(
            _uri('/api/v1/interactions'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'user_id': userId,
              'item_id': itemId,
              'event_type': eventType,
              'context_meal_time': mealTime,
              'context_weather': weather,
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Non-blocking telemetry in PoC
    }
  }

  Future<OrderResponse> createOrder({
    required String userId,
    required List<CartLine> lines,
    required String mealTime,
    required String weather,
    String note = '',
  }) async {
    final res = await http
        .post(
          _uri('/api/v1/orders'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'user_id': userId,
            'items': lines
                .map((l) => {'item_id': l.item.id, 'quantity': l.quantity})
                .toList(),
            'context_meal_time': mealTime,
            'context_weather': weather,
            'note': note,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Đặt đơn lỗi (${res.statusCode}): ${res.body}');
    }
    return OrderResponse.fromJson(
        jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
  }

  Future<List<OrderResponse>> fetchOrders(String userId) async {
    final res = await http
        .get(_uri('/api/v1/orders', {'user_id': userId}))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Tải lịch sử đơn lỗi (${res.statusCode})');
    }
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
    return list
        .map((e) => OrderResponse.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
