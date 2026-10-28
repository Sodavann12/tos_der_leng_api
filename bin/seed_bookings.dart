// ignore_for_file: avoid_print
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/booking_helper.dart';

Future<void> main(List<String> args) async {
  final email = args.isNotEmpty ? args.first : 'test@example.com';

  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final user = await db.collection('users').findOne(where.eq('email', email));
  if (user == null) {
    print('No user with email $email. Register that user first.');
    await db.close();
    return;
  }
  // Same format the login handler puts in the token
  final userId = user['_id'].toString();

  final now = DateTime.now().toUtc();
  String dateOf(DateTime d) => d.toIso8601String().substring(0, 10);

  Map<String, dynamic> booking({
    required int id,
    required String type,
    required String title,
    required String status,
    required DateTime startsAt,
    required num totalUsd,
    required Map<String, dynamic> details,
  }) {
    return {
      'bookingId': id,
      'userId': userId,
      'type': type,
      'title': title,
      'status': status,
      'startsAt': startsAt,
      'totalUsd': totalUsd,
      'passenger': {'name': 'Test Traveler', 'email': email},
      'details': details,
      'ticketCode': generateTicketCode(),
      'checkedIn': false,
      'createdAt': now,
    };
  }

  final in30Days = now.add(const Duration(days: 30));
  final in45Days = now.add(const Duration(days: 45));

  final bookings = db.collection('bookings');
  await bookings.deleteMany(<String, dynamic>{});
  await bookings.insertMany([
    booking(
      id: 1,
      type: 'hotel',
      title: 'Angkor Paradise Hotel - Deluxe Double',
      status: 'Upcoming',
      startsAt: in30Days,
      totalUsd: 135,
      details: {
        'hotelName': 'Angkor Paradise Hotel',
        'roomType': 'Deluxe Double',
        'checkIn': dateOf(in30Days),
        'checkOut': dateOf(in30Days.add(const Duration(days: 3))),
        'nights': 3,
        'guests': 2,
        'address': 'National Road 6, Siem Reap',
      },
    ),
    booking(
      id: 2,
      type: 'transport',
      title: 'Giant Ibis: Phnom Penh to Siem Reap',
      status: 'Upcoming',
      startsAt: in45Days,
      totalUsd: 30,
      details: {
        'operator': 'Giant Ibis',
        'origin': 'Phnom Penh',
        'destination': 'Siem Reap',
        'departureTerminal': 'Giant Ibis Station, St. 106',
        'seatNumbers': ['A3', 'A4'],
      },
    ),
    booking(
      id: 3,
      type: 'experience',
      title: 'Traditional Khmer Cooking Class',
      status: 'Upcoming',
      startsAt: now.add(const Duration(hours: 24)), // inside 48h: 50% refund
      totalUsd: 50,
      details: {
        'experienceName': 'Traditional Khmer Cooking Class',
        'meetingPoint': 'Old Market, Siem Reap',
        'participants': 2,
      },
    ),
    booking(
      id: 4,
      type: 'transport',
      title: 'Royal Railway: Phnom Penh to Sihanoukville',
      status: 'Completed',
      startsAt: now.subtract(const Duration(days: 60)),
      totalUsd: 10,
      details: {
        'operator': 'Royal Railway',
        'origin': 'Phnom Penh',
        'destination': 'Sihanoukville',
        'seatNumbers': ['A5'],
      },
    ),
  ]);

  print('Seeded 4 bookings for $email');
  await db.close();
}
