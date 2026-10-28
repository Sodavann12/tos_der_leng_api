import 'package:mongo_dart/mongo_dart.dart';

/// Review target type -> [collection, ID field].
const reviewTargets = <String, List<String>>{
  'place': ['places', 'placeId'],
  'hotel': ['hotels', 'hotelId'],
  'experience': ['experiences', 'experienceId'],
  'food': ['foods', 'foodId'],
};

Future<Map<String, dynamic>?> findReviewTarget(
  Db db,
  String type,
  int id,
) {
  final source = reviewTargets[type]!;
  return db.collection(source[0]).findOne(where.eq(source[1], id));
}

/// A review as returned to the app. [viewerId] is the logged-in user, if any.
Map<String, dynamic> reviewToJson(Map<String, dynamic> r, String? viewerId) {
  final likedBy = (r['likedBy'] as List? ?? <dynamic>[]).cast<String>();
  return {
    'id': r['reviewId'],
    'targetType': r['targetType'],
    'targetId': r['targetId'],
    'reviewerName': r['reviewerName'],
    'rating': r['rating'],
    'comment': r['comment'],
    'photoUrls': r['photoUrls'],
    'likeCount': r['likeCount'],
    'likedByMe': viewerId != null && likedBy.contains(viewerId),
    'isMine': viewerId != null && r['userId'] == viewerId,
    'createdAt': (r['createdAt'] as DateTime).toIso8601String(),
  };
}
