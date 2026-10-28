import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/db_helper.dart';
import 'package:tos_der_leng_api/wishlist_helper.dart';

Future<Response> onRequest(RequestContext context) async {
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

  final Map<String, dynamic> body;
  try {
    body = jsonDecode(await context.request.body()) as Map<String, dynamic>;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid JSON body'},
    );
  }

  final itemType = body['itemType'];
  final itemId = body['itemId'];
  if (itemType is! String ||
      !wishlistSources.containsKey(itemType) ||
      itemId is! int) {
    return Response.json(
      statusCode: 400,
      body: {
        'error':
            'Body needs itemType (${wishlistSources.keys.join(', ')}) '
            'and a numeric itemId',
      },
    );
  }

  final db = context.read<Db>();

  // Only real items can be saved
  final source = wishlistSources[itemType]!;
  final item = await db
      .collection(source[0])
      .findOne(where.eq(source[1], itemId));
  if (item == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'No $itemType with ID $itemId'},
    );
  }

  final wishlist = db.collection('wishlist');
  final existing = await wishlist.findOne(
    where.eq('userId', userId).eq('itemType', itemType).eq('itemId', itemId),
  );

  // Already saved: remove it
  if (existing != null) {
    await wishlist.deleteOne(
      where.eq('wishlistId', existing['wishlistId']).eq('userId', userId),
    );
    return Response.json(
      body: {'saved': false, 'message': 'Removed from wishlist'},
    );
  }

  final wishlistId = await nextId(wishlist, 'wishlistId');
  final result = await wishlist.insertOne({
    'wishlistId': wishlistId,
    'userId': userId,
    'itemType': itemType,
    'itemId': itemId,
    'createdAt': DateTime.now().toUtc(),
  });
  if (!result.isSuccess) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Failed to save item'},
    );
  }

  return Response.json(
    statusCode: 201,
    body: {
      'saved': true,
      'message': 'Saved to wishlist',
      'id': wishlistId,
      'name': item['name'],
    },
  );
}
