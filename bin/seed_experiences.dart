import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

void main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final experiences = db.collection('experiences');
  await experiences.deleteMany(<String, dynamic>{});

  await experiences.insertMany([
    {
      'experienceId': 1,
      'provinceId': 2, // Siem Reap
      'name': 'Traditional Khmer Cooking Class',
      'category': 'Cooking',
      'description': 'Shop at a local market, then cook three Khmer dishes.',
      'heroImage': 'https://example.com/images/cooking-class.jpg',
      'priceUsd': 25,
      'durationHours': 3,
      'itinerary': [
        'Market tour and ingredient shopping',
        'Learn to make kroeung paste',
        'Cook and eat Fish Amok, Lok Lak and a dessert',
      ],
      'inclusions': ['Ingredients', 'Recipe booklet', 'Lunch'],
      'guideLanguages': ['English', 'Khmer'],
      'meetingPoint': 'Old Market, Siem Reap',
      'trending': true,
      'slots': [
        {'date': '2026-12-01', 'time': '09:00', 'capacity': 10, 'booked': 4},
        {'date': '2026-12-01', 'time': '15:00', 'capacity': 10, 'booked': 10},
        {'date': '2026-12-02', 'time': '09:00', 'capacity': 10, 'booked': 0},
      ],
    },
    {
      'experienceId': 2,
      'provinceId': 1, // Phnom Penh
      'name': 'Tonle Sap Sunset River Cruise',
      'category': 'Cruise',
      'description': 'A relaxed evening cruise past the Royal Palace.',
      'heroImage': 'https://example.com/images/river-cruise.jpg',
      'priceUsd': 18,
      'durationHours': 2,
      'itinerary': [
        'Board at the riverside pier',
        'Cruise past the Royal Palace and Silver Pagoda',
        'Watch the sunset over the river',
      ],
      'inclusions': ['Welcome drink', 'Snacks'],
      'guideLanguages': ['English', 'Khmer', 'Chinese'],
      'meetingPoint': 'Sisowath Quay Pier, Phnom Penh',
      'trending': false,
      'slots': [
        {'date': '2026-12-01', 'time': '17:00', 'capacity': 20, 'booked': 8},
        {'date': '2026-12-02', 'time': '17:00', 'capacity': 20, 'booked': 0},
      ],
    },
    {
      'experienceId': 3,
      'provinceId': 3, // Sihanoukville
      'name': 'Koh Rong Jungle Eco-Trek',
      'category': 'Eco-Trek',
      'description': 'A guided jungle hike ending at a quiet beach.',
      'heroImage': 'https://example.com/images/eco-trek.jpg',
      'priceUsd': 35,
      'durationHours': 5,
      'itinerary': [
        'Boat transfer to Koh Rong',
        'Guided jungle trek',
        'Swim and picnic lunch on the beach',
      ],
      'inclusions': ['Boat transfer', 'Guide', 'Lunch', 'Water'],
      'guideLanguages': ['English'],
      'meetingPoint': 'Serendipity Pier, Sihanoukville',
      'trending': true,
      'slots': [
        {'date': '2026-12-03', 'time': '08:00', 'capacity': 8, 'booked': 6},
        {'date': '2026-12-04', 'time': '08:00', 'capacity': 8, 'booked': 0},
      ],
    },
  ]);

  // ignore: avoid_print
  print('Seeded experiences');
  await db.close();
}
