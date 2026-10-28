import 'dart:convert';

import 'package:bcrypt/bcrypt.dart';
import 'package:dart_frog/dart_frog.dart';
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
  final travelStyle = body['travelStyle'] as String?;

  if (email == null || email.isEmpty || password == null || password.isEmpty) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Email and password are required'},
    );
  }

  if (password.length < 6) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Password must be at least 6 characters'},
    );
  }

  final db = context.read<Db>();
  final users = db.collection('users');

  final existing = await users.findOne(where.eq('email', email));
  if (existing != null) {
    return Response.json(
      statusCode: 409,
      body: {'error': 'Email is already registered'},
    );
  }

  final hashedPassword = BCrypt.hashpw(password, BCrypt.gensalt());

  final newUser = {
    'email': email,
    'password': hashedPassword,
    'travelStyle': travelStyle ?? 'general',
    'preferredCurrency': 'USD',
    'preferredLanguage': 'en',
    'createdAt': DateTime.now().toUtc(),
  };

  final result = await users.insertOne(newUser);

  if (!result.isSuccess) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Failed to create user'},
    );
  }

  return Response.json(
    statusCode: 201,
    body: {
      'message': 'User registered successfully',
      'user': {
        'id': result.id.toString(),
        'email': email,
        'travelStyle': newUser['travelStyle'],
      },
    },
  );
}
