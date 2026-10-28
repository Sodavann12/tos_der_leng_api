import 'dart:convert';

import 'package:bcrypt/bcrypt.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';

const _maxAttempts = 5;
const _invalidCode = 'Invalid or expired code';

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

  final email = body['email'];
  final otp = body['otp']?.toString();
  final newPassword = body['newPassword'];
  if (email is! String ||
      email.isEmpty ||
      otp == null ||
      otp.isEmpty ||
      newPassword is! String) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'email, otp and newPassword are required'},
    );
  }
  if (newPassword.length < 6) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Password must be at least 6 characters'},
    );
  }

  final users = context.read<Db>().collection('users');
  final user = await users.findOne(where.eq('email', email));
  final hash = user?['resetOtpHash'] as String?;
  final expiresAt = user?['resetOtpExpiresAt'] as DateTime?;

  // Unknown email, no code requested and expired code all look the same
  if (user == null ||
      hash == null ||
      expiresAt == null ||
      DateTime.now().toUtc().isAfter(expiresAt)) {
    return Response.json(statusCode: 400, body: {'error': _invalidCode});
  }

  final attempts = (user['resetOtpAttempts'] as int?) ?? 0;
  if (attempts >= _maxAttempts) {
    return Response.json(
      statusCode: 429,
      body: {'error': 'Too many wrong attempts. Request a new code.'},
    );
  }

  if (!BCrypt.checkpw(otp, hash)) {
    await users.updateOne(
      where.eq('email', email),
      modify.inc('resetOtpAttempts', 1),
    );
    return Response.json(statusCode: 400, body: {'error': _invalidCode});
  }

  // Correct code: change the password and make the code single-use
  await users.updateOne(
    where.eq('email', email),
    modify
        .set('password', BCrypt.hashpw(newPassword, BCrypt.gensalt()))
        .set('passwordChangedAt', DateTime.now().toUtc())
        .unset('resetOtpHash')
        .unset('resetOtpExpiresAt')
        .unset('resetOtpRequestedAt')
        .unset('resetOtpAttempts'),
  );

  return Response.json(
    body: {'message': 'Password updated. You can now log in.'},
  );
}
