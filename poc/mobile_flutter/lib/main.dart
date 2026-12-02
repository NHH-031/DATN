import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/poc_models.dart';
import 'screens/home_screen.dart';
import 'screens/location_picker_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/api_client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Android 16 (API 36) & Android 17 (API 37) mandatory Edge-to-Edge compliance
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
  runApp(const FoodSmartPocApp());
}

class FoodSmartPocApp extends StatefulWidget {
  const FoodSmartPocApp({super.key});

  @override
  State<FoodSmartPocApp> createState() => _FoodSmartPocAppState();
}

class _FoodSmartPocAppState extends State<FoodSmartPocApp> {
  final ApiClient _apiClient = ApiClient();
  UserProfile? _currentUser;
  DeliveryLocation? _deliveryLocation;

  static const _defaultLocation = DeliveryLocation(
    addressLabel: 'Chợ Bến Thành, Q.1',
    lat: 10.7725,
    lng: 106.6980,
    maxDistanceKm: 5.0,
  );

  @override
  Widget build(BuildContext context) {
    Widget homeWidget;
    if (_currentUser == null) {
      homeWidget = OnboardingScreen(
        apiClient: _apiClient,
        onCompleted: (user) => setState(() {
          _currentUser = user;
          _deliveryLocation = null;
        }),
      );
    } else if (_deliveryLocation == null) {
      homeWidget = LocationPickerScreen(
        apiClient: _apiClient,
        initialLocation: _defaultLocation,
        onConfirmed: (loc) => setState(() => _deliveryLocation = loc),
      );
    } else {
      homeWidget = HomeScreen(
        apiClient: _apiClient,
        user: _currentUser!,
        deliveryLocation: _deliveryLocation!,
        onLocationChanged: (loc) => setState(() => _deliveryLocation = loc),
        onResetUser: () => setState(() {
          _currentUser = null;
          _deliveryLocation = null;
        }),
      );
    }

    return MaterialApp(
      title: 'FoodSmart PoC',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFE65100),
        brightness: Brightness.light,
      ),
      home: homeWidget,
    );
  }
}
