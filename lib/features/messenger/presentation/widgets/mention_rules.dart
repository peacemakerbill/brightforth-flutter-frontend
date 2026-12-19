/// The rules for tagging people with @ in a chat. Kept free of widgets so they are easy to test.

final RegExp _token =
    RegExp(r'(^|[^A-Za-z0-9._])@([A-Za-z0-9]+(?:[._][A-Za-z0-9]+)*)');
final RegExp _typing = RegExp(r'(^|\s)@([A-Za-z0-9._]*)$');

/// One @name found in a text: where the @ is, where the name ends, and the name without the @.
class Tag {
  const Tag(this.start, this.end, this.handle);
  final int start, end;
  final String handle;
}

List<Tag> tagsIn(String text) => [
      for (final m in _token.allMatches(text))
        Tag(m.start + m.group(1)!.length, m.end, m.group(2)!),
    ];

/// The people a chat has shown so far, by id and by username, so an @name can become a picture and a tag.
class ChatPeople {
  final Map<String, Map<String, dynamic>> _byId = {};
  final Map<String, String> _byHandle = {};

  void learn(String? id,
      {String name = '', String username = '', String? avatarUrl}) {
    if (id == null || id.isEmpty) return;
    final old = _byId[id];
    final given = name.trim();
    final handle = username.isNotEmpty ? username : (old?['username'] ?? '');
    _byId[id] = {
      'id': id,
      'name': given.isNotEmpty && given != 'Unknown User'
          ? given
          : (old?['name'] ?? 'Member'),
      'username': handle,
      'avatarUrl': avatarUrl ?? old?['avatarUrl'],
    };
    if (handle.toString().isNotEmpty) {
      _byHandle[handle.toString().toLowerCase()] = id;
    }
  }

  /// Learns the sender of each message.
  void learnMessages(Iterable<dynamic> rows) {
    for (final m in rows) {
      if (m is! Map) continue;
      learn(m['senderId']?.toString(),
          name: (m['senderName'] ?? '').toString(),
          username: (m['senderUsername'] ?? '').toString(),
          avatarUrl: m['senderProfilePic']?.toString());
    }
  }

  Map<String, dynamic>? byHandle(String handle) {
    final id = _byHandle[handle.toLowerCase()];
    return id == null ? null : _byId[id];
  }

  /// Up to six people whose username or first or last name starts with [prefix], for the list that opens after an @.
  /// In a group, "everyone" comes first while the prefix still fits the word all.
  List<Map<String, dynamic>> match(String prefix,
      {required String exceptId, bool everyone = false}) {
    final q = prefix.toLowerCase();
    final out = <Map<String, dynamic>>[];
    if (everyone && 'all'.startsWith(q)) {
      out.add({'id': '*', 'name': 'Everyone in this group', 'username': 'all'});
    }
    for (final p in _byId.values) {
      if (p['id'] == exceptId) continue;
      final handle = (p['username'] ?? '').toString();
      if (handle.isEmpty) continue;
      final words = p['name'].toString().toLowerCase().split(' ');
      if (q.isEmpty ||
          handle.toLowerCase().startsWith(q) ||
          words.any((w) => w.startsWith(q))) {
        out.add(p);
      }
    }
    return out.take(6).toList();
  }
}

/// What is being typed after an @ just before the cursor, or null when the cursor is not right after an @name.
String? mentionQuery(String text, int caret) {
  if (caret < 0 || caret > text.length) return null;
  return _typing.firstMatch(text.substring(0, caret))?.group(2);
}

/// Puts @handle where the person was typing after an @, with a space after it. Returns the new text and cursor.
({String text, int caret}) insertMention(
    String text, int caret, String handle) {
  final before = text.substring(0, caret);
  final m = _typing.firstMatch(before);
  if (m == null) return (text: text, caret: caret);
  final start = m.end - m.group(2)!.length - 1;
  final after = text.substring(caret);
  final inserted = after.startsWith(' ') ? '@$handle' : '@$handle ';
  return (
    text: before.substring(0, start) + inserted + after,
    caret: start + inserted.length,
  );
}

/// The ids of the people the text tags, in the order they appear, never [exceptId] and never twice.
List<String> mentionedIds(String text, ChatPeople people, String exceptId) {
  final ids = <String>[];
  for (final t in tagsIn(text)) {
    final id = people.byHandle(t.handle)?['id']?.toString();
    if (id != null && id != exceptId && !ids.contains(id)) ids.add(id);
  }
  return ids;
}

/// True when the text tags the whole group with @all.
bool tagsEveryone(String text) =>
    tagsIn(text).any((t) => t.handle.toLowerCase() == 'all');
