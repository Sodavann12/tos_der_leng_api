import 'dart:convert';

import 'package:bcrypt/bcrypt.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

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
  final password = body['password'] as String?;

  if (email == null || email.isEmpty || password == null || password.isEmpty) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Email and password are required'},
    );
  }

  final db = context.read<Db>();
  final users = db.collection('users');

  final user = await users.findOne(where.eq('email', email));
  if (user == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Invalid email or password'},
    );
  }

  final storedHash = user['password'] as String;
  if (!BCrypt.checkpw(password, storedHash)) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Invalid email or password'},
    );
  }

  final jwtSecret = (DotEnv()..load())['JWT_SECRET']!;

  // The "type" claim stops a refresh token being used as an access token
  final accessToken =
      JWT({
        'userId': user['_id'].toString(),
        'email': user['email'],
        'type': 'access',
      }).sign(
        SecretKey(jwtSecret),
        expiresIn: const Duration(hours: 1),
      );

  final refreshToken =
      JWT({
        'userId': user['_id'].toString(),
        'email': user['email'],
        'type': 'refresh',
      }).sign(
        SecretKey(jwtSecret),
        expiresIn: const Duration(days: 30),
      );

  return Response.json(
    body: {
      'message': 'Login successful',
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'user': {
        'id': user['_id'].toString(),
        'email': user['email'],
        'travelStyle': user['travelStyle'],
      },
    },
  );
}
