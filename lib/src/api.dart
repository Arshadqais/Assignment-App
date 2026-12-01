part of '../main.dart';

typedef Json = Map<String, dynamic>;

Future<Json> api(String route, [Json? body]) async {
  final uri = Uri.base.resolve('/api/$route');
  final response = body == null
      ? await http.get(uri)
      : await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );
  final result = jsonDecode(response.body) as Json;
  if (response.statusCode != 200) {
    throw Exception(result['error'] ?? 'The request failed.');
  }
  return result;
}

List<Json> rows(Object? value) => List<Json>.from(value as List);
