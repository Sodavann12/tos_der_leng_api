import 'package:mongo_dart/mongo_dart.dart';
import 'package:dotenv/dotenv.dart';

void main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final foods = db.collection('foods');
  final restaurants = db.collection('restaurants');

  await foods.deleteMany({});
  await restaurants.deleteMany({});

  await foods.insertMany([
    {
      'foodId': 1,
      'name': 'Fish Amok',
      'category': 'Main Dish',
      'description':
          'A creamy steamed curry made with fish, coconut milk, and kroeung paste.',
      'heroImage': 'https://example.com/images/fish-amok.jpg',
      'originStory':
          "Considered Cambodia's national dish, traditionally steamed in banana leaves.",
      'flavorProfile': ['Creamy', 'Savory', 'Mild Spice'],
      'typicalPriceUsd': 4,
    },
    {
      'foodId': 2,
      'name': 'Lok Lak',
      'category': 'Main Dish',
      'description':
          'Stir-fried marinated beef served over lettuce, tomato, and rice with a lime-pepper dipping sauce.',
      'heroImage': 'https://example.com/images/lok-lak.jpg',
      'originStory':
          'A popular Khmer comfort food with French colonial influence.',
      'flavorProfile': ['Savory', 'Tangy'],
      'typicalPriceUsd': 3.5,
    },
    {
      'foodId': 3,
      'name': 'Nom Banh Chok',
      'category': 'Noodles',
      'description':
          'Fresh rice noodles topped with a green fish-based curry sauce and fresh vegetables.',
      'heroImage': 'https://example.com/images/nom-banh-chok.jpg',
      'originStory':
          "Often eaten for breakfast, considered Cambodia's unofficial national breakfast dish.",
      'flavorProfile': ['Herbal', 'Mild', 'Fresh'],
      'typicalPriceUsd': 2,
    },
  ]);

  await restaurants.insertMany([
    {
      'restaurantId': 1,
      'provinceId': 1, // Phnom Penh
      'name': 'Malis Restaurant',
      'cuisineType': 'Khmer',
      'priceRange': r'$$$',
      'address': '136 Norodom Blvd, Phnom Penh',
      'menuHighlights': ['Fish Amok', 'Lok Lak'],
      'servesFoodIds': [1, 2],
    },
    {
      'restaurantId': 2,
      'provinceId': 1, // Phnom Penh
      'name': 'Romdeng',
      'cuisineType': 'Khmer',
      'priceRange': r'$$',
      'address': '21 St 278, Phnom Penh',
      'menuHighlights': ['Fish Amok', 'Nom Banh Chok'],
      'servesFoodIds': [1, 3],
    },
    {
      'restaurantId': 3,
      'provinceId': 2, // Siem Reap
      'name': 'Sister Srey Cafe',
      'cuisineType': 'Khmer Fusion',
      'priceRange': r'$$',
      'address': 'Riverside, Siem Reap',
      'menuHighlights': ['Lok Lak'],
      'servesFoodIds': [2],
    },
  ]);

  print('Seeded foods and restaurants');
  await db.close();
}
