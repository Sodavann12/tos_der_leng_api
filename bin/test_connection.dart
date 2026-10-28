import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

void main() async {
  final env = DotEnv()..load();
  final dbUrl = env['DATABASE_URL'];

  if (dbUrl == null) {
    print('❌ DATABASE_URL not found in .env');
    return;
  }

  try {
    final db = await Db.create(dbUrl);
    await db.open();
    print('✅ Connected to MongoDB Atlas!');
    await db.close();
  } catch (e) {
    print('❌ Connection failed: $e');
  }
}
