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

void pickTextAttachment(void Function(web.File) onSelected) {
  final picker = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.pdf,.docx,.txt,.md,.py,.cpp,.java,.cs,.dart,.png,.jpg,.jpeg';
  picker.onChange.first.then((_) {
    final file = picker.files?.item(0);
    if (file != null) onSelected(file);
  });
  picker.click();
}

Future<Uint8List> readAttachmentBytes(web.File file) async {
  if (file.size == 0 || file.size > 5 * 1024 * 1024) {
    throw Exception('Choose a nonempty attachment up to 5 MB.');
  }
  return (await file.arrayBuffer().toDart).toDart.asUint8List();
}
