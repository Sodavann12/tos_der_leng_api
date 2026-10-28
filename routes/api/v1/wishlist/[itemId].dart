import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';

/// [itemId] is the wishlist entry's own ID, the "id" that GET /wishlist
/// returns for each saved item.
Future<Response> onRequest(RequestContext context, String itemId) async {
  if (context.request.method != HttpMethod.delete) {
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

  final id = int.tryParse(itemId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid wishlist ID'},
    );
  }

  final wishlist = context.read<Db>().collection('wishlist');
  final selector = where.eq('wishlistId', id).eq('userId', userId);

  final entry = await wishlist.findOne(selector);
  if (entry == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Wishlist item not found'},
    );
  }

  await wishlist.deleteOne(selector);
  return Response.json(body: {'message': 'Removed from wishlist'});
}
