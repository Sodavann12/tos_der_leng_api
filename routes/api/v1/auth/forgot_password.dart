import 'dart:convert';
import 'dart:math';

import 'package:bcrypt/bcrypt.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

const _genericMessage = 'If that email is registered, an OTP has been sent.';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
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

  final email = body['email'] as String?;
  if (email == null || email.isEmpty) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Email is required'},
    );
  }

  final users = context.read<Db>().collection('users');
  final user = await users.findOne(where.eq('email', email));

  // Every path below returns the same message, so this endpoint never
  // reveals which emails are registered.
  if (user == null) {
    return Response.json(body: {'message': _genericMessage});
  }

  // One code per minute per account. Extra requests are ignored silently.
  final now = DateTime.now().toUtc();
  final lastRequest = user['resetOtpRequestedAt'] as DateTime?;
  if (lastRequest != null &&
      now.difference(lastRequest) < const Duration(minutes: 1)) {
    return Response.json(body: {'message': _genericMessage});
  }

  final otp = (100000 + Random.secure().nextInt(900000)).toString();

  await users.updateOne(
    where.eq('email', email),
    modify
        .set('resetOtpHash', BCrypt.hashpw(otp, BCrypt.gensalt()))
        .set('resetOtpExpiresAt', now.add(const Duration(minutes: 10)))
        .set('resetOtpRequestedAt', now)
        .set('resetOtpAttempts', 0)
        .unset('resetOtp'), // removes the old plain-text field
  );

  // There is no email service yet. In local testing the code is returned
  // instead, only when ENABLE_DEV_OTP=true is set in .env.
  final devMode = (DotEnv()..load())['ENABLE_DEV_OTP'] == 'true';

  return Response.json(
    body: {
      'message': _genericMessage,
      if (devMode) 'devOtp': otp,
    },
  );
}
