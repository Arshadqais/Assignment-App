part of '../main.dart';

typedef Json = Map<String, dynamic>;

Future<Json> api(String route, [Json? body]) async {
  final uri = Uri.base.resolve('/api/$route');
  late final http.Response response;
  try {
    final request = body == null
        ? http.get(uri)
        : http.post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          );
    response = await request.timeout(const Duration(minutes: 3));
  } on TimeoutException {
    throw Exception('The request timed out. Please try again.');
  } on http.ClientException {
    throw Exception(
      'Could not connect to Assignment Studio. Check your connection.',
    );
  }
  final Object? result;
  try {
    result = jsonDecode(response.body);
  } on FormatException {
    throw Exception(
      'The server returned an unreadable response. Please try again.',
    );
  }
  if (result is! Json) {
    throw Exception('The server returned an unexpected response.');
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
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
  final health = await api('health');
  final limit = health['max_upload_bytes'] as int;
  if (file.size == 0 || file.size > limit) {
    throw Exception(
      'Choose a nonempty attachment up to ${limit ~/ (1024 * 1024)} MB.',
    );
  }
  return (await file.arrayBuffer().toDart).toDart.asUint8List();
}

Widget attachmentControls(Json attachment, {VoidCallback? onRemove}) => Wrap(
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    Text(attachment['filename'] as String),
    TextButton(
      onPressed: () {
        final anchor = web.HTMLAnchorElement()
          ..href = '/api/attachments/${attachment['id']}'
          ..download = attachment['filename'] as String;
        anchor.click();
      },
      child: const Text('Download'),
    ),
    if (onRemove != null)
      TextButton(onPressed: onRemove, child: const Text('Remove file')),
  ],
);
