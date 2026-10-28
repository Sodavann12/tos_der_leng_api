import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/payment_helper.dart';

/// TEST ONLY: pretends to be the bank so the payment flow can be tried in
/// Postman. Does nothing unless ENABLE_PAYMENT_SIMULATOR=true in .env.
Future<Response> onRequest(
  RequestContext context,
  String transactionId,
) async {
  if ((DotEnv()..load())['ENABLE_PAYMENT_SIMULATOR'] != 'true') {
    return Response.json(statusCode: 404, body: {'error': 'Not found'});
  }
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

  final db = context.read<Db>();
  final payment = await db
      .collection('payments')
      .findOne(
        where.eq('transactionId', transactionId).eq('userId', userId),
      );
  if (payment == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Transaction not found'},
    );
  }

  // Optional body: {"result": "failed"} to simulate a declined payment
  var success = true;
  final raw = await context.request.body();
  if (raw.trim().isNotEmpty) {
    try {
      final body = jsonDecode(raw) as Map<String, dynamic>;
      success = body['result'] != 'failed';
    } catch (_) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'Body must be like {"result": "failed"} or empty'},
      );
    }
  }

  final outcome = await processPaymentResult(
    db,
    transactionId,
    success: success,
    amountUsd: payment['amountUsd'] as num,
  );
  return Response.json(statusCode: outcome.status, body: outcome.body);
}
