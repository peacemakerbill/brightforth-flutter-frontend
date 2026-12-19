import '../../../../core/network/api.dart';

/// API access for the assistant. Screens call this and never build URLs themselves.
class AssistantRepository {
  static Future<dynamic> getStatus() => Api.get('$ai/ai/status');

  static Future<dynamic> postChat(Object? body) =>
      Api.post('$ai/ai/chat', body);
}
