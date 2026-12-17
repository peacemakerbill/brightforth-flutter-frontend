import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../../../core/network/api.dart';
import '../../../../../core/ui/ui.dart';
import 'call.dart';
import '../../../data/repositories/legacy_chat_repository.dart';

Future<void> openPrivateChat(BuildContext context, String userId) =>
    attempt(context, () async {
      final c = await LegacyChatRepository.postConversations({
        'members': [userId]
      });
      if (!context.mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  ChatScreen(id: c['id'].toString(), title: 'Private chat')));
    });

class ConversationsScreen extends StatelessWidget {
  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader(
        load: () async => await LegacyChatRepository.getConversations() as List,
        empty: 'No conversations yet',
        header: (reload) => Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            icon: const Icon(Icons.group_add_outlined),
            label: const Text('New chat'),
            onPressed: () async {
              final v = await ask(context, 'New chat', [
                'User IDs, separated by commas',
                'Group name (leave empty for a private chat)'
              ]);
              if (v == null || !context.mounted) return;
              await attempt(context, () async {
                await LegacyChatRepository.postConversations({
                  'members': v[0]
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList(),
                  if (v[1].isNotEmpty) 'name': v[1],
                });
                reload();
              });
            },
          ),
        ),
        item: (c, x, reload) {
          final title = x['type'] == 'GROUP'
              ? (x['name'] ?? 'Group').toString()
              : 'Private chat';
          return Card(
            child: ListTile(
              leading: Icon(x['type'] == 'GROUP' ? Icons.groups : Icons.person),
              title: Text(title),
              onTap: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                      builder: (_) =>
                          ChatScreen(id: x['id'].toString(), title: title))),
            ),
          );
        },
      );
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.id, required this.title});
  final String id, title;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final Map<String, Map<String, dynamic>> byId = {};
  WebSocketChannel? channel;
  StreamSubscription? sub;
  Timer? retry;

  @override
  void initState() {
    super.initState();
    load();
    connect();
  }

  Future<void> load() => attempt(context, () async {
        final rows =
            await LegacyChatRepository.getConversationsMessages(widget.id)
                as List;
        if (!mounted) return;
        setState(() {
          for (final r in rows) {
            byId[r['id'].toString()] = Map<String, dynamic>.from(r);
          }
        });
      });

  void connect() {
    final ch = WebSocketChannel.connect(Uri.parse(chatSocket));
    channel = ch;
    ch.ready.then((_) async {
      ch.sink.add(await Api.freshToken());
      load();
    }).catchError((_) {});
    sub = ch.stream.listen((raw) {
      final m = Map<String, dynamic>.from(jsonDecode(raw as String));
      if (m['conversationId'] == widget.id && mounted) {
        setState(() => byId[m['id'].toString()] = m);
      }
    }, onError: (_) => later(), onDone: later);
  }

  void later() {
    if (!mounted || (retry?.isActive ?? false)) return;
    retry = Timer(const Duration(seconds: 3), () {
      sub?.cancel();
      connect();
    });
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    await attempt(context, () async {
      final m = await LegacyChatRepository.postConversationsMessages(
          widget.id, {'clientId': Api.newKey(), 'text': text});
      if (mounted) {
        setState(() => byId[m['id'].toString()] = Map<String, dynamic>.from(m));
      }
    });
  }

  @override
  void dispose() {
    retry?.cancel();
    sub?.cancel();
    channel?.sink.close();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = byId.values.toList()
      ..sort((a, b) =>
          b['createdAt'].toString().compareTo(a['createdAt'].toString()));
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.title),
          backgroundColor: ink,
          foregroundColor: paper,
          actions: [
            IconButton(
                icon: const Icon(Icons.videocam),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            CallScreen(conversationId: widget.id)))),
          ]),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            reverse: true,
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (c, i) {
              final mine = rows[i]['senderId'] == Api.user['id'];
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: BoxDecoration(
                      color: mine ? ink : Colors.white,
                      borderRadius: BorderRadius.circular(16)),
                  child: Text(rows[i]['text'].toString(),
                      style: TextStyle(color: mine ? paper : ink)),
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                  child: TextField(
                      controller: input,
                      onSubmitted: (_) => send(),
                      decoration: const InputDecoration(hintText: 'Message'))),
              IconButton(icon: const Icon(Icons.send), onPressed: send),
            ]),
          ),
        ),
      ]),
    );
  }
}
