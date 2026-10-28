// ignore_for_file: avoid_print
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/db_helper.dart';

Future<void> main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final notifications = db.collection('notifications');
  await notifications.deleteMany(<String, dynamic>{'userId': null});

  final firstId = await nextId(notifications, 'notificationId');
  final now = DateTime.now().toUtc();

  Map<String, dynamic> broadcast(
    int offset,
    String type,
    String title,
    String message,
  ) {
    return {
      'notificationId': firstId + offset,
      'userId': null, // null means every user sees it
      'type': type,
      'title': title,
      'message': message,
      'readBy': <String>[],
      'createdAt': now.subtract(Duration(hours: offset)),
    };
  }

  await notifications.insertMany([
    broadcast(
      0,
      'deal',
      'Festival season deals',
      'Use code TOSDERLENG15 at checkout for 15% off your next order.',
    ),
    broadcast(
      1,
      'tip',
      'Travel tip: beat the heat',
      'Visit temples early in the morning. It is cooler and much quieter.',
    ),
    broadcast(
      2,
      'tip',
      'Travel tip: carry small bills',
      'Small US dollar and riel notes make market stalls and tuk-tuk rides '
          'easier.',
    ),
  ]);

  print('Seeded 3 broadcast notifications');
  await db.close();
}
