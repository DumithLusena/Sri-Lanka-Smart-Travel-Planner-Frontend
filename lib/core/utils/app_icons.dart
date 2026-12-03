import 'package:flutter/material.dart';
import '../../data/models/expense.dart';
import '../../data/models/itinerary.dart';

class AppIcons {
  AppIcons._();

  static IconData category(String key) => switch (key) {
        'temple' => Icons.temple_buddhist_outlined,
        'beach' => Icons.beach_access_outlined,
        'landscape' => Icons.landscape_outlined,
        'pets' => Icons.pets_outlined,
        'forest' => Icons.forest_outlined,
        'hiking' => Icons.hiking,
        'location_city' => Icons.location_city_outlined,
        _ => Icons.place_outlined,
      };

  static IconData expense(ExpenseCategory c) => switch (c) {
        ExpenseCategory.accommodation => Icons.hotel_outlined,
        ExpenseCategory.food => Icons.restaurant_outlined,
        ExpenseCategory.transport => Icons.directions_bus_outlined,
        ExpenseCategory.activities => Icons.local_activity_outlined,
        ExpenseCategory.other => Icons.receipt_long_outlined,
      };

  static IconData activity(ActivityType t) => switch (t) {
        ActivityType.sightseeing => Icons.camera_alt_outlined,
        ActivityType.food => Icons.restaurant_outlined,
        ActivityType.transport => Icons.train_outlined,
        ActivityType.accommodation => Icons.bed_outlined,
        ActivityType.activity => Icons.directions_walk,
        ActivityType.rest => Icons.spa_outlined,
        ActivityType.other => Icons.more_horiz,
      };

  static IconData interest(String key) => switch (key) {
        'culture' => Icons.museum_outlined,
        'history' => Icons.account_balance_outlined,
        'beaches' => Icons.beach_access_outlined,
        'wildlife' => Icons.pets_outlined,
        'hiking' => Icons.hiking,
        'nature' => Icons.park_outlined,
        'food' => Icons.ramen_dining_outlined,
        'adventure' => Icons.kayaking_outlined,
        'relaxation' => Icons.spa_outlined,
        'photography' => Icons.photo_camera_outlined,
        'religion' => Icons.temple_buddhist_outlined,
        'shopping' => Icons.shopping_bag_outlined,
        'tea' => Icons.emoji_food_beverage_outlined,
        _ => Icons.star_outline,
      };
}
