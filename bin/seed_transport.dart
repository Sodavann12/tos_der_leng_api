import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

void main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final transportRoutes = db.collection('transport_routes');

  await transportRoutes.deleteMany({});

  // Generate a simple 12-seat layout: seat numbers 1-12, all available
  List<Map<String, dynamic>> generateSeats(int count) {
    return List.generate(count, (i) {
      return {
        'seatNumber': 'A${i + 1}',
        'status': 'available', // available | booked | held
        'heldBy': null,
        'heldUntil': null,
      };
    });
  }

  await transportRoutes.insertMany([
    {
      'routeId': 1,
      'operator': 'Giant Ibis',
      'type': 'Bus',
      'origin': 'Phnom Penh',
      'destination': 'Siem Reap',
      'departureTerminal': 'Giant Ibis Station, St. 106',
      'arrivalTerminal': 'Siem Reap Bus Station',
      'departureTime': '2026-12-01T07:00:00Z',
      'arrivalTime': '2026-12-01T13:00:00Z',
      'priceUsd': 15,
      'baggagePolicy': '1 checked bag (20kg), 1 carry-on',
      'seats': generateSeats(12),
    },
    {
      'routeId': 2,
      'operator': 'Royal Railway',
      'type': 'Train',
      'origin': 'Phnom Penh',
      'destination': 'Sihanoukville',
      'departureTerminal': 'Phnom Penh Railway Station',
      'arrivalTerminal': 'Sihanoukville Railway Station',
      'departureTime': '2026-12-02T08:00:00Z',
      'arrivalTime': '2026-12-02T14:30:00Z',
      'priceUsd': 10,
      'baggagePolicy': '2 bags per passenger',
      'seats': generateSeats(12),
    },
  ]);

  print('Seeded transport routes');
  await db.close();
}
