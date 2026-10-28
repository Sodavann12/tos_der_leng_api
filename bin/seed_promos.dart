// ignore_for_file: avoid_print
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<void> main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final promos = db.collection('promos');
  await promos.deleteMany(<String, dynamic>{});
  await promos.insertMany([
    {
      'code': 'TOSDERLENG10',
      'percent': 10,
      'active': true,
      'expiresAt': DateTime.utc(2027, 12, 31),
    },
    {
      'code': 'TOSDERLENG15',
      'percent': 15,
      'active': true,
      'expiresAt': DateTime.utc(2027, 12, 31),
    },
    {
      // Already expired, for testing the error case
      'code': 'EXPIRED5',
      'percent': 5,
      'active': true,
      'expiresAt': DateTime.utc(2025, 1, 1),
    },
  ]);

  print('Seeded promo codes');
  await db.close();
}
