import '../../../../core/network/api.dart';

/// API access for this feature. Screens and widgets call this and never build URLs themselves.
class SafetyRepository {
  static Future<dynamic> postReports(Object? body, {String? key}) =>
      Api.post('$messenger/reports', body, key: key);

  static Future<dynamic> getBlocksChatById(Object? chatId) =>
      Api.get('$messenger/blocks/chat/$chatId');

  static Future<dynamic> deleteBlocksById(Object? blockId) =>
      Api.delete('$messenger/blocks/$blockId');

  static Future<dynamic> putBlocksById(Object? blockId, [Object? body]) =>
      Api.put('$messenger/blocks/$blockId', body);

  static Future<dynamic> getBlocks() => Api.get('$messenger/blocks');

  static Future<dynamic> postModerationReportsById(
          Object? reportId, Object? body,
          {String? key}) =>
      Api.post('$messenger/moderation/reports/$reportId', body, key: key);

  static Future<dynamic> getModerationReports() =>
      Api.get('$messenger/moderation/reports');
}
