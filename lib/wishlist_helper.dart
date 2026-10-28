import 'package:mongo_dart/mongo_dart.dart';

/// Item type -> [collection, ID field]. Every one of these collections
/// has a `name` and a `heroImage`.
const wishlistSources = <String, List<String>>{
  'place': ['places', 'placeId'],
  'food': ['foods', 'foodId'],
  'hotel': ['hotels', 'hotelId'],
  'experience': ['experiences', 'experienceId'],
};

/// The user's saved items, newest first, with each item's name and image.
Future<List<Map<String, dynamic>>> loadWishlist(
  Db db,
  String userId, {
  String? itemType,
}) async {
  var selector = where.eq('userId', userId);
  if (itemType != null) selector = selector.eq('itemType', itemType);

  final entries = await db
      .collection('wishlist')
      .find(selector.sortBy('createdAt', descending: true))
      .toList();

  // Load the details with one query per item type
  final details = <String, Map<int, Map<String, dynamic>>>{};
  for (final type in wishlistSources.keys) {
    final ids = entries
        .where((e) => e['itemType'] == type)
        .map((e) => e['itemId'] as int)
        .toList();
    if (ids.isEmpty) continue;

    final source = wishlistSources[type]!;
    final docs = await db
        .collection(source[0])
        .find(where.oneFrom(source[1], ids))
        .toList();
    details[type] = {for (final d in docs) d[source[1]] as int: d};
  }

  return entries.map((e) {
    final item = details[e['itemType']]?[e['itemId']];
    return {
      'id': e['wishlistId'],
      'itemType': e['itemType'],
      'itemId': e['itemId'],
      'name': item?['name'],
      'heroImage': item?['heroImage'],
      'savedAt': (e['createdAt'] as DateTime).toIso8601String(),
      // false if the saved item was deleted after it was bookmarked
      'available': item != null,
    };
  }).toList();
}
