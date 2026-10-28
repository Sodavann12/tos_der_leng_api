import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/payment_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final secret = (DotEnv()..load())['ABA_WEBHOOK_SECRET'];
  if (secret == null || secret.isEmpty) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Webhook is not configured'},
    );
  }

  // The bank has no login token, so the signature proves who is calling
  final rawBody = await context.request.body();
  final signature = context.request.headers['X-Signature'];
  if (!signatureMatches(rawBody, signature, secret)) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Invalid signature'},
    );
  }

  final String transactionId;
  final String status;
  final num amount;
  try {
    final body = jsonDecode(rawBody) as Map<String, dynamic>;
    transactionId = body['transactionId'] as String;
    status = body['status'] as String;
    amount = body['amount'] as num;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Body needs transactionId, status and amount'},
    );
  }

  final outcome = await processPaymentResult(
    context.read<Db>(),
    transactionId,
    success: status == 'success',
    amountUsd: amount,
  );
  return Response.json(statusCode: outcome.status, body: outcome.body);
}
