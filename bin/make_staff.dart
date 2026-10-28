// ignore_for_file: avoid_print
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    print('Usage: dart run bin/make_staff.dart user@example.com');
    return;
  }

  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final users = db.collection('users');
  final user = await users.findOne(where.eq('email', args.first));
  if (user == null) {
    print('No user found with email ${args.first}');
  } else {
    await users.updateOne(
      where.eq('email', args.first),
      modify.set('role', 'staff'),
    );
    print('${args.first} is now staff');
  }
  await db.close();
}
