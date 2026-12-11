import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/payment_helper.dart';
import 'package:tos_der_leng_api/payway_helper.dart';

bool _verifyPayWaySignature(
  Map<String, dynamic> data,
  String receivedSignature,
  String apiKey,
) {
  final sortedKeys = data.keys.toList()..sort();

  final content = StringBuffer();

  for (final key in sortedKeys) {
    final value = data[key];

    if (value == null) {
      continue;
    }

    if (value is Map || value is List) {
      content.write(jsonEncode(value));
    } else {
      content.write(value);
    }
  }

  final hmac = Hmac(
    sha512,
    utf8.encode(apiKey),
  );

  final expectedSignature = base64Encode(
    hmac.convert(utf8.encode(content.toString())).bytes,
  );

  if (expectedSignature.length != receivedSignature.length) {
    return false;
  }

  var difference = 0;
  for (var i = 0; i < expectedSignature.length; i++) {
    difference |= expectedSignature.codeUnitAt(i) ^
        receivedSignature.codeUnitAt(i);
  }

  return difference == 0;
}

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final Map<String, dynamic> data;

  try {
    final decoded = jsonDecode(await context.request.body());

    if (decoded is! Map<String, dynamic>) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'Invalid callback body'},
      );
    }

    data = decoded;
  } catch (_) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid JSON'},
    );
  }

  final receivedSignature =
      context.request.headers['x-payway-hmac-sha512'] ?? '';

  final env = DotEnv(includePlatformEnvironment: true)..load();
  final apiKey = env['PAYWAY_API_KEY'] ?? '';

  if (apiKey.isEmpty || receivedSignature.isEmpty) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing PayWay signature configuration'},
    );
  }

  if (!_verifyPayWaySignature(data, receivedSignature, apiKey)) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Invalid PayWay signature'},
    );
  }

  final tranId = data['tran_id']?.toString();

  if (tranId == null || tranId.isEmpty) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Missing transaction ID'},
    );
  }

  final db = context.read<Db>();
  final payments = db.collection('payments');

  final payment = await payments.findOne(
    where
        .eq('providerOrderId', tranId)
        .eq('provider', 'payway'),
  );

  if (payment == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Unknown PayWay transaction'},
    );
  }

  final transactionId = payment['transactionId'] as String;

  try {
    final verification = await checkPayWayTransaction(tranId);

    if (verification.state == 'pending') {
      return Response.json(
        body: {
          'message': 'Payment is still pending',
          'status': 'pending',
        },
      );
    }

    final outcome = await processPaymentResult(
      db,
      transactionId,
      success: verification.state == 'approved',
      amountUsd: verification.paidUsd,
    );

    return Response.json(
      statusCode: outcome.status,
      body: outcome.body,
    );
  } on PayWayException catch (e) {
    return Response.json(
      statusCode: 502,
      body: {
        'error': 'Could not verify payment with PayWay',
        'message': e.message,
      },
    );
  }
}
