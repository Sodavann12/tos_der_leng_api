import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

void main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final places = db.collection('places');

  await places.deleteMany({});

  await places.insertMany([
    {
      'placeId': 1,
      'provinceId': 2, // Siem Reap
      'name': 'Angkor Wat',
      'category': 'Culture',
      'description':
          'The largest religious monument in the world, a UNESCO World Heritage Site.',
      'heroImage': 'https://example.com/images/angkor-wat.jpg',
      'openingHours': '5:00 AM - 6:00 PM',
      'entranceFeeUsd': 37,
      'lat': 13.4125,
      'lon': 103.8670,
      'isLocalPick': false,
    },
    {
      'placeId': 2,
      'provinceId': 2, // Siem Reap
      'name': 'Ta Prohm',
      'category': 'Culture',
      'description':
          'Famous temple left largely unrestored, with giant trees growing through the ruins.',
      'heroImage': 'https://example.com/images/ta-prohm.jpg',
      'openingHours': '7:30 AM - 5:30 PM',
      'entranceFeeUsd': 37,
      'lat': 13.4352,
      'lon': 103.8894,
      'isLocalPick': false,
    },
    {
      'placeId': 3,
      'provinceId': 1, // Phnom Penh
      'name': 'Royal Palace',
      'category': 'Culture',
      'description':
          'Residence of the King of Cambodia, with stunning Khmer architecture.',
      'heroImage': 'https://example.com/images/royal-palace.jpg',
      'openingHours': '8:00 AM - 5:00 PM',
      'entranceFeeUsd': 10,
      'lat': 11.5639,
      'lon': 104.9310,
      'isLocalPick': true,
    },
    {
      'placeId': 4,
      'provinceId': 3, // Sihanoukville
      'name': 'Otres Beach',
      'category': 'Beach',
      'description':
          'A relaxed, less crowded beach known for its laid-back atmosphere.',
      'heroImage': 'https://example.com/images/otres-beach.jpg',
      'openingHours': 'Open 24 hours',
      'entranceFeeUsd': 0,
      'lat': 10.5756,
      'lon': 103.5347,
      'isLocalPick': true,
    },
  ]);

  print('Seeded places collection');
  await db.close();
}
