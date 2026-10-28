import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

Db? _db;

Handler middleware(Handler handler) {
  return (context) async {
    _db ??= await _connectDb();
    return handler(context.provide<Db>(() => _db!));
  };
}

Future<Db> _connectDb() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();
  return db;
}
