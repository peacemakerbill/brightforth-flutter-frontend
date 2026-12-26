import '../../../../core/network/api.dart';

/// API access for the assistant. Screens call this and never build URLs themselves.
class AssistantRepository {
  static Future<dynamic> getStatus() => Api.get('$ai/ai/status');

  static Future<dynamic> postChat(Object? body) =>
      Api.postSlow('$ai/ai/chat', body);

  static Future<dynamic> postUpload(String name, List<int> bytes) => Api.uploadJson(
      '$ai/ai/uploads?name=${Uri.encodeQueryComponent(name)}', bytes);

  static Future<dynamic> getThemes() => Api.get('$ai/ai/themes');

  static Future<List<int>> getFile(String id) => Api.bytes('$ai/ai/files/$id');

  static Future<dynamic> postRestyle(String id, Object? body) =>
      Api.post('$ai/ai/files/$id/restyle', body);

  static Future<dynamic> postEmail(Object? body) =>
      Api.postSlow('$ai/ai/emails', body);
}
