import 'package:dio/dio.dart';

/// Video work can take longer than a proxy lets one request stay open. These requests ask the server to carry on in the
/// background, and the answer is then collected once it is ready.
const _slow = [
  '/media/compress',
  '/media/video/open',
  '/media/video/assemble',
  '/media/video/render',
];

void askForBackground(RequestOptions request, String social) {
  if (request.method == 'POST' && _slow.any((p) => request.path == '$social$p')) {
    request.headers['X-Background'] = '1';
  }
}

/// Gives back [first] unless it only names a job, in which case it waits for the job and gives its answer.
Future<Response<dynamic>> awaitJob(Dio dio, Response<dynamic> first,
    String social, Future<String?> Function() token) async {
  final id = first.headers.value('x-job-id');
  if (id == null) return first;
  final until = DateTime.now().add(const Duration(hours: 1));
  while (DateTime.now().isBefore(until)) {
    await Future<void>.delayed(const Duration(seconds: 3));
    final res = await dio.get<dynamic>('$social/media/jobs/$id',
        options: Options(
            responseType: first.requestOptions.responseType,
            receiveTimeout: const Duration(minutes: 16),
            headers: {'Authorization': 'Bearer ${await token()}'}));
    if (res.statusCode != 202) {
      return Response<dynamic>(
          requestOptions: first.requestOptions,
          data: res.data,
          statusCode: res.statusCode,
          headers: res.headers);
    }
  }
  throw DioException(
      requestOptions: first.requestOptions,
      error: 'Still processing. Try again shortly');
}
