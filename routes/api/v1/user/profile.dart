import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

import '_middleware.dart';

const _currencies = ['USD', 'KHR'];
const _languages = ['en', 'km'];
final _phonePattern = RegExp(r'^\+?[0-9 ()-]{6,20}$');

Future<Response> onRequest(RequestContext context) async {
  final method = context.request.method;
  if (method != HttpMethod.get && method != HttpMethod.put) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final authUser = context.read<AuthenticatedUser>();
  final db = context.read<Db>();
  final users = db.collection('users');

  final user = await users.findOne(where.eq('email', authUser.email));
  if (user == null) {
    return Response.json(statusCode: 404, body: {'error': 'User not found'});
  }

  if (method == HttpMethod.get) {
    return Response.json(
      body: _profileJson(user, await _badges(db, authUser.userId)),
    );
  }

  // PUT: validate every field that was sent, then update them together
  final Map<String, dynamic> body;
  try {
    body = jsonDecode(await context.request.body()) as Map<String, dynamic>;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid JSON body'},
    );
  }

  final updates = <String, dynamic>{};
  final errors = <String>[];

  if (body.containsKey('name')) {
    final name = body['name'];
    if (name is String && name.trim().isNotEmpty && name.trim().length <= 60) {
      updates['name'] = name.trim();
    } else {
      errors.add('name must be 1 to 60 characters');
    }
  }

  if (body.containsKey('phone')) {
    final phone = body['phone'];
    if (phone is String &&
        (phone.trim().isEmpty || _phonePattern.hasMatch(phone.trim()))) {
      updates['phone'] = phone.trim();
    } else {
      errors.add('phone must be 6 to 20 characters: digits, spaces, + ( ) -');
    }
  }

  if (body.containsKey('avatarUrl')) {
    final url = body['avatarUrl'];
    final isLink =
        url is String &&
        url.length <= 500 &&
        (url.startsWith('https://') || url.startsWith('http://'));
    if (url is String && (url.isEmpty || isLink)) {
      updates['avatarUrl'] = url;
    } else {
      errors.add('avatarUrl must be an http(s) link of up to 500 characters');
    }
  }

  if (body.containsKey('travelStyle')) {
    final style = body['travelStyle'];
    if (style is String &&
        style.trim().isNotEmpty &&
        style.trim().length <= 30) {
      updates['travelStyle'] = style.trim();
    } else {
      errors.add('travelStyle must be 1 to 30 characters');
    }
  }

  if (body.containsKey('preferredCurrency')) {
    final currency = body['preferredCurrency'];
    if (currency is String && _currencies.contains(currency.toUpperCase())) {
      updates['preferredCurrency'] = currency.toUpperCase();
    } else {
      errors.add('preferredCurrency must be USD or KHR');
    }
  }

  if (body.containsKey('preferredLanguage')) {
    final language = body['preferredLanguage'];
    if (language is String && _languages.contains(language.toLowerCase())) {
      updates['preferredLanguage'] = language.toLowerCase();
    } else {
      errors.add('preferredLanguage must be en or km');
    }
  }

  if (errors.isNotEmpty) {
    return Response.json(statusCode: 400, body: {'error': errors.join('; ')});
  }
  if (updates.isEmpty) {
    return Response.json(
      statusCode: 400,
      body: {
        'error':
            'Nothing to update. Send name, phone, avatarUrl, '
            'travelStyle, preferredCurrency or preferredLanguage.',
      },
    );
  }

  var mod = modify.set('updatedAt', DateTime.now().toUtc());
  updates.forEach((key, value) {
    mod = mod.set(key, value);
  });
  await users.updateOne(where.eq('email', authUser.email), mod);

  final updated = await users.findOne(where.eq('email', authUser.email));
  return Response.json(
    body: {
      'message': 'Profile updated successfully',
      'user': _profileJson(updated!, await _badges(db, authUser.userId)),
    },
  );
}

Map<String, dynamic> _profileJson(
  Map<String, dynamic> user,
  List<Map<String, Object>> badges,
) {
  return {
    'id': user['_id'].toString(),
    'email': user['email'],
    'name': user['name'],
    'phone': user['phone'],
    'avatarUrl': user['avatarUrl'],
    'travelStyle': user['travelStyle'],
    'preferredCurrency': user['preferredCurrency'],
    'preferredLanguage': user['preferredLanguage'],
    'badges': badges,
  };
}

/// Badges are worked out from the user's own data each time, so there is
/// nothing extra to store or keep in sync.
Future<List<Map<String, Object>>> _badges(Db db, String userId) async {
  Future<int> countOf(String collection, SelectorBuilder selector) async {
    return (await db.collection(collection).find(selector).toList()).length;
  }

  final bookings = await countOf(
    'bookings',
    where.eq('userId', userId).ne('status', 'Cancelled'),
  );
  final trips = await countOf('trips', where.eq('userId', userId));
  final reviews = await countOf('reviews', where.eq('userId', userId));
  final saved = await countOf('wishlist', where.eq('userId', userId));

  Map<String, Object> badge(
    String id,
    String name,
    String description,
    bool earned,
  ) {
    return {
      'id': id,
      'name': name,
      'description': description,
      'earned': earned,
    };
  }

  return [
    badge('first_booking', 'First Booking', 'Made a booking', bookings >= 1),
    badge('trip_planner', 'Trip Planner', 'Saved a trip plan', trips >= 1),
    badge('reviewer', 'Reviewer', 'Wrote a review', reviews >= 1),
    badge('collector', 'Collector', 'Saved 5 wishlist items', saved >= 5),
  ];
}
