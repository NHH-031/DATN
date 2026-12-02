class UserProfile {
  final String id;
  final String name;
  final List<String> preferredFlavors;
  final List<String> allergies;
  final int budgetAvg;

  const UserProfile({
    required this.id,
    required this.name,
    required this.preferredFlavors,
    required this.allergies,
    required this.budgetAvg,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      preferredFlavors: List<String>.from(json['preferred_flavors'] ?? const []),
      allergies: List<String>.from(json['allergies'] ?? const []),
      budgetAvg: (json['budget_avg'] as num?)?.toInt() ?? 55000,
    );
  }
}

class DeliveryLocation {
  final String addressLabel;
  final double lat;
  final double lng;
  final double maxDistanceKm;

  const DeliveryLocation({
    required this.addressLabel,
    required this.lat,
    required this.lng,
    this.maxDistanceKm = 5.0,
  });

  DeliveryLocation copyWith({
    String? addressLabel,
    double? lat,
    double? lng,
    double? maxDistanceKm,
  }) {
    return DeliveryLocation(
      addressLabel: addressLabel ?? this.addressLabel,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
    );
  }
}

class Restaurant {
  final String id;
  final String name;
  final String area;
  final double rating;
  final int openHour;
  final int closeHour;
  final double lat;
  final double lng;
  final double distanceKm;

  const Restaurant({
    required this.id,
    required this.name,
    required this.area,
    required this.rating,
    required this.openHour,
    required this.closeHour,
    required this.lat,
    required this.lng,
    required this.distanceKm,
  });

  factory Restaurant.fromJson(Map<String, dynamic> json) {
    return Restaurant(
      id: json['id'] as String,
      name: json['name'] as String,
      area: json['area'] as String,
      rating: (json['rating'] as num).toDouble(),
      openHour: (json['open_hour'] as num).toInt(),
      closeHour: (json['close_hour'] as num).toInt(),
      lat: (json['lat'] as num?)?.toDouble() ?? 10.7769,
      lng: (json['lng'] as num?)?.toDouble() ?? 106.7009,
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class MenuItem {
  final String id;
  final String restaurantId;
  final String restaurantName;
  final String name;
  final String category;
  final int price;
  final int calories;
  final String description;
  final List<String> flavorTags;
  final List<String> mealTimes;
  final List<String> allergens;
  final List<String> weatherSuitability;
  final int popularityCount;
  final double rating;

  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.name,
    required this.category,
    required this.price,
    required this.calories,
    required this.description,
    required this.flavorTags,
    required this.mealTimes,
    required this.allergens,
    required this.weatherSuitability,
    required this.popularityCount,
    required this.rating,
  });

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id'] as String,
      restaurantId: json['restaurant_id'] as String,
      restaurantName: json['restaurant_name'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      price: (json['price'] as num).toInt(),
      calories: (json['calories'] as num).toInt(),
      description: json['description'] as String,
      flavorTags: List<String>.from(json['flavor_tags'] ?? const []),
      mealTimes: List<String>.from(json['meal_times'] ?? const []),
      allergens: List<String>.from(json['allergens'] ?? const []),
      weatherSuitability:
          List<String>.from(json['weather_suitability'] ?? const []),
      popularityCount: (json['popularity_count'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
    );
  }
}

class ScoreBreakdown {
  final double cfScore;
  final double cbScore;
  final double contextScore;
  final double popScore;
  final double finalScore;
  final bool isColdStart;

  const ScoreBreakdown({
    required this.cfScore,
    required this.cbScore,
    required this.contextScore,
    required this.popScore,
    required this.finalScore,
    required this.isColdStart,
  });

  factory ScoreBreakdown.fromJson(Map<String, dynamic> json) {
    return ScoreBreakdown(
      cfScore: (json['cf_score'] as num).toDouble(),
      cbScore: (json['cb_score'] as num).toDouble(),
      contextScore: (json['context_score'] as num).toDouble(),
      popScore: (json['pop_score'] as num).toDouble(),
      finalScore: (json['final_score'] as num).toDouble(),
      isColdStart: json['is_cold_start'] as bool? ?? true,
    );
  }
}

class RecommendedItem {
  final MenuItem item;
  final Restaurant restaurant;
  final String reason;
  final ScoreBreakdown scoreBreakdown;

  const RecommendedItem({
    required this.item,
    required this.restaurant,
    required this.reason,
    required this.scoreBreakdown,
  });

  factory RecommendedItem.fromJson(Map<String, dynamic> json) {
    return RecommendedItem(
      item: MenuItem.fromJson(json['item'] as Map<String, dynamic>),
      restaurant:
          Restaurant.fromJson(json['restaurant'] as Map<String, dynamic>),
      reason: json['reason'] as String,
      scoreBreakdown: ScoreBreakdown.fromJson(
          json['score_breakdown'] as Map<String, dynamic>),
    );
  }
}

class RecommendationResponse {
  final UserProfile user;
  final String contextMealTime;
  final String contextWeather;
  final double userLat;
  final double userLng;
  final double maxDistanceKm;
  final int totalCandidatesAfterFilter;
  final List<RecommendedItem> recommendations;

  const RecommendationResponse({
    required this.user,
    required this.contextMealTime,
    required this.contextWeather,
    required this.userLat,
    required this.userLng,
    required this.maxDistanceKm,
    required this.totalCandidatesAfterFilter,
    required this.recommendations,
  });

  factory RecommendationResponse.fromJson(Map<String, dynamic> json) {
    final recs = (json['recommendations'] as List<dynamic>)
        .map((e) => RecommendedItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return RecommendationResponse(
      user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
      contextMealTime: json['context_meal_time'] as String,
      contextWeather: json['context_weather'] as String,
      userLat: (json['user_lat'] as num?)?.toDouble() ?? 10.7769,
      userLng: (json['user_lng'] as num?)?.toDouble() ?? 106.7009,
      maxDistanceKm: (json['max_distance_km'] as num?)?.toDouble() ?? 5.0,
      totalCandidatesAfterFilter:
          (json['total_candidates_after_filter'] as num).toInt(),
      recommendations: recs,
    );
  }
}

class CartLine {
  final MenuItem item;
  final int quantity;

  const CartLine({required this.item, required this.quantity});

  CartLine copyWith({int? quantity}) =>
      CartLine(item: item, quantity: quantity ?? this.quantity);

  int get lineTotal => item.price * quantity;
}

class OrderResponse {
  final String id;
  final String userId;
  final List<Map<String, dynamic>> items;
  final int totalAmount;
  final String status;
  final String createdAt;

  const OrderResponse({
    required this.id,
    required this.userId,
    required this.items,
    required this.totalAmount,
    required this.status,
    required this.createdAt,
  });

  factory OrderResponse.fromJson(Map<String, dynamic> json) {
    return OrderResponse(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      items: List<Map<String, dynamic>>.from(json['items'] ?? const []),
      totalAmount: (json['total_amount'] as num).toInt(),
      status: json['status'] as String,
      createdAt: json['created_at'] as String,
    );
  }
}

String formatVnd(int amount) {
  final raw = amount.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < raw.length; i++) {
    final reverseIdx = raw.length - i;
    buffer.write(raw[i]);
    if (reverseIdx > 1 && reverseIdx % 3 == 1) {
      buffer.write('.');
    }
  }
  return '${buffer.toString()}đ';
}
