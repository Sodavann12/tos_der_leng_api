import 'package:dart_frog/dart_frog.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';

Map<String, dynamic>? getAuthPayload(RequestContext context) {
  final authHeader = context.request.headers['Authorization'];
  if (authHeader == null || !authHeader.startsWith('Bearer ')) return null;

  final secret = (DotEnv()..load())['JWT_SECRET'];
  if (secret == null) return null;

  try {
    final jwt = JWT.verify(authHeader.substring(7), SecretKey(secret));
    final payload = jwt.payload as Map<String, dynamic>;
    if (payload['type'] != 'access') return null;
    return payload;
  } on JWTException {
    return null;
  }
}

String? getUserIdFromRequest(RequestContext context) =>
    getAuthPayload(context)?['userId'] as String?;
