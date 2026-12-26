import '../../../../core/network/api.dart';

/// API access for the assistant. Screens call this and never build URLs themselves.
class AssistantRepository {
  static Future<dynamic> getStatus() => Api.get('$ai/ai/status');

  static Future<dynamic> getChats(String search) => Api.get(search.isEmpty
      ? '$ai/ai/chats'
      : '$ai/ai/chats?q=${Uri.encodeQueryComponent(search)}');
  static Future<dynamic> getChat(String id) => Api.get('$ai/ai/chats/$id');
  static Future<dynamic> putChat(String id, Object body) =>
      Api.put('$ai/ai/chats/$id', body);
  static Future<dynamic> deleteChat(String id) =>
      Api.delete('$ai/ai/chats/$id');
  static Future<dynamic> deleteAllChats() => Api.delete('$ai/ai/chats');
  static Future<dynamic> rate(String id, int index, int rating) => Api.post(
      '$ai/ai/chats/$id/rating', {'index': index, 'rating': rating});
  static Future<dynamic> send(Object body) =>
      Api.postSlow('$ai/ai/chats/send', body);
  static Future<dynamic> getRun(String id) => Api.get('$ai/ai/runs/$id');
  static Future<dynamic> stopRun(String id) =>
      Api.post('$ai/ai/runs/$id/stop', {});

  static Future<dynamic> postUpload(String name, List<int> bytes) =>
      Api.uploadJson(
          '$ai/ai/uploads?name=${Uri.encodeQueryComponent(name)}', bytes);
  static Future<dynamic> getThemes() => Api.get('$ai/ai/themes');
  static Future<List<int>> getFile(String id) => Api.bytes('$ai/ai/files/$id');
  static Future<dynamic> postRestyle(String id, Object? body) =>
      Api.post('$ai/ai/files/$id/restyle', body);
  static Future<dynamic> postEmail(Object? body) =>
      Api.postSlow('$ai/ai/emails', body);

  static Future<dynamic> getSettings() => Api.get('$ai/ai/settings');
  static Future<dynamic> putSettings(Object body) =>
      Api.put('$ai/ai/settings', body);
  static Future<dynamic> postLogo(List<int> bytes) =>
      Api.uploadJson('$ai/ai/logo', bytes);
  static Future<dynamic> deleteLogo() => Api.delete('$ai/ai/logo');
  static Future<dynamic> getSchedules() => Api.get('$ai/ai/schedules');
  static Future<dynamic> postSchedule(Object body) =>
      Api.post('$ai/ai/schedules', body);
  static Future<dynamic> deleteSchedule(String id) =>
      Api.delete('$ai/ai/schedules/$id');

  static Future<dynamic> words(List<int> audio) =>
      Api.uploadJson('$ai/ai/speech/words', audio);
  static Future<List<int>> aloud(String text) =>
      Api.postBytes('$ai/ai/speech/aloud', {'text': text});
}
