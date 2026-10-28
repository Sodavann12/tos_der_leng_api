import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

void main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final hotels = db.collection('hotels');
  final rooms = db.collection('rooms');

  await hotels.deleteMany({});
  await rooms.deleteMany({});

  await hotels.insertMany([
    {
      'hotelId': 1,
      'provinceId': 2, // Siem Reap
      'name': 'Angkor Paradise Hotel',
      'starRating': 4,
      'amenities': ['pool', 'wifi', 'breakfast'],
      'address': 'National Road 6, Siem Reap',
      'heroImage': 'https://example.com/images/angkor-paradise.jpg',
      'description':
          'A comfortable mid-range hotel near the Angkor temple complex.',
    },
    {
      'hotelId': 2,
      'provinceId': 1, // Phnom Penh
      'name': 'Riverside Boutique Hotel',
      'starRating': 3,
      'amenities': ['wifi', 'breakfast'],
      'address': 'Sisowath Quay, Phnom Penh',
      'heroImage': 'https://example.com/images/riverside-boutique.jpg',
      'description': 'A cozy boutique hotel along the Tonle Sap riverside.',
    },
  ]);

  await rooms.insertMany([
    {
      'roomId': 1,
      'hotelId': 1,
      'roomType': 'Deluxe Double',
      'bedConfig': '1 Queen Bed',
      'maxGuests': 2,
      'pricePerNightUsd': 45,
      'inclusions': ['Breakfast', 'Free WiFi'],
      'bookedDateRanges': [
        {'checkIn': '2026-11-10', 'checkOut': '2026-11-15'},
      ],
    },
    {
      'roomId': 2,
      'hotelId': 1,
      'roomType': 'Family Suite',
      'bedConfig': '2 Queen Beds',
      'maxGuests': 4,
      'pricePerNightUsd': 75,
      'inclusions': ['Breakfast', 'Free WiFi', 'Pool Access'],
      'bookedDateRanges': <Map<String, String>>[],
    },
    {
      'roomId': 3,
      'hotelId': 2,
      'roomType': 'Standard Single',
      'bedConfig': '1 Single Bed',
      'maxGuests': 1,
      'pricePerNightUsd': 25,
      'inclusions': ['Free WiFi'],
      'bookedDateRanges': <Map<String, String>>[],
    },
  ]);

  print('Seeded hotels and rooms');
  await db.close();
}
