import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:food_poc/main.dart';
import 'package:food_poc/models/poc_models.dart';
import 'package:food_poc/screens/location_picker_screen.dart';
import 'package:food_poc/services/api_client.dart';

void main() {
  testWidgets('FoodSmartPocApp renders split onboarding screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FoodSmartPocApp());
    expect(find.text('Bước 1/2: Hồ sơ Khẩu vị'), findsOneWidget);
    expect(find.text('1. Loại món bạn hay ăn'), findsOneWidget);
    expect(find.text('2. Khẩu vị ưa thích'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Tiếp tục: Chọn vị trí giao hàng'),
      200.0,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Tiếp tục: Chọn vị trí giao hàng'), findsOneWidget);
  });

  testWidgets('LocationPickerScreen renders ShopeeFood-style map UI',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LocationPickerScreen(
          apiClient: ApiClient(),
          initialLocation: const DeliveryLocation(
            addressLabel: 'Chợ Bến Thành, Q.1',
            lat: 10.7725,
            lng: 106.6980,
          ),
          onConfirmed: (_) {},
        ),
      ),
    );
    expect(find.text('Bước 2/2: Chọn vị trí & Bản đồ'), findsOneWidget);
    expect(find.text('Xác nhận vị trí & Xem gợi ý'), findsOneWidget);
    expect(find.text('5 km'), findsOneWidget);
  });
}
