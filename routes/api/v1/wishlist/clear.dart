import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/wishlist_helper.dart';

Future<Response> onRequest(RequestContext context) async {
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

  // With ?itemType=hotel only that category is cleared, otherwise everything
  final itemType = context.request.uri.queryParameters['itemType'];
  if (itemType != null && !wishlistSources.containsKey(itemType)) {
    return Response.json(
      statusCode: 400,
      body: {
        'error': 'itemType must be one of: ${wishlistSources.keys.join(', ')}',
      },
    );
  }

  var selector = where.eq('userId', userId);
  if (itemType != null) selector = selector.eq('itemType', itemType);

  final wishlist = context.read<Db>().collection('wishlist');
  final removed = (await wishlist.find(selector).toList()).length;
  await wishlist.deleteMany(selector);

  return Response.json(
    body: {
      'message': itemType == null
          ? 'Wishlist cleared'
          : 'Cleared all saved ${itemType}s',
      'removed': removed,
    },
  );
}
