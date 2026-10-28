import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:mongo_dart/mongo_dart.dart';

Future<Response> onRequest(RequestContext context, String provinceId) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method not allowed'},
    );
  }

  final id = int.tryParse(provinceId);
  if (id == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Invalid province ID'},
    );
  }

  final db = context.read<Db>();
  final provinces = db.collection('provinces');

  final province = await provinces.findOne(where.eq('provinceId', id));
  if (province == null) {
    return Response.json(
      statusCode: 404,
      body: {'error': 'Province not found'},
    );
  }

  final lat = province['lat'];
  final lon = province['lon'];

  if (lat == null || lon == null) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'This province has no coordinates configured'},
    );
  }

  final env = DotEnv()..load();
  final apiKey = env['OPENWEATHER_API_KEY'];

  if (apiKey == null || apiKey.isEmpty) {
    return Response.json(
      statusCode: 500,
      body: {'error': 'Weather service is not configured'},
    );
  }

  final url = Uri.parse(
    'https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$apiKey&units=metric',
  );

  final weatherResponse = await http.get(url);

  if (weatherResponse.statusCode != 200) {
    return Response.json(
      statusCode: 502,
      body: {'error': 'Failed to fetch weather data'},
    );
  }

  final weatherData = jsonDecode(weatherResponse.body) as Map<String, dynamic>;

  return Response.json(
    body: {
      'province': province['name'],
      'temperature': weatherData['main']['temp'],
      'feelsLike': weatherData['main']['feels_like'],
      'humidity': weatherData['main']['humidity'],
      'condition': weatherData['weather'][0]['main'],
      'description': weatherData['weather'][0]['description'],
    },
  );
}
