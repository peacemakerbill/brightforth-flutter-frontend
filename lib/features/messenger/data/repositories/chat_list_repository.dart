import '../../../../core/network/api.dart';

/// Which chats are pinned or archived, and how many may be pinned.
class ChatFlags {
  const ChatFlags({this.pins = const [], this.archived = const {}, this.maxPins = 5});

  /// Newest pin first.
  final List<String> pins;
  final Set<String> archived;
  final int maxPins;

  factory ChatFlags.from(dynamic r) {
    if (r is! Map) return const ChatFlags();
    return ChatFlags(
      pins: [for (final id in (r['pins'] as List? ?? [])) '$id'],
      archived: {for (final id in (r['archived'] as List? ?? [])) '$id'},
      maxPins: r['maxPins'] is num ? (r['maxPins'] as num).toInt() : 5,
    );
  }
}

class ChatListRepository {
  static const _base = '$messenger/chat-list';

  static Future<ChatFlags> get() async => ChatFlags.from(await Api.get(_base));

  static Future<ChatFlags> setPinned(String chatId, bool on) async =>
      ChatFlags.from(on
          ? await Api.put('$_base/$chatId/pin')
          : await Api.delete('$_base/$chatId/pin'));

  static Future<ChatFlags> setArchived(String chatId, bool on) async =>
      ChatFlags.from(on
          ? await Api.put('$_base/$chatId/archive')
          : await Api.delete('$_base/$chatId/archive'));

  static Future<int> maxPins() async =>
      ((await Api.get('$messenger/admin/chat-list'))['maxPins'] as num).toInt();

  static Future<void> setMaxPins(int n) =>
      Api.put('$messenger/admin/chat-list', {'maxPins': n});
}
