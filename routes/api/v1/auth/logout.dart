import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final authHeader = context.request.headers['Authorization'];

  if (authHeader == null || !authHeader.startsWith('Bearer ')) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing or invalid Authorization header'},
    );
  }

  // Stateless JWT — logout is handled client-side by discarding the token.
  // No server-side session to invalidate.
  return Response.json(
    body: {'message': 'Logged out successfully'},
  );
}
