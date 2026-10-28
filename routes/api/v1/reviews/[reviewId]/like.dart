import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';

Future<Response> onRequest(RequestContext context, String reviewId) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final userId = getUserIdFromRequest(context);
  if (userId == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final id = int.tryParse(reviewId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid review ID'},
    );
  }

  final reviews = context.read<Db>().collection('reviews');
  final review = await reviews.findOne(where.eq('reviewId', id));
  if (review == null) {
    return Response.json(statusCode: 404, body: {'error': 'Review not found'});
  }
  if (review['userId'] == userId) {
    return Response.json(
      statusCode: 403,
      body: {'error': 'You cannot like your own review'},
    );
  }

  // Each update only matches when it will change something, so a double
  // tap or two devices at once can never count the same like twice.
  var liked = true;
  final likeResult = await reviews.updateOne(
    where.eq('reviewId', id).ne('likedBy', userId),
    modify.addToSet('likedBy', userId).inc('likeCount', 1),
  );
  if (likeResult.nModified != 1) {
    // Already liked, so this tap removes the like
    await reviews.updateOne(
      where.eq('reviewId', id).eq('likedBy', userId),
      modify.pull('likedBy', userId).inc('likeCount', -1),
    );
    liked = false;
  }

  final updated = await reviews.findOne(where.eq('reviewId', id));
  return Response.json(
    body: {'liked': liked, 'likeCount': updated?['likeCount']},
  );
}
