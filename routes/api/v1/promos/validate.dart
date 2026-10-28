import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/order_helper.dart';
import 'package:tos_der_leng_api/promo_helper.dart';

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

  final String code;
  final Object? subtotal;
  try {
    final body =
        jsonDecode(await context.request.body()) as Map<String, dynamic>;
    code = body['code'] as String;
    subtotal = body['subtotalUsd'];
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Body must be like {"code": "TOSDERLENG10"}'},
    );
  }
  if (subtotal != null && (subtotal is! num || subtotal < 0)) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'subtotalUsd must be a positive number'},
    );
  }

  final check = await checkPromo(context.read<Db>(), code);
  if (!check.valid) {
    return Response.json(
      statusCode: check.status,
      body: {'valid': false, 'reason': check.error},
    );
  }

  return Response.json(
    body: {
      'valid': true,
      'code': check.code,
      'discountPercent': check.percent,
      if (subtotal is num) ...{
        'subtotalUsd': subtotal,
        'discountUsd': round2(subtotal * check.percent / 100),
        'totalUsd': round2(subtotal - round2(subtotal * check.percent / 100)),
      },
    },
  );
}
