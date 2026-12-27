// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/intents.dart';
import '../../../../core/ui/nav.dart';
import '../../../../core/ui/live_refresh.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../social/presentation/widgets/person_panel.dart';
import 'conversation.dart';
import 'extras.dart';
import '../../data/services/live.dart';
import '../widgets/group_form.dart';
import '../widgets/hover_actions.dart';
import '../../data/repositories/chat_list_repository.dart';
import '../widgets/people.dart';
import '../widgets/pills.dart';
import '../widgets/rich.dart';
import '../widgets/stamps.dart';
import 'safety.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/group_repository.dart';

Future<void> openPrivateChat(BuildContext context, String userId) =>
    attempt(context, () async {
      final c = await ChatRepository.postChatsPrivate({'otherUserId': userId});
      String title = 'Chat';
      Object? photo;
      try {
        final other = await ChatRepository.getUsersById(userId);
        title = personName(other);
        if (other is Map) photo = other['profilePictureUrl'];
      } catch (_) {
        // The chat still opens without a name in the title.
      }
      if (!context.mounted) return;
      openConversation(context,
          ChatTarget(chatId: c['id'].toString(), title: title, photo: photo, peerId: userId));
    });

/// The chat Messages has been asked to show.
final chatIntent = ValueNotifier<ChatTarget?>(null);

/// Takes the person to Messages with this chat open and the list beside it.
void openConversation(BuildContext context, ChatTarget target) {
  // A screen with unsaved work stays where it is.
  if (!closeScreens(contentNav)) return;
  Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
  openTab.value = 'Messages';
  chatIntent.value = target;
}

/// Everything the conversation needs to open from a row in the list.
class ChatTarget {
  const ChatTarget(
      {required this.chatId,
      required this.title,
      this.groupId,
      this.peerId,
      this.photo,
      this.online = false,
      this.lastSeen});
  final String chatId, title;

  /// For a group, the group id. For a private chat, the id of the other person.
  final String? groupId, peerId;
  final Object? photo, lastSeen;
  final bool online;
}

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key, this.onOpen, this.selectedId});

  /// Set when the conversation opens beside the list instead of on its own page.
  final ValueChanged<ChatTarget>? onOpen;
  final String? selectedId;
  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 8);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>>? chats;
  String? problem;
  String search = '';
  String kind = 'all';
  int unread = 0;
  ChatFlags flags = const ChatFlags();
  late final Live live = Live(
    queues: const ['messages', 'groups'],
    onEvent: (_) => soon(),
    onConnected: soon,
  );
  Timer? pending;

  @override
  void initState() {
    super.initState();
    load();
    live.start();
  }

  void soon() {
    pending?.cancel();
    pending = Timer(const Duration(milliseconds: 300), load);
  }

  Future<void> load() async {
    try {
      final f = await ChatListRepository.get();
      if (mounted) setState(() => flags = f);
    } catch (_) {
      // Pins and archive are extras. The list works without them.
    }
    try {
      final rows = await ChatRepository.getChats() as List;
      final list = [for (final r in rows) Map<String, dynamic>.from(r)];
      list.sort((a, b) => (b['lastMessageAt'] ?? '')
          .toString()
          .compareTo((a['lastMessageAt'] ?? '').toString()));
      if (mounted) {
        setState(() {
          chats = list;
          problem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
    try {
      final r = await ChatRepository.getNotificationsUnreadCount();
      final n = r is Map ? (r['count'] as num?)?.toInt() ?? 0 : 0;
      if (mounted && n != unread) setState(() => unread = n);
    } catch (_) {
      // The count is a convenience. The list works without it.
    }
  }

  bool isGroup(Map<String, dynamic> c) => c['chatType'] == 'GROUP';

  String title(Map<String, dynamic> c) => isGroup(c)
      ? (c['groupName'] ?? 'Group').toString()
      : personName(c['otherUser']);

  Object? photo(Map<String, dynamic> c) {
    if (isGroup(c)) return c['groupPhotoUrl'];
    final o = c['otherUser'];
    return o is Map ? o['profilePictureUrl'] : null;
  }

  bool online(Map<String, dynamic> c) {
    final o = c['otherUser'];
    return !isGroup(c) && o is Map && o['online'] == true;
  }

  bool hasUnread(Map<String, dynamic> c) =>
      ((c['unreadCount'] ?? 0) as num) > 0 || c['markedUnread'] == true;

  String preview(Map<String, dynamic> c) {
    final m = c['lastMessage'];
    if (m is! Map) return 'No messages yet';
    String body;
    final text = (m['content'] ?? '').toString();
    if (m['deletedForEveryone'] == true) {
      body = 'This message was deleted';
    } else if (text.isNotEmpty) {
      body = text;
    } else {
      switch (m['messageType']) {
        case 'IMAGE':
          body = 'Photo';
        case 'VIDEO':
          body = 'Video';
        case 'VOICE':
          body = 'Voice note';
        case 'LOCATION':
          body = 'Location';
        case 'CALL':
          body = 'Call';
        default:
          body = (m['fileName'] ?? 'Message').toString();
      }
    }
    if (m['senderId'] == Api.user['id']) return 'You: $body';
    if (isGroup(c)) {
      final who = (m['senderName'] ?? '').toString().trim();
      if (who.isNotEmpty) return '${who.split(' ').first}: $body';
    }
    return body;
  }

  ChatTarget target(Map<String, dynamic> c) {
    final o = c['otherUser'];
    return ChatTarget(
      chatId: c['id'].toString(),
      title: title(c),
      groupId: c['groupId']?.toString(),
      peerId: !isGroup(c) && o is Map ? o['id']?.toString() : null,
      photo: photo(c),
      online: online(c),
      lastSeen: o is Map ? o['lastSeen'] : null,
    );
  }

  Future<void> open(ChatTarget t) async {
    final side = widget.onOpen;
    if (side != null) {
      side(t);
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) load();
      });
      return;
    }
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ConversationScreen(
                chatId: t.chatId,
                title: t.title,
                groupId: t.groupId,
                peerId: t.peerId,
                photo: t.photo,
                online: t.online,
                lastSeen: t.lastSeen)));
    load();
  }

  Future<void> chatMenu(Map<String, dynamic> c) async {
    final id = c['id'].toString();
    final pinned = flags.pins.contains(id);
    final archived = flags.archived.contains(id);
    Widget choice(BuildContext s, String value, IconData icon, String text,
            {bool danger = false}) =>
        ListTile(
            leading: Icon(icon, color: danger ? const Color(0xFFE5484D) : null),
            title: Text(text,
                style: danger
                    ? const TextStyle(color: Color(0xFFE5484D))
                    : null),
            onTap: () => Navigator.pop(s, value));
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!archived)
            choice(s, 'pin', Icons.push_pin_outlined,
                pinned ? 'Unpin chat' : 'Pin chat'),
          choice(
              s,
              'archive',
              archived ? Icons.unarchive_outlined : Icons.archive_outlined,
              archived ? 'Unarchive chat' : 'Archive chat'),
          choice(s, 'unread', Icons.mark_chat_unread_outlined, 'Mark as unread'),
          if (!isGroup(c))
            choice(s, 'delete', Icons.delete_outline, 'Delete chat',
                danger: true),
        ]),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'delete') {
      final yes = await confirmPanel(context,
          title: 'Delete this chat?',
          message:
              'It is removed from your list. The other person keeps their copy.',
          confirm: 'Delete');
      if (yes != true || !mounted) return;
    }
    await attempt(context, () async {
      switch (action) {
        case 'pin':
          await ChatListRepository.setPinned(id, !pinned);
        case 'archive':
          await ChatListRepository.setArchived(id, !archived);
          if (mounted) {
            toast(context, archived ? 'Chat unarchived' : 'Chat archived');
          }
        case 'unread':
          await ChatRepository.postChatsUnread(c['id'], {});
        case 'delete':
          await ChatRepository.deleteChatsById(c['id']);
          if (mounted) toast(context, 'Chat deleted');
      }
      await load();
    });
  }

  /// The row that opens the archive, or leads back from it.
  Widget archiveRow(int waiting) => ListTile(
        leading: Icon(
            kind == 'archived' ? Icons.arrow_back : Icons.archive_outlined,
            color: accent),
        title: Text(kind == 'archived' ? 'Back to chats' : 'Archived',
            style: TextStyle(color: strong, fontWeight: FontWeight.w600)),
        trailing: kind == 'archived'
            ? null
            : Text(
                waiting > 0
                    ? '$waiting unread'
                    : '${flags.archived.length}',
                style: TextStyle(color: waiting > 0 ? accent : inkMuted)),
        onTap: () =>
            setState(() => kind = kind == 'archived' ? 'all' : 'archived'),
      );

  Future<void> newChat() async {
    final picked = await pickPeople(context, title: 'New chat');
    if (picked == null || picked.isEmpty || !mounted) return;
    final userId = picked.first['id'].toString();
    await attempt(context, () async {
      final c = await ChatRepository.postChatsPrivate({'otherUserId': userId});
      var name = personName(picked.first);
      Object? pic = picked.first['profilePictureUrl'];
      try {
        final other = await ChatRepository.getUsersById(userId);
        name = personName(other);
        if (other is Map) pic = other['profilePictureUrl'];
      } catch (_) {
        // The name from the search is good enough.
      }
      if (!mounted) return;
      await open(
          ChatTarget(chatId: c['id'].toString(), title: name, photo: pic));
      await load();
    });
  }

  Future<void> newGroup() async {
    final g = await askNewGroup(context);
    if (g == null || !mounted) return;
    await attempt(context, () async {
      final query = Uri(queryParameters: {
        'name': g.name,
        if (g.description.isNotEmpty) 'description': g.description,
        if (g.members.isNotEmpty)
          'memberIds': [for (final p in g.members) p['id'].toString()],
      }).query;
      final made = await GroupRepository.postGroups(query, {});
      if (mounted) {
        await open(ChatTarget(
            chatId: made['chatId'].toString(),
            title: g.name,
            groupId: made['id'].toString()));
        await load();
      }
    });
  }

  Future<void> join() async {
    final v = await ask(context, 'Join a group', ['Invite link or code']);
    if (v == null || v[0].isEmpty || !mounted) return;
    final code = v[0].split('/').where((s) => s.isNotEmpty).last;
    await attempt(context, () async {
      await GroupRepository.postGroupInvitesJoin(Uri.encodeComponent(code), {});
      await load();
      if (mounted) toast(context, 'You are in');
    });
  }

  @override
  void dispose() {
    pending?.cancel();
    live.close();
    super.dispose();
  }

  PopupMenuItem<String> entry(String value, IconData icon, String text) =>
      PopupMenuItem(
          value: value,
          child: Row(children: [
            Icon(icon, size: 20, color: inkMuted),
            SizedBox(width: 12),
            Text(text),
          ]));

  Widget menu() => PopupMenuButton<String>(
        tooltip: 'New',
        offset: Offset(0, 48),
        onSelected: (v) {
          switch (v) {
            case 'chat':
              newChat();
            case 'group':
              newGroup();
            case 'join':
              join();
            case 'blocked':
              openScreen(context, const BlockedScreen());
            case 'reports':
              openScreen(context, const ReportsScreen());
            case 'notifications':
              openScreen(context, const NotificationsScreen())
                  .then((_) => load());
            case 'admin':
              openScreen(context, const MessengerAdminScreen());
            case 'starred':
              openStarred(context);
          }
        },
        itemBuilder: (_) => [
          entry('chat', Icons.edit_outlined, 'New chat'),
          entry('group', Icons.group_add_outlined, 'New group'),
          entry('join', Icons.link, 'Join with a link'),
          PopupMenuDivider(),
          entry('notifications', Icons.notifications_none,
              unread > 0 ? 'Notifications ($unread new)' : 'Notifications'),
          entry('starred', Icons.star_border, 'Starred messages'),
          entry('blocked', Icons.block, 'Blocked people'),
          if (['MODERATOR', 'ADMIN'].contains(Api.user['role']))
            entry('reports', Icons.flag_outlined, 'Reports'),
          if (Api.user['role'] == 'ADMIN')
            entry('admin', Icons.tune, 'Messenger settings'),
        ],
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: mineBubble, shape: BoxShape.circle),
          child: Icon(Icons.add, color: Colors.white),
        ),
      );

  InputDecoration searchLook() {
    final none = OutlineInputBorder(
        borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none);
    return InputDecoration(
      hintText: 'Search chats',
      prefixIcon: Icon(Icons.search, color: inkMuted),
      filled: true,
      fillColor: tint,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(vertical: 13),
      border: none,
      enabledBorder: none,
      focusedBorder: none,
    );
  }

  Widget row(Map<String, dynamic> c) {
    final fresh = hasUnread(c);
    final count = ((c['unreadCount'] ?? 0) as num).toInt();
    final chosen =
        widget.selectedId != null && widget.selectedId == c['id'].toString();
    final name = title(c);
    final pinned = flags.pins.contains(c['id'].toString());
    return HoverActions(
      fg: strong,
      tint: tint,
      onMore: (_) => chatMenu(c),
      child: Material(
      color: chosen ? accent.withValues(alpha: 0.10) : Colors.transparent,
      child: InkWell(
        onTap: () => open(target(c)),
        onLongPress: () => chatMenu(c),
        onSecondaryTap: () => chatMenu(c),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(children: [
            Stack(children: [
              GestureDetector(
                onTap: isGroup(c) || c['otherUser'] is! Map
                    ? null
                    : () => showPerson(context, c['otherUser']['id'].toString(),
                        name: name),
                child:
                    avatar(name, group: isGroup(c), radius: 26, url: photo(c)),
              ),
              if (online(c))
                Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                          color: Color(0xFF2EB67D),
                          shape: BoxShape.circle,
                          border: Border.all(color: surface, width: 2.5)),
                    )),
            ]),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15.5,
                                fontWeight:
                                    fresh ? FontWeight.w800 : FontWeight.w600,
                                color: strong)),
                      ),
                      SizedBox(width: 8),
                      if (pinned) ...[
                        Icon(Icons.push_pin, size: 14, color: inkMuted),
                        SizedBox(width: 4),
                      ],
                      Text(chatListStamp(c['lastMessageAt']),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  fresh ? FontWeight.w700 : FontWeight.w500,
                              color: fresh ? accent : inkMuted)),
                    ]),
                    SizedBox(height: 3),
                    Row(children: [
                      Expanded(
                        child: Text(preview(c),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight:
                                    fresh ? FontWeight.w600 : FontWeight.w400,
                                color: fresh ? strong : inkMuted)),
                      ),
                      if (fresh) ...[
                        SizedBox(width: 8),
                        Container(
                          constraints: BoxConstraints(minWidth: 22),
                          height: 22,
                          padding: EdgeInsets.symmetric(horizontal: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(11)),
                          child: count > 0
                              ? Text(count > 99 ? '99+' : '$count',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700))
                              : SizedBox(width: 6, height: 6),
                        ),
                      ],
                    ]),
                  ]),
            ),
          ]),
        ),
      ),
    ),
    );
  }

  Widget empty(bool nothingAtAll) => Padding(
        padding: EdgeInsets.fromLTRB(32, 56, 32, 32),
        child: Column(children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: accent.withValues(alpha: 0.12)),
            child: Icon(Icons.chat_bubble_outline, size: 38, color: accent),
          ),
          SizedBox(height: 18),
          Text(nothingAtAll ? 'No conversations yet' : 'Nothing matches',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700, color: strong)),
          SizedBox(height: 8),
          Text(
              nothingAtAll
                  ? 'Message someone you know, or create a group.'
                  : 'Try a different name, or clear the filter.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.4, color: inkMuted)),
          if (nothingAtAll) ...[
            SizedBox(height: 20),
            Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  PillButton('New chat',
                      icon: Icons.edit_outlined, onTap: newChat),
                  PillButton('New group',
                      icon: Icons.group_add_outlined,
                      filled: false,
                      onTap: newGroup),
                ]),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final all = chats;
    if (all == null) {
      return Center(
          child: problem == null
              ? const BrandSpinner()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(problem!),
                  const SizedBox(height: 12),
                  PillButton('Try again', onTap: load),
                ]));
    }
    final q = search.trim().toLowerCase();
    bool away(Map<String, dynamic> c) =>
        flags.archived.contains(c['id'].toString());
    final here = all.where((c) => !away(c)).toList();
    final waiting = here.where(hasUnread).length;
    final groups = here.where(isGroup).length;
    final found = [
      for (final c in all)
        // A search looks in the archive too.
        if ((kind == 'archived' ? away(c) : (!away(c) || q.isNotEmpty)) &&
            (kind == 'all' ||
                kind == 'archived' ||
                (kind == 'unread' && hasUnread(c)) ||
                (kind == 'groups' && isGroup(c)) ||
                (kind == 'people' && !isGroup(c))) &&
            (q.isEmpty ||
                title(c).toLowerCase().contains(q) ||
                preview(c).toLowerCase().contains(q)))
          c
    ];
    // Pinned chats come first, the latest pin at the top.
    final rows = [
      for (final id in flags.pins)
        ...found.where((c) => c['id'].toString() == id),
      ...found.where((c) => !flags.pins.contains(c['id'].toString())),
    ];
    final lead = kind == 'archived' ||
        (kind == 'all' && q.isEmpty && all.any(away));
    return Column(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Row(children: [
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => search = v),
              decoration: searchLook(),
            ),
          ),
          SizedBox(width: 10),
          menu(),
        ]),
      ),
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
          children: [
            PillChip('All',
                on: kind == 'all', onTap: () => setState(() => kind = 'all')),
            SizedBox(width: 8),
            PillChip(waiting > 0 ? 'Unread $waiting' : 'Unread',
                on: kind == 'unread',
                onTap: () => setState(() => kind = 'unread')),
            SizedBox(width: 8),
            PillChip('People',
                on: kind == 'people',
                onTap: () => setState(() => kind = 'people')),
            SizedBox(width: 8),
            PillChip(groups > 0 ? 'Groups $groups' : 'Groups',
                on: kind == 'groups',
                onTap: () => setState(() => kind = 'groups')),
          ],
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: load,
          child: rows.isEmpty && !lead
              ? ListView(
                  physics: AlwaysScrollableScrollPhysics(),
                  children: [empty(all.isEmpty)])
              : ListView.builder(
                  physics: AlwaysScrollableScrollPhysics(),
                  itemCount: rows.length + (lead ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (lead && i == 0) {
                      return archiveRow(
                          all.where((c) => away(c) && hasUnread(c)).length);
                    }
                    final c = rows[i - (lead ? 1 : 0)];
                    return Column(children: [
                      row(c),
                      Padding(
                        padding: EdgeInsets.only(left: 86),
                        child:
                            Divider(height: 1, thickness: 1, color: inkLine),
                      ),
                    ]);
                  },
                ),
        ),
      ),
    ]);
  }
}
