import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class LegacyChatRepository {
  static Future<dynamic> postConversations(Object? body, {String? key}) =>
      Api.post('$messenger/conversations', body, key: key);

  static Future<dynamic> getConversations() =>
      Api.get('$messenger/conversations');

  static Future<dynamic> getConversationsMessages(Object? conversationId) =>
      Api.get('$messenger/conversations/$conversationId/messages');

  static Future<dynamic> postConversationsMessages(
          Object? conversationId, Object? body, {String? key}) =>
      Api.post('$messenger/conversations/$conversationId/messages', body,
          key: key);

  static Future<dynamic> postConversationsCall(
          Object? conversationId, Object? body,
          {String? key}) =>
      Api.post('$messenger/conversations/$conversationId/call', body, key: key);
}
