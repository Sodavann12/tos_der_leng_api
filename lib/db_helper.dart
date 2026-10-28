import 'package:mongo_dart/mongo_dart.dart';

/// Next numeric ID: the highest existing value of [field] plus one.
Future<int> nextId(DbCollection collection, String field) async {
  final last = await collection
      .find(where.sortBy(field, descending: true).limit(1))
      .toList();
  if (last.isEmpty) return 1;
  return (last.first[field] as int) + 1;
}
