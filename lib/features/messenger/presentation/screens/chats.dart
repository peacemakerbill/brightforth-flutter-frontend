// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'conversation.dart';
import 'extras.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import '../widgets/rich.dart';
import 'safety.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/group_repository.dart';

Future<void> openPrivateChat(BuildContext context, String userId) =>
    attempt(context, () async {
      final c = await ChatRepository.postChatsPrivate({'otherUserId': userId});
      String title = 'Chat';
      try {
        title = personName(await ChatRepository.getUsersById(userId));
      } catch (_) {
        // The chat still opens without a name in the title.
      }
      if (!context.mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ConversationScreen(
                  chatId: c['id'].toString(), title: title)));
    });

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});
  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  List<Map<String, dynamic>>? chats;
  String? problem;
  String filter = '';
  int unread = 0;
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

  String title(Map<String, dynamic> c) => c['chatType'] == 'GROUP'
      ? (c['groupName'] ?? 'Group').toString()
      : personName(c['otherUser']);

  String preview(Map<String, dynamic> c) {
    final m = c['lastMessage'];
    if (m is! Map) return 'No messages yet';
    final text = (m['content'] ?? '').toString();
    if (text.isNotEmpty) return text;
    switch (m['messageType']) {
      case 'IMAGE':
        return 'Photo';
      case 'VIDEO':
        return 'Video';
      case 'VOICE':
        return 'Voice note';
      case 'LOCATION':
        return 'Location';
      case 'CALL':
        return 'Call';
      default:
        return (m['fileName'] ?? 'Message').toString();
    }
  }

  Future<void> open(String chatId, String name, [String? groupId]) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ConversationScreen(
                chatId: chatId, title: name, groupId: groupId)));
    load();
  }

  Future<void> chatMenu(Map<String, dynamic> c) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.mark_chat_unread_outlined),
              title: const Text('Mark as unread'),
              onTap: () => Navigator.pop(s, 'unread')),
          ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete chat'),
              onTap: () => Navigator.pop(s, 'delete')),
        ]),
      ),
    );
    if (action == null || !mounted) return;
    await attempt(context, () async {
      if (action == 'unread') {
        await ChatRepository.postChatsUnread(c['id'], {});
      } else {
        await ChatRepository.deleteChatsById(c['id']);
      }
      await load();
    });
  }

  Future<void> newChat() async {
    final picked = await pickPeople(context, title: 'New chat');
    if (picked == null || picked.isEmpty || !mounted) return;
    await openPrivateChat(context, picked.first['id'].toString());
    load();
  }

  Future<void> newGroup() async {
    final v = await ask(
        context, 'New group', ['Group name', 'Description (optional)']);
    if (v == null || v[0].isEmpty || !mounted) return;
    final picked = await pickPeople(context, title: 'Add people', many: true);
    if (picked == null || !mounted) return;
    await attempt(context, () async {
      final query = Uri(queryParameters: {
        'name': v[0],
        if (v[1].isNotEmpty) 'description': v[1],
        if (picked.isNotEmpty)
          'memberIds': [for (final p in picked) p['id'].toString()],
      }).query;
      final g = await GroupRepository.postGroups(query, {});
      if (mounted) {
        await open(g['chatId'].toString(), v[0], g['id'].toString());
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
                  OutlinedButton(
                      onPressed: load, child: const Text('Try again')),
                ]));
    }
    final rows = [
      for (final c in all)
        if (title(c).toLowerCase().contains(filter.toLowerCase())) c
    ];
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => filter = v),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), hintText: 'Search chats'),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'New',
            icon: Icon(Icons.add_circle, color: accent, size: 36),
            onSelected: (v) {
              switch (v) {
                case 'chat':
                  newChat();
                case 'group':
                  newGroup();
                case 'join':
                  join();
                case 'blocked':
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const BlockedScreen()));
                case 'reports':
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ReportsScreen()));
                case 'notifications':
                  Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const NotificationsScreen()))
                      .then((_) => load());
                case 'admin':
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const MessengerAdminScreen()));
                case 'starred':
                  openStarred(context);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'notifications',
                  child: Text(unread > 0
                      ? 'Notifications ($unread new)'
                      : 'Notifications')),
              if (Api.user['role'] == 'ADMIN')
                const PopupMenuItem(
                    value: 'admin', child: Text('Messenger settings')),
              const PopupMenuItem(
                  value: 'starred', child: Text('Starred messages')),
              const PopupMenuItem(
                  value: 'blocked', child: Text('Blocked people')),
              if (['MODERATOR', 'ADMIN'].contains(Api.user['role']))
                const PopupMenuItem(value: 'reports', child: Text('Reports')),
              const PopupMenuItem(value: 'chat', child: Text('New chat')),
              const PopupMenuItem(value: 'group', child: Text('New group')),
              const PopupMenuItem(
                  value: 'join', child: Text('Join with a link')),
            ],
          ),
        ]),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
                all.isEmpty
                    ? 'No chats yet. Tap the plus to start one.'
                    : 'No chats match that',
                textAlign: TextAlign.center),
          ),
        for (final c in rows)
          Card(
            child: ListTile(
              leading: Stack(children: [
                avatar(title(c), group: c['chatType'] == 'GROUP'),
                if (c['chatType'] != 'GROUP' &&
                    c['otherUser'] is Map &&
                    c['otherUser']['online'] == true)
                  Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                          radius: 7,
                          backgroundColor: surface,
                          child: CircleAvatar(
                              radius: 5, backgroundColor: Colors.green))),
              ]),
              title: Text(title(c),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(preview(c),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: (c['unreadCount'] ?? 0) > 0
                  ? Badge(
                      label: Text('${c['unreadCount']}'),
                      backgroundColor: accent)
                  : null,
              onTap: () =>
                  open(c['id'].toString(), title(c), c['groupId']?.toString()),
              onLongPress: () => chatMenu(c),
            ),
          ),
      ]),
    );
  }
}
