import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/db_helper.dart';
import 'package:tos_der_leng_api/review_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  switch (context.request.method) {
    case HttpMethod.get:
      return _listReviews(context);
    case HttpMethod.post:
      return _createReview(context);
    // ignore: no_default_cases
    default:
      return Response.json(
        statusCode: 405,
        body: {'error': 'Method not allowed'},
      );
  }
}

Future<Response> _listReviews(RequestContext context) async {
  final params = context.request.uri.queryParameters;
  final type = params['targetType'];
  final targetId = int.tryParse(params['targetId'] ?? '');

  if (type == null || !reviewTargets.containsKey(type) || targetId == null) {
    return Response.json(
      statusCode: 400,
      body: {
        'error':
            'targetType (${reviewTargets.keys.join(', ')}) and a '
            'numeric targetId are required',
      },
    );
  }

  final sort = params['sort'] ?? 'newest';
  final page = int.tryParse(params['page'] ?? '1');
  final limit = int.tryParse(params['limit'] ?? '10');
  if (!['newest', 'helpful'].contains(sort) ||
      page == null ||
      limit == null ||
      page < 1 ||
      limit < 1 ||
      limit > 50) {
    return Response.json(
      statusCode: 400,
      body: {
        'error':
            'sort must be newest or helpful, page 1 or more, '
            'limit between 1 and 50',
      },
    );
  }

  final db = context.read<Db>();
  if (await findReviewTarget(db, type, targetId) == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'No $type with ID $targetId'},
    );
  }

  final reviews = db.collection('reviews');
  SelectorBuilder forTarget() =>
      where.eq('targetType', type).eq('targetId', targetId);

  // Summary over every review of this item
  final all = await reviews.find(forTarget()).toList();
  final distribution = {for (var star = 1; star <= 5; star++) '$star': 0};
  var sum = 0;
  for (final r in all) {
    final rating = r['rating'] as int;
    sum += rating;
    distribution['$rating'] = distribution['$rating']! + 1;
  }
  final average = all.isEmpty
      ? 0.0
      : double.parse((sum / all.length).toStringAsFixed(1));

  var selector = forTarget();
  selector = sort == 'helpful'
      ? selector
            .sortBy('likeCount', descending: true)
            .sortBy('createdAt', descending: true)
      : selector.sortBy('createdAt', descending: true);
  selector = selector.skip((page - 1) * limit).limit(limit);

  final results = await reviews.find(selector).toList();
  final viewerId = getUserIdFromRequest(context); // null when not logged in

  return Response.json(
    body: {
      'summary': {
        'count': all.length,
        'averageRating': average,
        'distribution': distribution,
      },
      'page': page,
      'limit': limit,
      'totalPages': (all.length / limit).ceil(),
      'data': results.map((r) => reviewToJson(r, viewerId)).toList(),
    },
  );
}

Future<Response> _createReview(RequestContext context) async {
  final auth = getAuthPayload(context);
  final userId = auth?['userId'] as String?;
  final email = auth?['email'] as String?;
  if (userId == null || email == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final Map<String, dynamic> body;
  try {
    body = jsonDecode(await context.request.body()) as Map<String, dynamic>;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid JSON body'},
    );
  }

  final targetType = body['targetType'];
  final targetId = body['targetId'];
  final rating = body['rating'];
  if (targetType is! String ||
      !reviewTargets.containsKey(targetType) ||
      targetId is! int ||
      rating is! int ||
      rating < 1 ||
      rating > 5) {
    return Response.json(
      statusCode: 400,
      body: {
        'error':
            'Body needs targetType (${reviewTargets.keys.join(', ')}), '
            'a numeric targetId and a whole-number rating from 1 to 5',
      },
    );
  }

  final rawComment = body['comment'];
  if (rawComment != null && rawComment is! String) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'comment must be text'},
    );
  }
  final comment = ((rawComment as String?) ?? '').trim();
  if (comment.length > 1000) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'comment can be at most 1000 characters'},
    );
  }

  final rawPhotos = body['photoUrls'] ?? <dynamic>[];
  if (rawPhotos is! List ||
      rawPhotos.length > 3 ||
      rawPhotos.any(
        (p) =>
            p is! String ||
            !(p.startsWith('https://') || p.startsWith('http://')) ||
            p.length > 500,
      )) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'photoUrls can hold up to 3 http(s) links'},
    );
  }

  final db = context.read<Db>();
  if (await findReviewTarget(db, targetType, targetId) == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'No $targetType with ID $targetId'},
    );
  }

  final reviews = db.collection('reviews');
  final existing = await reviews.findOne(
    where
        .eq('userId', userId)
        .eq('targetType', targetType)
        .eq('targetId', targetId),
  );
  if (existing != null) {
    return Response.json(
      statusCode: 409,
      body: {'error': 'You have already reviewed this $targetType'},
    );
  }

  // Users have no display name yet, so reviewers show as "Traveler"
  final user = await db.collection('users').findOne(where.eq('email', email));
  final name = (user?['name'] as String?)?.trim();

  final review = <String, dynamic>{
    'reviewId': await nextId(reviews, 'reviewId'),
    'userId': userId,
    'reviewerName': (name == null || name.isEmpty) ? 'Traveler' : name,
    'targetType': targetType,
    'targetId': targetId,
    'rating': rating,
    'comment': comment,
    'photoUrls': rawPhotos,
    'likedBy': <String>[],
    'likeCount': 0,
    'createdAt': DateTime.now().toUtc(),
  };

  final result = await reviews.insertOne(review);
  if (!result.isSuccess) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Failed to save review'},
    );
  }

  return Response.json(statusCode: 201, body: reviewToJson(review, userId));
}
