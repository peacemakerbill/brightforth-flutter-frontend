// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'calls.dart';
import 'extras.dart';
import 'group_info.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import '../widgets/rich.dart';
import 'safety.dart';
import '../../data/repositories/chat_repository.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen(
      {super.key, required this.chatId, required this.title, this.groupId});
  final String chatId, title;
  final String? groupId;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  static const pageSize = 50;
  final input = TextEditingController();
  final scroll = ScrollController();
  final Map<String, Map<String, dynamic>> byId = {};
  Map<String, dynamic>? replyTo, editing;
  int pages = 1;
  bool loading = true, more = false, sending = false, otherTyping = false;
  String? problem;
  Timer? pending, typingOff;
  DateTime lastTyping = DateTime.fromMillisecondsSinceEpoch(0);
  int request = 0;
  late final Live live = Live(
    queues: const [
      'messages',
      'reactions',
      'read-receipts',
      'typing',
      'locations'
    ],
    onEvent: onLive,
    onConnected: soon,
  );

  @override
  void initState() {
    super.initState();
    load();
    live.start();
  }

  void onLive(LiveEvent e) {
    if (!mounted) return;
    if (e.queue == 'typing') {
      if (e.body is Map && e.body['chatId'] == widget.chatId) {
        typingOff?.cancel();
        setState(() => otherTyping = true);
        typingOff = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => otherTyping = false);
        });
      }
      return;
    }
    soon();
  }

  void soon() {
    pending?.cancel();
    pending = Timer(const Duration(milliseconds: 250), load);
  }

  Future<void> load() async {
    final mine = ++request;
    try {
      final fresh = <String, Map<String, dynamic>>{};
      var full = false;
      for (var page = 0; page < pages; page++) {
        final rows =
            await ChatRepository.getMessagesChat(widget.chatId, page, pageSize)
                as List;
        for (final r in rows) {
          fresh[r['id'].toString()] = Map<String, dynamic>.from(r);
        }
        full = rows.length >= pageSize;
      }
      if (!mounted || mine != request) return;
      setState(() {
        byId
          ..clear()
          ..addAll(fresh);
        more = full;
        loading = false;
        problem = null;
      });
      ChatRepository.postChatsRead(widget.chatId, {})
          .then((_) {}, onError: (_) {});
    } catch (e) {
      if (!mounted || mine != request) return;
      setState(() {
        loading = false;
        problem = Api.message(e);
      });
    }
  }

  void typed(String text) {
    if (widget.groupId != null || text.isEmpty) return;
    final now = DateTime.now();
    if (now.difference(lastTyping) < const Duration(seconds: 2)) return;
    lastTyping = now;
    live.typing(widget.chatId);
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      final edit = editing;
      final reply = replyTo;
      if (edit != null) {
        await ChatRepository.putMessagesById(edit['id'], {'content': text});
      } else if (reply != null) {
        await ChatRepository.postMessagesReply(
            reply['id'], {'chatId': widget.chatId, 'content': text});
      } else {
        await ChatRepository.postMessages(
            {'chatId': widget.chatId, 'content': text});
      }
      if (!mounted) return;
      input.clear();
      setState(() {
        editing = null;
        replyTo = null;
      });
      await load();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> attach() async {
    final file = await openFile();
    if (file == null || !mounted || sending) return;
    setState(() => sending = true);
    try {
      final form = FormData.fromMap({
        'chatId': widget.chatId,
        'file': MultipartFile.fromBytes(await file.readAsBytes(),
            filename: file.name),
      });
      final up = await ChatRepository.postAttachments(form);
      final body = {
        'chatId': widget.chatId,
        'attachmentId': up['attachmentId'],
        if (input.text.trim().isNotEmpty) 'content': input.text.trim(),
      };
      final reply = replyTo;
      if (reply == null) {
        await ChatRepository.postMessages(body);
      } else {
        await ChatRepository.postMessagesReply(reply['id'], body);
      }
      if (!mounted) return;
      input.clear();
      setState(() => replyTo = null);
      await load();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> react(Map<String, dynamic> m, String emoji) =>
      attempt(context, () async {
        final reactions = m['reactions'];
        final who = reactions is Map ? reactions[emoji] : null;
        if (who is List && who.contains(Api.user['id'])) {
          await ChatRepository.deleteMessagesReaction(m['id']);
        } else {
          await ChatRepository.putMessagesReaction(m['id'], {'emoji': emoji});
        }
        await load();
      });

  Future<void> remove(Map<String, dynamic> m, {required bool everyone}) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(everyone ? 'Delete for everyone?' : 'Delete for you?'),
        content: Text(everyone
            ? 'Nobody in this chat will be able to see it.'
            : 'It stays visible to the other people in this chat.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await attempt(context, () async {
      await ChatRepository.deleteMessages(m['id'], everyone ? '' : '/me');
      await load();
    });
  }

  void menu(Map<String, dynamic> m) {
    final mine = m['senderId'] == Api.user['id'];
    final gone = m['deletedForEveryone'] == true;
    final text = (m['content'] ?? '').toString();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!gone)
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final e in const [
                '\u{1F44D}',
                '\u{2764}\u{FE0F}',
                '\u{1F602}',
                '\u{1F62E}',
                '\u{1F622}',
                '\u{1F64F}'
              ])
                IconButton(
                  icon: Text(e, style: const TextStyle(fontSize: 26)),
                  onPressed: () {
                    Navigator.pop(c);
                    react(m, e);
                  },
                ),
            ]),
          if (!gone && m['location'] is Map)
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: const Text('Open in maps'),
              onTap: () {
                Navigator.pop(c);
                launchUrl(
                    Uri.parse(
                        'https://www.google.com/maps?q=${m['location']['latitude']},${m['location']['longitude']}'),
                    mode: LaunchMode.externalApplication);
              },
            ),
          if (!gone &&
              mine &&
              m['location'] is Map &&
              m['location']['active'] == true)
            ListTile(
              leading: const Icon(Icons.location_off_outlined),
              title: const Text('Stop sharing my location'),
              onTap: () {
                Navigator.pop(c);
                attempt(context, () async {
                  LocationSharing.stopTimer(m['id'].toString());
                  await ChatRepository.deleteMessagesLocation(m['id']);
                  await load();
                });
              },
            ),
          if (!gone)
            ListTile(
              leading: const Icon(Icons.push_pin_outlined),
              title: const Text('Pin or unpin'),
              onTap: () {
                Navigator.pop(c);
                attempt(context, () async {
                  final pins =
                      await ChatRepository.getChatsPins(widget.chatId) as List;
                  if (pins.any((p) => p['id'] == m['id'])) {
                    await ChatRepository.deleteChatsPinsById(
                        widget.chatId, m['id']);
                    if (mounted) toast(context, 'Unpinned');
                  } else {
                    await ChatRepository.putChatsPinsById(
                        widget.chatId, m['id'], {});
                    if (mounted) toast(context, 'Pinned');
                  }
                });
              },
            ),
          if (!gone)
            ListTile(
              leading: const Icon(Icons.star_border),
              title: const Text('Star or unstar'),
              onTap: () {
                Navigator.pop(c);
                attempt(context, () async {
                  final stars = await ChatRepository.getStarred() as List;
                  if (stars.any((s) => s['id'] == m['id'])) {
                    await ChatRepository.deleteStarredById(m['id']);
                    if (mounted) toast(context, 'Removed from starred');
                  } else {
                    await ChatRepository.putStarredById(m['id'], {});
                    if (mounted) toast(context, 'Starred');
                  }
                });
              },
            ),
          if (!gone && !mine)
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Report'),
              onTap: () {
                Navigator.pop(c);
                report(context, 'MESSAGE', m['id'].toString());
              },
            ),
          if (!gone)
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(c);
                setState(() {
                  editing = null;
                  replyTo = m;
                });
              },
            ),
          if (!gone && mine && m['editableUntil'] != null && text.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(c);
                setState(() {
                  replyTo = null;
                  editing = m;
                  input.text = text;
                });
              },
            ),
          ListTile(
            leading: const Icon(Icons.visibility_off_outlined),
            title: const Text('Delete for me'),
            onTap: () {
              Navigator.pop(c);
              remove(m, everyone: false);
            },
          ),
          if (!gone && mine)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete for everyone'),
              onTap: () {
                Navigator.pop(c);
                remove(m, everyone: true);
              },
            ),
        ]),
      ),
    );
  }

  Future<void> openLink(String url) async {
    final ok =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) toast(context, 'Could not open that');
  }

  String clock(dynamic iso) {
    final t = DateTime.tryParse((iso ?? '').toString());
    if (t == null) return '';
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Widget bubble(Map<String, dynamic> m) {
    final mine = m['senderId'] == Api.user['id'];
    final gone = m['deletedForEveryone'] == true;
    final fg = mine ? paper : strong;
    final text = (m['content'] ?? '').toString();
    final url = m['mediaUrl']?.toString();
    final place = m['location'];
    final preview = m['replyPreview'];
    final reactions = m['reactions'];
    final readers = m['readBy'];
    final read = readers is List && readers.any((id) => id != Api.user['id']);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => menu(m),
        onSecondaryTap: () => menu(m),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
              color: mine ? mineBubble : surface,
              borderRadius: BorderRadius.circular(16)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.groupId != null && !mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text((m['senderName'] ?? '').toString(),
                    style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            if (preview is Map && !gone)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: fg.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border(left: BorderSide(color: accent, width: 3))),
                child: Text((preview['content'] ?? 'Attachment').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontSize: 12)),
              ),
            if (gone)
              Text('This message was deleted',
                  style: TextStyle(
                      color: fg.withValues(alpha: 0.6),
                      fontStyle: FontStyle.italic))
            else ...[
              if (url != null && m['messageType'] == 'IMAGE')
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: () => openLink(url),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: Image.network(url,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) => Padding(
                                padding: const EdgeInsets.all(16),
                                child: Icon(Icons.broken_image_outlined,
                                    color: fg))),
                      ),
                    ),
                  ),
                )
              else if (url != null && m['messageType'] == 'VOICE')
                AudioBubble(url: url, color: fg)
              else if (url != null &&
                  m['messageType'] == 'VIDEO' &&
                  (kIsWeb ||
                      defaultTargetPlatform == TargetPlatform.android ||
                      defaultTargetPlatform == TargetPlatform.iOS ||
                      defaultTargetPlatform == TargetPlatform.macOS))
                VideoBubble(url: url)
              else if (url != null)
                InkWell(
                  onTap: () => openLink(url),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                          m['messageType'] == 'VIDEO'
                              ? Icons.play_circle_outline
                              : m['messageType'] == 'VOICE'
                                  ? Icons.mic_none
                                  : Icons.insert_drive_file_outlined,
                          color: accent),
                      const SizedBox(width: 8),
                      Flexible(
                          child: Text((m['fileName'] ?? 'File').toString(),
                              style: TextStyle(
                                  color: fg,
                                  decoration: TextDecoration.underline,
                                  decorationColor: fg))),
                    ]),
                  ),
                ),
              if (place is Map)
                InkWell(
                  onTap: () => openLink(
                      'https://www.google.com/maps?q=${place['latitude']},${place['longitude']}'),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.location_on, color: accent),
                      const SizedBox(width: 6),
                      Flexible(
                          child: Text(
                              place['live'] == true
                                  ? (place['active'] == true
                                      ? 'Live location'
                                      : 'Live location ended')
                                  : (place['label'] ?? 'Open location')
                                      .toString(),
                              style: TextStyle(color: fg))),
                    ]),
                  ),
                ),
              if (text.isNotEmpty && place is! Map)
                Text(text, style: TextStyle(color: fg)),
            ],
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(
                  '${clock(m['createdAt'])}${m['editedAt'] != null && !gone ? '  edited' : ''}',
                  style: TextStyle(
                      color: fg.withValues(alpha: 0.55), fontSize: 11)),
              if (mine && !gone) ...[
                const SizedBox(width: 4),
                Icon(read ? Icons.done_all : Icons.done,
                    size: 14,
                    color: read ? accent : fg.withValues(alpha: 0.55)),
              ],
            ]),
            if (reactions is Map && reactions.isNotEmpty && !gone)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(spacing: 4, runSpacing: 4, children: [
                  for (final e in reactions.entries)
                    InkWell(
                      onTap: () => react(m, e.key.toString()),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                            color: fg.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12)),
                        child: Text('${e.key} ${(e.value as List).length}',
                            style: TextStyle(color: fg, fontSize: 12)),
                      ),
                    ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  void dispose() {
    pending?.cancel();
    typingOff?.cancel();
    live.close();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = byId.values.toList()
      ..sort((a, b) => (b['createdAt'] ?? '')
          .toString()
          .compareTo((a['createdAt'] ?? '').toString()));
    final banner = editing ?? replyTo;
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          avatar(widget.title, group: widget.groupId != null, radius: 17),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16)),
              if (otherTyping)
                Text('typing...',
                    style: TextStyle(fontSize: 12, color: accent)),
            ]),
          ),
        ]),
        actions: [
          IconButton(
            tooltip: 'Voice call',
            icon: const Icon(Icons.call_outlined),
            onPressed: () => startCall(context, widget.chatId, video: false),
          ),
          IconButton(
            tooltip: 'Video call',
            icon: const Icon(Icons.videocam_outlined),
            onPressed: () => startCall(context, widget.chatId, video: true),
          ),
          ChatTools(chatId: widget.chatId),
          if (widget.groupId == null) ChatSafetyMenu(chatId: widget.chatId),
          if (widget.groupId != null)
            IconButton(
              tooltip: 'Group info',
              icon: const Icon(Icons.info_outline),
              onPressed: () async {
                final left = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            GroupInfoScreen(groupId: widget.groupId!)));
                if (left == true && context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: loading
              ? const Center(child: BrandSpinner())
              : rows.isEmpty
                  ? Center(child: Text(problem ?? 'Say hello'))
                  : ListView.builder(
                      controller: scroll,
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: rows.length + (more ? 1 : 0),
                      itemBuilder: (c, i) => i == rows.length
                          ? Center(
                              child: TextButton(
                                  onPressed: () {
                                    pages++;
                                    load();
                                  },
                                  child: const Text('Older messages')))
                          : bubble(rows[i]),
                    ),
        ),
        if (banner != null)
          Container(
            color: surface,
            padding: const EdgeInsets.only(left: 16),
            child: Row(children: [
              Icon(editing != null ? Icons.edit_outlined : Icons.reply,
                  size: 18, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    editing != null
                        ? 'Editing your message'
                        : 'Replying to: ${(banner['content'] ?? banner['fileName'] ?? 'message')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  if (editing != null) input.clear();
                  editing = null;
                  replyTo = null;
                }),
              ),
            ]),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              IconButton(
                  tooltip: 'Attach a file',
                  icon: const Icon(Icons.attach_file),
                  onPressed: sending || editing != null ? null : attach),
              if (editing == null)
                VoiceButton(chatId: widget.chatId, onSent: load),
              if (editing == null)
                LocationButton(chatId: widget.chatId, onSent: load),
              Expanded(
                child: TextField(
                  controller: input,
                  minLines: 1,
                  maxLines: 5,
                  onChanged: typed,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => send(),
                  decoration: const InputDecoration(hintText: 'Message'),
                ),
              ),
              IconButton(
                  tooltip: 'Send',
                  icon: sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.send, color: accent),
                  onPressed: sending ? null : send),
            ]),
          ),
        ),
      ]),
    );
  }
}
