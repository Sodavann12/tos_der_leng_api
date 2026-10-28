import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:tos_der_leng_api/auth_helper.dart';
import 'package:tos_der_leng_api/db_helper.dart';
import 'package:tos_der_leng_api/support_helper.dart';

Future<Response> onRequest(RequestContext context) async {
  final userId = getUserIdFromRequest(context);
  if (userId == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Missing, invalid, or expired token'},
    );
  }

  final messages = context.read<Db>().collection('support_messages');

  if (context.request.method == HttpMethod.get) {
    final latest = await messages
        .find(
          where
              .eq('userId', userId)
              .sortBy('createdAt', descending: true)
              .limit(50),
        )
        .toList();
    // Oldest first, the way a chat screen shows them
    return Response.json(
      body: {'data': latest.reversed.map(messageToJson).toList()},
    );
  }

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

  final raw = body['message'];
  final text = raw is String ? raw.trim() : '';
  if (text.isEmpty || text.length > 1000) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'message must be 1 to 1000 characters'},
    );
  }

  // Basic spam protection: at most 10 messages per minute
  final cutoff = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
  final recent = await messages
      .find(
        where
            .eq('userId', userId)
            .eq('sender', 'user')
            .gte('createdAt', cutoff),
      )
      .toList();
  if (recent.length >= 10) {
    return Response.json(
      statusCode: 429,
      body: {'error': 'Too many messages. Please wait a minute.'},
    );
  }

  final reply = conciergeReply(text);
  final now = DateTime.now().toUtc();
  final firstId = await nextId(messages, 'messageId');

  final userMessage = <String, dynamic>{
    'messageId': firstId,
    'userId': userId,
    'sender': 'user',
    'text': text,
    'topic': reply.topic,
    'createdAt': now,
  };
  final replyMessage = <String, dynamic>{
    'messageId': firstId + 1,
    'userId': userId,
    'sender': 'concierge',
    'text': reply.text,
    'topic': reply.topic,
    'needsAgent': reply.needsAgent,
    'createdAt': now.add(const Duration(milliseconds: 1)),
  };
  await messages.insertMany([userMessage, replyMessage]);

  return Response.json(
    statusCode: 201,
    body: {
      'message': messageToJson(userMessage),
      'reply': messageToJson(replyMessage),
      'needsAgent': reply.needsAgent,
    },
  );
}
