import 'package:dart_frog/dart_frog.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';

Handler middleware(Handler handler) {
  return (context) async {
    final authHeader = context.request.headers['Authorization'];

    if (authHeader == null || !authHeader.startsWith('Bearer ')) {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Missing or invalid Authorization header'},
      );
    }

    final token = authHeader.substring(7); // strip "Bearer "

    final env = DotEnv()..load();
    final jwtSecret = env['JWT_SECRET']!;

    final Map<String, dynamic> payload;
    try {
      final jwt = JWT.verify(token, SecretKey(jwtSecret));
      payload = jwt.payload as Map<String, dynamic>;
    } on JWTExpiredException {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Token expired'},
      );
    } on JWTException catch (e) {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Invalid token: ${e.message}'},
      );
    }

    // Refresh tokens must not work as access tokens
    if (payload['type'] != 'access') {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Invalid token type'},
      );
    }

    return handler(
      context.provide<AuthenticatedUser>(
        () => AuthenticatedUser(
          userId: payload['userId'] as String,
          email: payload['email'] as String,
        ),
      ),
    );
  };
}

class AuthenticatedUser {
  AuthenticatedUser({required this.userId, required this.email});

  final String userId;
  final String email;
}
