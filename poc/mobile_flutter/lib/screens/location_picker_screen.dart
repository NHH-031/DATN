import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/poc_models.dart';
import '../services/api_client.dart';
import '../services/location_service.dart';

class LocationPickerScreen extends StatefulWidget {
  final ApiClient apiClient;
  final DeliveryLocation initialLocation;
  final void Function(DeliveryLocation location) onConfirmed;
  final bool isEditingFromHome;

  const LocationPickerScreen({
    super.key,
    required this.apiClient,
    required this.initialLocation,
    required this.onConfirmed,
    this.isEditingFromHome = false,
  });

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  late LatLng _selectedCenter;
  late String _addressLabel;
  late double _maxDistanceKm;

  List<Restaurant> _nearbyRestaurants = [];
  bool _isSearching = false;
  bool _isFetchingGps = false;
  Timer? _debounce;

  static const _presetLocations = <({String label, double lat, double lng})>[
    (label: 'Chợ Bến Thành, Q.1', lat: 10.7725, lng: 106.6980),
    (label: 'Hồ Con Rùa, Q.3', lat: 10.7827, lng: 106.6959),
    (label: 'Phan Xích Long, Phú Nhuận', lat: 10.7991, lng: 106.6873),
    (label: 'ĐH Bách Khoa, Q.10', lat: 10.7721, lng: 106.6579),
    (label: 'Ngã tư Bảy Hiền, Tân Bình', lat: 10.7955, lng: 106.6524),
    (label: 'Landmark 81, Bình Thạnh', lat: 10.7950, lng: 106.7218),
  ];

  @override
  void initState() {
    super.initState();
    _selectedCenter = LatLng(
      widget.initialLocation.lat,
      widget.initialLocation.lng,
    );
    _addressLabel = widget.initialLocation.addressLabel;
    _maxDistanceKm = widget.initialLocation.maxDistanceKm;
    _searchController.text = _addressLabel;
    _loadNearbyRestaurants();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadNearbyRestaurants() async {
    try {
      final list = await widget.apiClient.fetchNearbyRestaurants(
        lat: _selectedCenter.latitude,
        lng: _selectedCenter.longitude,
        maxDistanceKm: _maxDistanceKm,
      );
      if (!mounted) return;
      setState(() => _nearbyRestaurants = list);
    } catch (_) {
      // Keep previous list if transient network hiccup
    }
  }

  void _movePinTo(LatLng point, {String? customLabel}) {
    setState(() {
      _selectedCenter = point;
      _addressLabel = customLabel ??
          'Vị trí đã ghim (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})';
      _searchController.text = _addressLabel;
    });
    _mapController.move(point, _mapController.camera.zoom);
    _loadNearbyRestaurants();
  }

  Future<void> _searchAddress() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    // 1. Fast match against local preset landmarks first
    final lower = query.toLowerCase();
    for (final p in _presetLocations) {
      if (p.label.toLowerCase().contains(lower)) {
        _movePinTo(LatLng(p.lat, p.lng), customLabel: p.label);
        return;
      }
    }

    // 2. Fallback to OpenStreetMap Nominatim search
    setState(() => _isSearching = true);
    final found = await widget.apiClient.searchAddress(query);
    if (!mounted) return;
    setState(() => _isSearching = false);

    if (found != null) {
      final shortLabel = found.displayName.split(',').take(2).join(',').trim();
      _movePinTo(
        LatLng(found.lat, found.lng),
        customLabel: shortLabel.isEmpty ? query : shortLabel,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không tìm thấy địa chỉ. Bạn có thể kéo bản đồ hoặc chọn nhanh khu vực bên trên.',
          ),
        ),
      );
    }
  }

  Future<void> _useCurrentGps() async {
    setState(() => _isFetchingGps = true);
    try {
      final coord = await LocationService.getCurrentLocation();
      if (!mounted) return;
      _movePinTo(
        LatLng(coord.lat, coord.lng),
        customLabel:
            'Vị trí GPS hiện tại (${coord.lat.toStringAsFixed(4)}, ${coord.lng.toStringAsFixed(4)})',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Không lấy được GPS (${e.toString().replaceFirst("Exception: ", "")}). '
            'Bạn có thể kéo bản đồ để ghim vị trí thủ công.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isFetchingGps = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return PopScope(
      canPop: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isEditingFromHome
                ? 'Chọn địa chỉ giao hàng'
                : 'Bước 2/2: Chọn vị trí & Bản đồ',
          ),
        ),
        body: Column(
          children: [
            // Search box + quick preset district chips (ShopeeFood style)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchAddress(),
                    decoration: InputDecoration(
                      hintText: 'Nhập địa chỉ hoặc khu vực (VD: Bến Thành, Bách Khoa...)',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : IconButton(
                              tooltip: 'Tìm trên bản đồ',
                              icon: const Icon(Icons.my_location_outlined),
                              onPressed: _searchAddress,
                            ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _presetLocations.map((loc) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            avatar: const Icon(Icons.place_outlined, size: 16),
                            label: Text(loc.label, style: const TextStyle(fontSize: 12)),
                            onPressed: () => _movePinTo(
                              LatLng(loc.lat, loc.lng),
                              customLabel: loc.label,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            // Interactive Map with fixed center pin (ShopeeFood drag-to-pin UX)
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selectedCenter,
                      initialZoom: 14.0,
                      onPositionChanged: (camera, hasGesture) {
                        if (!hasGesture) return;
                        final center = camera.center;
                        setState(() {
                          _selectedCenter = center;
                          _addressLabel =
                              'Điểm ghim trên bản đồ (${center.latitude.toStringAsFixed(4)}, ${center.longitude.toStringAsFixed(4)})';
                        });
                        _debounce?.cancel();
                        _debounce = Timer(
                          const Duration(milliseconds: 350),
                          _loadNearbyRestaurants,
                        );
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.datn.foodpoc.food_poc',
                      ),
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _selectedCenter,
                            radius: _maxDistanceKm * 1000,
                            useRadiusInMeter: true,
                            color: cs.primary.withValues(alpha: 0.12),
                            borderColor: cs.primary.withValues(alpha: 0.5),
                            borderStrokeWidth: 1.5,
                          ),
                        ],
                      ),
                      MarkerLayer(
                        markers: _nearbyRestaurants.map((rest) {
                          return Marker(
                            point: LatLng(rest.lat, rest.lng),
                            width: 34,
                            height: 34,
                            child: Tooltip(
                              message: '${rest.name} (${rest.distanceKm} km)',
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: cs.primary,
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      blurRadius: 4,
                                      color: Colors.black26,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.storefront,
                                  size: 18,
                                  color: cs.primary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                  // Fixed Center Pin
                  IgnorePointer(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 34),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Kéo bản đồ để chọn vị trí',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 11),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Icon(
                              Icons.location_pin,
                              size: 42,
                              color: cs.error,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // GPS button
                  Positioned(
                    right: 14,
                    bottom: 14,
                    child: FloatingActionButton.small(
                      heroTag: 'gps_btn',
                      tooltip: 'Lấy vị trí GPS hiện tại',
                      onPressed: _isFetchingGps ? null : _useCurrentGps,
                      child: _isFetchingGps
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.gps_fixed),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom summary & radius selector (Edge-to-Edge SafeArea)
            SafeArea(
              top: false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: BoxDecoration(
                  color: cs.surface,
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 10,
                      color: Colors.black12,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.pin_drop, color: cs.error, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _addressLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Bán kính:',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            for (final km in [2.0, 5.0, 10.0])
                              ChoiceChip(
                                label: Text('${km.toInt()} km'),
                                selected: _maxDistanceKm == km,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) {
                                  setState(() => _maxDistanceKm = km);
                                  _loadNearbyRestaurants();
                                },
                              ),
                            Text(
                              '• ${_nearbyRestaurants.length} quán gần bạn',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: cs.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () {
                            final chosenText = _searchController.text.trim();
                            final finalLabel = chosenText.isNotEmpty &&
                                    !_addressLabel.startsWith('Điểm ghim')
                                ? _addressLabel
                                : (chosenText.isNotEmpty ? chosenText : _addressLabel);
                            widget.onConfirmed(
                              DeliveryLocation(
                                addressLabel: finalLabel,
                                lat: _selectedCenter.latitude,
                                lng: _selectedCenter.longitude,
                                maxDistanceKm: _maxDistanceKm,
                              ),
                            );
                          },
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Xác nhận vị trí & Xem gợi ý'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
