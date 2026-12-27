import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Proxies such as Cloudflare refuse a request over 100 MB, so a large upload goes up in pieces first and the usual
/// request follows with the pieces named in a header. Smaller uploads are left as they are.
const _above = 50 * 1024 * 1024;
const _piece = 8 * 1024 * 1024;

Future<void> splitUpload(
    Dio dio, RequestOptions request, List<String> services, String Function() newId) async {
  final data = request.data;
  if (data is! FormData || data.length <= _above) return;
  final service = services.where((s) => request.path.startsWith('$s/'));
  if (service.isEmpty) return;

  final refs = <String>[];
  for (final entry in data.files) {
    final file = entry.value;
    final all = (await file
            .finalize()
            .fold(BytesBuilder(copy: false), (all, part) => all..add(part)))
        .takeBytes();
    final id = newId();
    var count = 0;
    for (var start = 0; start < all.length; start += _piece) {
      final end = start + _piece < all.length ? start + _piece : all.length;
      final bytes = Uint8List.sublistView(all, start, end);
      await dio.put('${service.first}/chunks/$id/${count++}',
          data: Stream.fromIterable([bytes]),
          options: Options(contentType: 'application/octet-stream', headers: {
            'Authorization': request.headers['Authorization'],
            Headers.contentLengthHeader: bytes.length,
          }));
    }
    refs.add([
      Uri.encodeComponent(entry.key),
      id,
      count,
      Uri.encodeComponent(file.filename ?? 'file'),
      Uri.encodeComponent(file.contentType?.toString() ?? ''),
    ].join(':'));
  }

  // The same request without the files. One field keeps the form from being empty.
  request.data = FormData()
    ..fields.addAll(data.fields)
    ..fields.add(const MapEntry('chunked', '1'));
  request.headers['X-Chunked-Files'] = refs.join(',');
}
