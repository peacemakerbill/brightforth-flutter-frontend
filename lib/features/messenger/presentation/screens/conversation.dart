// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/compress/compressor.dart';
import '../../../../core/editor/photo_editor.dart';
import '../../../../core/editor/status_form.dart';
import '../../../../core/editor/video_edit.dart';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, TextSelection;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/emoji/emoji.dart';
import '../../../../core/network/api.dart';
import '../../../../core/services/sounds.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../social/presentation/widgets/person_panel.dart';
import '../../data/repositories/group_repository.dart';
import 'calls.dart';
import 'extras.dart';
import 'group_info.dart';
import '../../data/services/live.dart';
import '../widgets/chat_look.dart';
import '../widgets/forward.dart';
import '../widgets/hover_actions.dart';
import '../widgets/mention_rules.dart';
import '../widgets/mentions.dart';
import '../widgets/people.dart';
import '../widgets/pills.dart';
import '../widgets/rich.dart';
import '../widgets/stamps.dart';
import 'safety.dart';
import '../../data/repositories/chat_repository.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen(
      {super.key,
      required this.chatId,
      required this.title,
      this.groupId,
      this.peerId,
      this.photo,
      this.online = false,
      this.lastSeen,
      this.onClose});
  final String chatId, title;

  /// For a group, the group id. For a private chat, the id of the other person.
  final String? groupId, peerId;

  /// What the chat list knows about the other person: their picture and when they were last seen.
  final Object? photo, lastSeen;
  final bool online;

  /// Set when the conversation sits beside the chat list instead of on a page of its own.
  final VoidCallback? onClose;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 8);

  @override
  Future<void> liveReload() => load();

  static const pageSize = 50;
  final input = TextEditingController();
  final scroll = ScrollController();
  final ChatPeople people = ChatPeople();
  List<Map<String, dynamic>> picks = [];

  /// Where the pointer last pressed, so a reaction can pop up from there.
  Offset pointer = Offset.zero;
  bool emojiOpen = false;
  final Map<String, Map<String, dynamic>> byId = {};
  Map<String, dynamic>? replyTo, editing;
  int pages = 1;
  bool loading = true, more = false, sending = false, otherTyping = false;
  bool away = false;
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
    scroll.addListener(watch);
    people.learn(myUserId,
        name: myDisplayName(),
        username: (Api.user['username'] ?? '').toString(),
        avatarUrl: MyPicture.url.value?.toString());
    load();
    loadPeople();
    live.start();
    Sounds.prefs.addListener(restyle);
    Sounds.openChat = widget.chatId;
  }

  void restyle() {
    if (mounted) setState(() {});
  }

  void watch() {
    final far = scroll.hasClients && scroll.offset > 600;
    if (far != away && mounted) setState(() => away = far);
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
      people.learnMessages(fresh.values);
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
      final tags = tagsFor(text);
      if (edit != null) {
        await ChatRepository.putMessagesById(
            edit['id'], {'content': text, ...tags});
      } else if (reply != null) {
        await ChatRepository.postMessagesReply(
            reply['id'], {'chatId': widget.chatId, 'content': text, ...tags});
      } else {
        await ChatRepository.postMessages(
            {'chatId': widget.chatId, 'content': text, ...tags});
      }
      if (edit == null) Sounds.sent();
      if (!mounted) return;
      input.clear();
      setState(() {
        editing = null;
        replyTo = null;
        picks = [];
      });
      await load();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  String get myUserId => (Api.user['id'] ?? '').toString();

  void learnPerson(dynamic p) {
    if (p is! Map) return;
    people.learn(p['id']?.toString(),
        name: personName(p),
        username: (p['username'] ?? '').toString(),
        avatarUrl: p['profilePictureUrl']?.toString());
  }

  /// The people of this chat, so an @name can be tagged and shown as a picture. Names are also learned from the messages.
  Future<void> loadPeople() async {
    try {
      final gid = widget.groupId;
      final pid = widget.peerId;
      if (gid != null) {
        final g = await GroupRepository.getGroupsById(gid);
        if (g is Map) {
          for (final m in (g['members'] as List?) ?? const []) {
            learnPerson(m);
          }
        }
      } else if (pid != null) {
        learnPerson(await ChatRepository.getUsersById(pid));
      }
    } catch (_) {
      // Names are also learned from the messages themselves.
    }
    if (mounted) setState(() {});
  }

  /// The people and the group the text tags with @, in the form the server wants.
  Map<String, dynamic> tagsFor(String text) => {
        'mentionedUserIds': mentionedIds(text, people, myUserId),
        if (widget.groupId != null) 'mentionAll': tagsEveryone(text),
      };

  /// Opens the list of people when the cursor sits right after an @, and closes it otherwise.
  void watchMention() {
    final sel = input.selection;
    final caret = sel.isValid ? sel.baseOffset : input.text.length;
    final q = mentionQuery(input.text, caret);
    final next = q == null
        ? <Map<String, dynamic>>[]
        : people.match(q, exceptId: myUserId, everyone: widget.groupId != null);
    if (next.isEmpty && picks.isEmpty) return;
    setState(() => picks = next);
  }

  void chooseMention(Map<String, dynamic> p) {
    final sel = input.selection;
    final caret = sel.isValid ? sel.baseOffset : input.text.length;
    final r = insertMention(input.text, caret, p['username'].toString());
    input.value = input.value.copyWith(
        text: r.text, selection: TextSelection.collapsed(offset: r.caret));
    setState(() => picks = []);
  }

  Widget mentionBar() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 240),
          decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: inkLine)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: [
                for (final p in picks)
                  InkWell(
                    onTap: () => chooseMention(p),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Row(children: [
                        p['id'] == '*'
                            ? avatar('', group: true, radius: 16)
                            : avatar(p['name'].toString(),
                                radius: 16, url: p['avatarUrl']),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(p['name'].toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600, color: strong)),
                        ),
                        const SizedBox(width: 8),
                        Text('@${p['username']}',
                            style: TextStyle(color: inkMuted, fontSize: 13)),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

  Future<void> attach() async {
    final file = await openFile();
    if (file == null || !mounted || sending) return;
    var name = file.name;
    List<int> bytes = await file.readAsBytes();
    if (isEditablePicture(name)) {
      if (!mounted) return;
      final made = await openPhotoEditor(context,
          source: Uint8List.fromList(bytes), name: name, done: 'Send');
      if (made == null || !mounted) return;
      name = made.name;
      bytes = made.bytes;
    } else if (isEditableVideo(name) &&
        bytes.length <= 500 * 1024 * 1024) {
      if (!mounted) return;
      try {
        final made = await openVideoEditor(context, file, done: 'Send');
        if (made == null || !mounted) return;
        name = made.name;
        bytes = made.bytes;
      } catch (e) {
        if (mounted) toast(context, Api.message(e));
        return;
      }
    }
    if (!mounted) return;
    final out =
        await fitForSending(context, Uint8List.fromList(bytes), name);
    if (out == null || !mounted) return;
    setState(() => sending = true);
    try {
      final form = FormData.fromMap({
        'chatId': widget.chatId,
        'file': MultipartFile.fromBytes(out.bytes, filename: out.name),
      });
      final up = await ChatRepository.postAttachments(form);
      final body = {
        'chatId': widget.chatId,
        'attachmentId': up['attachmentId'],
        if (input.text.trim().isNotEmpty) 'content': input.text.trim(),
        if (input.text.trim().isNotEmpty) ...tagsFor(input.text.trim()),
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
          if (mounted) showReactionBurst(context, emoji, pointer);
          await ChatRepository.putMessagesReaction(m['id'], {'emoji': emoji});
        }
        await load();
      });

  Future<void> remove(Map<String, dynamic> m, {required bool everyone}) =>
      attempt(context, () async {
        await ChatRepository.deleteMessages(m['id'], everyone ? '' : '/me');
        await load();
      });

  /// Asks who the message should disappear for, then deletes it.
  Future<void> askDelete(Map<String, dynamic> m,
      {required bool mine, required bool gone}) async {
    final everyone = mine && !gone;
    final choice = await showPanel<String>(context,
        title: 'Delete message',
        subtitle: everyone
            ? 'Choose who this message disappears for.'
            : 'It is removed from your view. Other people in this chat still see it.',
        icon: Icons.delete_outline,
        maxWidth: 400,
        builder: (c) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (everyone)
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: coral),
                    onPressed: () => Navigator.pop(c, 'everyone'),
                    child: Text('Delete for everyone')),
              if (everyone) SizedBox(height: 10),
              OutlinedButton(
                  onPressed: () => Navigator.pop(c, 'me'),
                  child: Text('Delete for me')),
              SizedBox(height: 6),
              TextButton(
                  onPressed: () => Navigator.pop(c), child: Text('Cancel')),
            ]));
    if (choice == null || !mounted) return;
    await remove(m, everyone: choice == 'everyone');
  }

  /// The menu of a message: react with any emoji, reply, forward, copy, edit, pin, star, report and delete.
  void menu(Map<String, dynamic> m) {
    final mine = m['senderId'] == Api.user['id'];
    final gone = m['deletedForEveryone'] == true;
    final text = (m['content'] ?? '').toString();
    final reactions = m['reactions'];
    String? chosen;
    if (reactions is Map) {
      for (final e in reactions.entries) {
        final who = e.value;
        if (who is List && who.contains(Api.user['id'])) {
          chosen = e.key.toString();
        }
      }
    }
    const quick = [
      '\u{1F44D}',
      '\u{2764}\u{FE0F}',
      '\u{1F602}',
      '\u{1F62E}',
      '\u{1F622}',
      '\u{1F64F}',
    ];
    showPanel<void>(context,
        title: 'Message',
        icon: Icons.chat_bubble_outline,
        maxWidth: 400, builder: (c) {
      Widget item(IconData icon, String label, VoidCallback run,
              {bool danger = false}) =>
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 6),
            leading: Icon(icon, color: danger ? coral : strong),
            title: Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: danger ? coral : strong)),
            onTap: () {
              Navigator.pop(c);
              run();
            },
          );
      return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!gone)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final e in quick)
                        InkResponse(
                          radius: 26,
                          onTap: () {
                            Navigator.pop(c);
                            react(m, e);
                          },
                          child: Container(
                            padding: EdgeInsets.all(3),
                            decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: chosen == e
                                    ? accent.withValues(alpha: 0.2)
                                    : Colors.transparent),
                            child: AnimatedEmoji(e, size: 36),
                          ),
                        ),
                      InkResponse(
                        radius: 26,
                        onTap: () async {
                          Navigator.pop(c);
                          final e = await pickEmoji(context);
                          if (e != null && mounted) react(m, e);
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle, color: tint),
                          child: Icon(Icons.add, color: inkMuted),
                        ),
                      ),
                    ]),
              ),
            if (!gone)
              item(Icons.reply, 'Reply', () {
                setState(() {
                  editing = null;
                  replyTo = m;
                });
              }),
            if (!gone && m['messageType'] != 'CALL')
              item(Icons.shortcut, 'Forward', () => forwardMessage(context, m)),
            if (!gone && text.isNotEmpty)
              item(Icons.copy_outlined, 'Copy', () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (mounted) toast(context, 'Copied');
              }),
            if (!gone && mine && m['editableUntil'] != null && text.isNotEmpty)
              item(Icons.edit_outlined, 'Edit', () {
                setState(() {
                  replyTo = null;
                  editing = m;
                  input.text = text;
                });
              }),
            if (!gone && m['location'] is Map)
              item(Icons.map_outlined, 'Open in maps', () {
                launchUrl(
                    Uri.parse(
                        'https://www.google.com/maps?q=${m['location']['latitude']},${m['location']['longitude']}'),
                    mode: LaunchMode.externalApplication);
              }),
            if (!gone &&
                mine &&
                m['location'] is Map &&
                m['location']['active'] == true)
              item(Icons.location_off_outlined, 'Stop sharing my location', () {
                attempt(context, () async {
                  LocationSharing.stopTimer(m['id'].toString());
                  await ChatRepository.deleteMessagesLocation(m['id']);
                  await load();
                });
              }),
            if (!gone)
              item(Icons.push_pin_outlined, 'Pin or unpin', () {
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
              }),
            if (!gone)
              item(Icons.star_border, 'Star or unstar', () {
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
              }),
            if (!gone && !mine)
              item(Icons.flag_outlined, 'Report', () {
                report(context, 'MESSAGE', m['id'].toString());
              }),
            item(Icons.delete_outline, 'Delete',
                () => askDelete(m, mine: mine, gone: gone),
                danger: true),
          ]);
    });
  }

  Future<void> openLink(String url) async {
    final ok =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) toast(context, 'Could not open that');
  }

  String clock(dynamic iso) {
    final t = chatTime(iso);
    return t == null ? '' : chatClock(t);
  }

  String sizeText(Object? v) {
    final n = v is num ? v.toDouble() : double.tryParse('$v');
    if (n == null || n <= 0) return '';
    if (n < 1024) return '${n.round()} B';
    if (n < 1024 * 1024) return '${(n / 1024).round()} KB';
    return '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  /// True when two messages belong together: the same person, close in time, on the same day.
  bool sameRun(Map<String, dynamic> older, Map<String, dynamic> newer) {
    if (older['senderId'] != newer['senderId']) return false;
    final a = chatTime(older['createdAt']), b = chatTime(newer['createdAt']);
    if (a == null || b == null) return false;
    return sameCalendarDay(a, b) && b.difference(a).inMinutes.abs() < 5;
  }

  Widget dayChip(String label) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
              color: chatColors().theirs.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(9)),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: chatColors().ink.withValues(alpha: 0.65))),
        ),
      );

  Widget attachmentCard(
          {required IconData icon,
          required String name,
          String? detail,
          required Color fg,
          required VoidCallback onTap}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: fg.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: fg.withValues(alpha: 0.16)),
                child: Icon(icon, color: fg, size: 20),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: fg,
                              fontSize: 14,
                              fontWeight: FontWeight.w600)),
                      if (detail != null && detail.isNotEmpty)
                        Text(detail,
                            style: TextStyle(
                                color: fg.withValues(alpha: 0.6),
                                fontSize: 11.5)),
                    ]),
              ),
            ]),
          ),
        ),
      );

  /// True for a message sent a moment ago, so a big emoji in it plays once.
  bool justSent(Map<String, dynamic> m) {
    final t = chatTime(m['createdAt']);
    return t != null && DateTime.now().difference(t).inSeconds.abs() < 10;
  }

  /// The line a call leaves in the chat, with a way to call straight back.
  Widget callCard(Map<String, dynamic> m, bool mine, ChatColors c) {
    final said = (m['content'] ?? '').toString();
    final call = m['call'];
    final video = (call is Map && call['type'] == 'VIDEO') ||
        said.toLowerCase().contains('video');
    final missed = said.startsWith('Missed');
    final declined = said.endsWith('declined');
    final live = said.startsWith('Calling') || said.startsWith('Ongoing');
    final bad = missed || declined;
    final title = missed && mine
        ? 'No answer'
        : (bad || live
            ? said
            : '${mine ? 'Outgoing' : 'Incoming'} ${video ? 'video' : 'voice'} call');
    final length = !bad && !live && said.contains(', ')
        ? said.split(', ').last
        : (video ? 'Video' : 'Voice');
    final color = bad ? const Color(0xFFE5484D) : c.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: color.withValues(alpha: 0.14)),
            child: Icon(
                missed && !mine
                    ? Icons.call_missed
                    : (mine ? Icons.call_made : Icons.call_received),
                color: color,
                size: 20),
          ),
          const SizedBox(width: 10),
          Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: TextStyle(
                        color: c.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600)),
                Text(length,
                    style: TextStyle(
                        color: c.ink.withValues(alpha: 0.6), fontSize: 12)),
              ]),
        ]),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => startCall(context, widget.chatId, video: video),
          style: TextButton.styleFrom(
              foregroundColor: c.accent,
              backgroundColor: c.accent.withValues(alpha: 0.12),
              shape: const StadiumBorder(),
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
          icon: Icon(video ? Icons.videocam_outlined : Icons.call_outlined,
              size: 18),
          label: Text(live ? 'Join' : (mine ? 'Call again' : 'Call back')),
        ),
      ]),
    );
  }

  Widget bubble(Map<String, dynamic> m,
      {bool starts = true, bool ends = true}) {
    final mine = m['senderId'] == Api.user['id'];
    final gone = m['deletedForEveryone'] == true;
    final group = widget.groupId != null;
    final c = chatColors();
    final fg = c.ink;
    final soft = fg.withValues(alpha: 0.55);
    final text = (m['content'] ?? '').toString();
    final url = m['mediaUrl']?.toString();
    final place = m['location'];
    final preview = m['replyPreview'];
    final reactions = m['reactions'];
    final readers = m['readBy'];
    final read = readers is List && readers.any((id) => id != Api.user['id']);
    final sender = (m['senderName'] ?? '').toString();
    final who = (m['senderId'] ?? '').toString();
    final shown = sender.isNotEmpty ? sender : 'Member';
    final isCall = m['messageType'] == 'CALL' && !gone;
    final words = !gone &&
        !isCall &&
        text.isNotEmpty &&
        place is! Map &&
        url == null &&
        !isEmojiOnly(text);
    final meta = Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(
            '${m['editedAt'] != null && !gone ? 'edited  ' : ''}${clock(m['createdAt'])}',
            style: TextStyle(color: soft, fontSize: 11)),
        if (mine && !gone && !isCall) ...[
          const SizedBox(width: 3),
          Icon(read ? Icons.done_all : Icons.done,
              size: 15, color: read ? const Color(0xFF34B7F1) : soft),
        ],
      ]),
    );
    final body = messageText(context, text, people,
        style: TextStyle(
            color: fg,
            fontSize: const [13.5, 15.0, 17.5][Sounds.prefs.value.textSize],
            height: 1.32),
        mine: false,
        group: group,
        onOpen: (id, name) => showPerson(context, id, name: name));
    final core = HoverActions(
      fg: fg,
      tint: mine ? c.mine : c.theirs,
      onMore: (at) {
        pointer = at;
        menu(m);
      },
      child: GestureDetector(
        onLongPressStart: (d) {
          pointer = d.globalPosition;
          menu(m);
        },
        onSecondaryTapDown: (d) {
          pointer = d.globalPosition;
          menu(m);
        },
        // Swiping a message to the right replies to it.
        onHorizontalDragEnd: (d) {
          if (Sounds.prefs.value.swipeReply &&
              !gone &&
              (d.primaryVelocity ?? 0) > 250) {
            setState(() {
              editing = null;
              replyTo = m;
            });
          }
        },
        child: Container(
          padding: EdgeInsets.fromLTRB(mine ? 10 : 10 + BubbleShape.reach, 7,
              mine ? 10 + BubbleShape.reach : 10, 6),
          constraints: const BoxConstraints(maxWidth: 500),
          decoration: ShapeDecoration(
              color: mine ? c.mine : c.theirs,
              shape: BubbleShape(mine: mine, tail: starts),
              shadows: const [
                BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 1.5,
                    offset: Offset(0, 1))
              ]),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
                  words ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                if (group && !mine && starts)
                  GestureDetector(
                    onTap: who.isEmpty
                        ? null
                        : () => showPerson(context, who, name: shown),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(shown,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: nameColor(shown),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                if (m['forwarded'] == true && !gone)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.shortcut, size: 14, color: soft),
                      const SizedBox(width: 4),
                      Text('Forwarded',
                          style: TextStyle(
                              color: soft,
                              fontSize: 12,
                              fontStyle: FontStyle.italic)),
                    ]),
                  ),
            if (preview is Map && !gone)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    color: fg.withValues(alpha: 0.1),
                    child: IntrinsicHeight(
                      child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                                width: 3.5,
                                color: c.accent),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if ((preview['senderName'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        Text(preview['senderName'].toString(),
                                            style: TextStyle(
                                                color: fg,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700)),
                                      Text(
                                          (preview['content'] ?? 'Attachment')
                                              .toString(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color: fg.withValues(alpha: 0.85),
                                              fontSize: 12.5)),
                                    ]),
                              ),
                            ),
                          ]),
                    ),
                  ),
                ),
              ),
                if (gone)
                  Text('This message was deleted',
                      style: TextStyle(
                          color: soft, fontStyle: FontStyle.italic))
                else if (isCall)
                  callCard(m, mine, c)
                else ...[
              if (url != null && m['messageType'] == 'IMAGE')
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: () => openLink(url),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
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
                attachmentCard(
                  icon: m['messageType'] == 'VIDEO'
                      ? Icons.play_circle_outline
                      : Icons.insert_drive_file_outlined,
                  name: (m['fileName'] ?? 'File').toString(),
                  detail: sizeText(m['fileSize']),
                  fg: fg,
                  onTap: () => openLink(url),
                ),
              if (place is Map)
                attachmentCard(
                  icon: Icons.location_on_outlined,
                  name: place['live'] == true
                      ? (place['active'] == true
                          ? 'Live location'
                          : 'Live location ended')
                      : (place['label'] ?? 'Shared location').toString(),
                  detail: 'Open in maps',
                  fg: fg,
                  onTap: () => openLink(
                      'https://www.google.com/maps?q=${place['latitude']},${place['longitude']}'),
                ),
              if (text.isNotEmpty &&
                  place is! Map &&
                  url == null &&
                  isEmojiOnly(text))
                Sounds.prefs.value.bigEmoji
                    ? BigEmoji(text, autoplay: justSent(m))
                    : body
              else if (text.isNotEmpty && place is! Map && url != null)
                Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    child: body),
                ],
                // The time sits on the last line of the words when there is room for it.
                if (words)
                  Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 10,
                      children: [body, meta])
                else
                  meta,
            if (reactions is Map && reactions.isNotEmpty && !gone)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(spacing: 4, runSpacing: 4, children: [
                  for (final e in reactions.entries)
                    Builder(builder: (context) {
                      final people = e.value as List;
                      final chosen = people.contains(Api.user['id']);
                      return InkWell(
                        onTapDown: (d) => pointer = d.globalPosition,
                        onTap: () => react(m, e.key.toString()),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: chosen
                                  ? c.accent.withValues(alpha: 0.28)
                                  : fg.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: chosen ? c.accent : Colors.transparent)),
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey('${m['id']}${e.key}${people.length}'),
                            tween: Tween(begin: 0.55, end: 1.0),
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.elasticOut,
                            builder: (context, s, child) =>
                                Transform.scale(scale: s, child: child),
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(e.key.toString(),
                                  style: const TextStyle(
                                      fontSize: 15, height: 1.2)),
                              const SizedBox(width: 5),
                              Text('${people.length}',
                                  style: TextStyle(
                                      color: fg,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600)),
                            ]),
                          ),
                        ),
                      );
                    }),
                ]),
              ),
              ]),
        ),
      ),
    );
    final face = group && !mine
        ? (starts
            ? GestureDetector(
                onTap: who.isEmpty
                    ? null
                    : () => showPerson(context, who, name: shown),
                child:
                    avatar(shown, radius: 16, url: m['senderProfilePic']))
            : const SizedBox(width: 32))
        : null;
    return Padding(
      padding: EdgeInsets.only(top: starts ? 9 : 2),
      child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (face != null) ...[face, const SizedBox(width: 4)],
                Flexible(child: core),
              ])),
    );
  }

  @override
  void dispose() {
    Sounds.prefs.removeListener(restyle);
    if (Sounds.openChat == widget.chatId) Sounds.openChat = null;
    pending?.cancel();
    typingOff?.cancel();
    live.close();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  String? presence() {
    if (otherTyping) return 'typing...';
    if (widget.groupId != null) return null;
    if (widget.online) return 'online';
    final seen = chatSeen(widget.lastSeen);
    return seen.isEmpty ? null : seen;
  }

  Widget composer(Map<String, dynamic>? banner) {
    final plain = InputBorder.none;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (picks.isNotEmpty) mentionBar(),
      if (banner != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Container(
            decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: inkLine)),
            child: Row(children: [
              Padding(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: Icon(editing != null ? Icons.edit_outlined : Icons.reply,
                    size: 18, color: accent),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                            editing != null
                                ? 'Editing message'
                                : 'Reply to ${banner['senderId'] == Api.user['id'] ? 'yourself' : (banner['senderName'] ?? widget.title)}',
                            style: TextStyle(
                                color: accent,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700)),
                        Text(
                            (banner['content'] ??
                                    banner['fileName'] ??
                                    'Attachment')
                                .toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: inkMuted, fontSize: 13.5)),
                      ]),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => setState(() {
                  if (editing != null) input.clear();
                  editing = null;
                  replyTo = null;
                }),
              ),
            ]),
          ),
        ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: inkLine)),
                child:
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  IconButton(
                      tooltip: 'Emoji',
                      icon: Icon(
                          emojiOpen
                              ? Icons.keyboard_alt_outlined
                              : Icons.emoji_emotions_outlined,
                          color: inkMuted),
                      onPressed: () => setState(() => emojiOpen = !emojiOpen)),
                  IconButton(
                      tooltip: 'Attach a file',
                      icon: Icon(Icons.attach_file, color: inkMuted),
                      onPressed: sending || editing != null ? null : attach),
                  Expanded(
                    child: TextField(
                      controller: input,
                      minLines: 1,
                      maxLines: 5,
                      onChanged: (text) {
                        typed(text);
                        watchMention();
                      },
                      textInputAction: Sounds.prefs.value.enterSends
                          ? TextInputAction.send
                          : TextInputAction.newline,
                      onSubmitted: (_) {
                        if (Sounds.prefs.value.enterSends) send();
                      },
                      decoration: InputDecoration(
                        hintText: 'Message',
                        filled: false,
                        isDense: true,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 14),
                        border: plain,
                        enabledBorder: plain,
                        focusedBorder: plain,
                      ),
                    ),
                  ),
                  if (editing == null)
                    VoiceButton(chatId: widget.chatId, onSent: load),
                  if (editing == null)
                    LocationButton(chatId: widget.chatId, onSent: load),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: chatColors().accent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: 50,
                height: 50,
                child: IconButton(
                    tooltip: 'Send',
                    icon: sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send, color: Colors.white, size: 22),
                    onPressed: sending ? null : send),
              ),
            ),
          ]),
        ),
      ),
      if (emojiOpen)
        Container(
          height: 316,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
              color: surface, border: Border(top: BorderSide(color: inkLine))),
          child: EmojiPicker(
              height: 300,
              onPick: (e) {
                insertEmoji(input, e);
                typed(input.text);
              }),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final rows = byId.values.toList()
      ..sort((a, b) => (b['createdAt'] ?? '')
          .toString()
          .compareTo((a['createdAt'] ?? '').toString()));
    final banner = editing ?? replyTo;
    final sub = presence();
    final embedded = widget.onClose != null;
    return Scaffold(
      backgroundColor: chatColors().page,
      appBar: AppBar(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        toolbarHeight: 66,
        automaticallyImplyLeading: !embedded,
        titleSpacing: embedded ? 16 : 0,
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: inkLine)),
        title: Row(children: [
          GestureDetector(
            onTap: widget.peerId == null
                ? null
                : () => showPerson(context, widget.peerId!, name: widget.title),
            child: avatar(widget.title,
                group: widget.groupId != null, radius: 20, url: widget.photo),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16.5, fontWeight: FontWeight.w700)),
                  if (sub != null)
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5,
                            color: otherTyping || widget.online
                                ? accent
                                : inkMuted)),
                ]),
          ),
        ]),
        actions: [
          RoundIcon(Icons.call_outlined,
              tooltip: 'Voice call',
              onTap: () => startCall(context, widget.chatId, video: false)),
          RoundIcon(Icons.videocam_outlined,
              tooltip: 'Video call',
              onTap: () => startCall(context, widget.chatId, video: true)),
          ChatTools(
              chatId: widget.chatId,
              isGroup: widget.groupId != null,
              onGone: () {
                final close = widget.onClose;
                if (close != null) {
                  close();
                } else {
                  Navigator.pop(context);
                }
              }),
          if (widget.groupId == null) ChatSafetyMenu(chatId: widget.chatId),
          if (widget.groupId != null)
            RoundIcon(Icons.info_outline, tooltip: 'Group info',
                onTap: () async {
              final left = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          GroupInfoScreen(groupId: widget.groupId!)));
              if (left != true || !context.mounted) return;
              final close = widget.onClose;
              if (close != null) {
                close();
              } else {
                Navigator.pop(context);
              }
            }),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            if (Sounds.prefs.value.wallpaper)
              RepaintBoundary(
                  child: CustomPaint(painter: Wallpaper(chatColors().doodle))),
            if (loading)
              const Center(child: BrandSpinner())
            else if (rows.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.12)),
                      child: Icon(Icons.waving_hand_outlined,
                          size: 32, color: accent),
                    ),
                    const SizedBox(height: 14),
                    Text(problem ?? 'No messages yet. Say hello.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: inkMuted, fontSize: 14.5)),
                  ]),
                ),
              )
            else
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView.builder(
                    controller: scroll,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    itemCount: rows.length + (more ? 1 : 0),
                    itemBuilder: (c, i) {
                      if (i == rows.length) {
                        return Center(
                            child: TextButton(
                                onPressed: () {
                                  pages++;
                                  load();
                                },
                                child: const Text('Older messages')));
                      }
                      final m = rows[i];
                      final older = i + 1 < rows.length ? rows[i + 1] : null;
                      final newer = i > 0 ? rows[i - 1] : null;
                      final t = chatTime(m['createdAt']);
                      final before =
                          older == null ? null : chatTime(older['createdAt']);
                      final newDay = t != null &&
                          (older == null
                              ? !more
                              : before != null && !sameCalendarDay(before, t));
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (newDay) dayChip(chatDayLabel(t)),
                            bubble(m,
                                starts: older == null || !sameRun(older, m),
                                ends: newer == null || !sameRun(m, newer)),
                          ]);
                    },
                  ),
                ),
              ),
            if (away)
              Positioned(
                right: 16,
                bottom: 12,
                child: Material(
                  color: surface,
                  elevation: 3,
                  shape: CircleBorder(side: BorderSide(color: inkLine)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => scroll.animateTo(0,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(Icons.keyboard_arrow_down, color: strong),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        Center(
          heightFactor: 1,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: composer(banner)),
        ),
      ]),
    );
  }
}
