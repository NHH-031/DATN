import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

class GpsCoordinate {
  final double lat;
  final double lng;

  const GpsCoordinate({required this.lat, required this.lng});
}

class LocationService {
  static const MethodChannel _channel = MethodChannel('com.datn.foodpoc/location');

  static Future<GpsCoordinate> getCurrentLocation() async {
    if (kIsWeb) {
      throw Exception('Bản Web Demo dùng ghim kéo bản đồ hoặc chọn nhanh khu vực.');
    }
    final raw = await _channel.invokeMapMethod<String, dynamic>('getCurrentLocation');
    if (raw == null || raw['lat'] == null || raw['lng'] == null) {
      throw Exception('Không nhận được dữ liệu tọa độ từ thiết bị.');
    }
    return GpsCoordinate(
      lat: (raw['lat'] as num).toDouble(),
      lng: (raw['lng'] as num).toDouble(),
    );
  }
}
