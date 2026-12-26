import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class ChatRepository {
  static Future<dynamic> getPrivacyExport() =>
      Api.get('$messenger/privacy/export');

  static Future<dynamic> postChatsPrivate(Object? body, {String? key}) =>
      Api.post('$messenger/chats/private', body, key: key);

  static Future<dynamic> getUsersById(Object? userId) =>
      Api.get('$messenger/users/$userId');

  static Future<dynamic> getChats() => Api.get('$messenger/chats');

  static Future<dynamic> postChatsUnread(Object? chatId, Object? body,
          {String? key}) =>
      Api.post('$messenger/chats/$chatId/unread', body, key: key);

  static Future<dynamic> deleteChatsById(Object? chatId) =>
      Api.delete('$messenger/chats/$chatId');

  static Future<dynamic> getNotifications() =>
      Api.get('$messenger/notifications');

  static Future<dynamic> getNotificationsUnreadCount() =>
      Api.get('$messenger/notifications/unread-count');

  static Future<dynamic> deleteNotificationsById(Object? notificationId) =>
      Api.delete('$messenger/notifications/$notificationId');

  static Future<dynamic> deleteNotifications() =>
      Api.delete('$messenger/notifications');

  static Future<dynamic> postNotificationsReadAll(Object? body,
          {String? key}) =>
      Api.post('$messenger/notifications/read-all', body, key: key);

  static Future<dynamic> postNotificationsRead(
          Object? notificationId, Object? body,
          {String? key}) =>
      Api.post('$messenger/notifications/$notificationId/read', body, key: key);

  static Future<dynamic> postMessages(Object? body, {String? key}) =>
      Api.post('$messenger/messages', body, key: key);

  static Future<dynamic> putMessagesLocation(Object? messageId,
          [Object? body]) =>
      Api.put('$messenger/messages/$messageId/location', body);

  static Future<dynamic> getStorageSettings() =>
      Api.get('$messenger/storage-settings');

  static Future<dynamic> getUsersSearch(Object? query) =>
      Api.get('$messenger/users/search?query=$query');

  /// The first people of the directory, so a list is there before anything is typed.
  static Future<dynamic> getUsers() => Api.get('$messenger/users?size=50');

  static Future<dynamic> postAttachments(Object? body, {String? key}) =>
      Api.post('$messenger/attachments', body, key: key);

  static Future<dynamic> getStarred() => Api.get('$messenger/starred');

  static Future<dynamic> getChatsPins(Object? chatId) =>
      Api.get('$messenger/chats/$chatId/pins');

  static Future<dynamic> getChatsPreferences(Object? chatId) =>
      Api.get('$messenger/chats/$chatId/preferences');

  static Future<dynamic> putChatsMute(Object? chatId, [Object? body]) =>
      Api.put('$messenger/chats/$chatId/mute', body);

  static Future<dynamic> putChatsDisappearing(Object? chatId, [Object? body]) =>
      Api.put('$messenger/chats/$chatId/disappearing', body);

  static Future<dynamic> getChatsSearch(Object? chatId, Object? q) =>
      Api.get('$messenger/chats/$chatId/search?q=$q');

  static Future<dynamic> getMessagesChat(
          Object? chatId, Object? page, Object? size) =>
      Api.get('$messenger/messages/chat/$chatId?page=$page&size=$size');

  static Future<dynamic> postChatsRead(Object? chatId, Object? body,
          {String? key}) =>
      Api.post('$messenger/chats/$chatId/read', body, key: key);

  static Future<dynamic> putMessagesById(Object? messageId, [Object? body]) =>
      Api.put('$messenger/messages/$messageId', body);

  static Future<dynamic> postMessagesReply(Object? messageId, Object? body,
          {String? key}) =>
      Api.post('$messenger/messages/$messageId/reply', body, key: key);

  static Future<dynamic> postMessagesForward(Object? messageId, Object? body,
          {String? key}) =>
      Api.post('$messenger/messages/$messageId/forward', body, key: key);

  static Future<dynamic> deleteMessagesReaction(Object? messageId) =>
      Api.delete('$messenger/messages/$messageId/reaction');

  static Future<dynamic> putMessagesReaction(Object? messageId,
          [Object? body]) =>
      Api.put('$messenger/messages/$messageId/reaction', body);

  static Future<dynamic> deleteMessages(Object? messageId, Object? suffix) =>
      Api.delete('$messenger/messages/$messageId$suffix');

  static Future<dynamic> deleteMessagesLocation(Object? messageId) =>
      Api.delete('$messenger/messages/$messageId/location');

  static Future<dynamic> deleteChatsPinsById(Object? chatId, Object? pinId) =>
      Api.delete('$messenger/chats/$chatId/pins/$pinId');

  static Future<dynamic> putChatsPinsById(Object? chatId, Object? pinId,
          [Object? body]) =>
      Api.put('$messenger/chats/$chatId/pins/$pinId', body);

  static Future<dynamic> deleteStarredById(Object? starredId) =>
      Api.delete('$messenger/starred/$starredId');

  static Future<dynamic> putStarredById(Object? starredId, [Object? body]) =>
      Api.put('$messenger/starred/$starredId', body);
}
