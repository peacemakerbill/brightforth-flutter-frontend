// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'dart:async';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pasteboard/pasteboard.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../data/repositories/assistant_repository.dart';
import '../widgets/artifacts.dart';
import '../widgets/camera.dart';
import '../widgets/markdown.dart';
import '../widgets/voice.dart';
import 'assistant_settings.dart';

/// A starting point on an empty chat. It either sends at once or leaves the start of a sentence to finish.
class _Idea {
  const _Idea(this.icon, this.label, this.text, {this.send = true});
  final IconData icon;
  final String label, text;
  final bool send;
}

const _ideas = [
  _Idea(Icons.account_balance_wallet_outlined, 'Check my balance',
      'What is my wallet balance?'),
  _Idea(Icons.picture_as_pdf_outlined, 'PDF report of my activity',
      'Make me a PDF report of my wallet activity with a short summary.'),
  _Idea(Icons.bar_chart, 'Chart my deposits', 'Chart my deposits by month.'),
  _Idea(Icons.mail_outline, 'Email me a statement',
      'Make a PDF statement of my activity for this month and draft an email to me with it attached.'),
  _Idea(Icons.edit_outlined, 'Help with my campaign',
      'Help me write the story for my campaign. Ask me what you need to know first.'),
  _Idea(Icons.shield_outlined, 'Is this a scam?', 'Is this message a scam? ',
      send: false),
];

const _pictureTypes = XTypeGroup(
    label: 'Pictures',
    extensions: ['png', 'jpg', 'jpeg', 'gif', 'webp'],
    mimeTypes: ['image/png', 'image/jpeg', 'image/gif', 'image/webp'],
    uniformTypeIdentifiers: ['public.image']);

const _documentTypes = XTypeGroup(
    label: 'Documents',
    extensions: ['pdf', 'docx', 'xlsx', 'csv', 'txt', 'md', 'json', 'log'],
    mimeTypes: [
      'application/pdf',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'text/csv',
      'text/plain',
      'text/markdown',
      'application/json'
    ],
    uniformTypeIdentifiers: ['public.data']);

/// Kept while the app is open, so switching tabs and back returns to the same chat.
String? _openChat;
String? _openRun;
String? _keptFor;

/// Brightforth AI: saved chats, answers that appear as they are written, documents, charts and more.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() => loadChats();

  final input = TextEditingController();
  final searching = TextEditingController();
  final scroll = ScrollController();
  final focus = FocusNode();

  /// checking, ready, off (no key set on the server) or down (the service does not answer).
  String state = 'checking';
  String problem = '';
  bool speech = false;
  bool dragging = false;

  List<Map> chats = [];
  List<Map> messages = [];
  List<DocTheme> themes = [];

  /// The answer being written, or null.
  Map? live;
  Timer? poller;
  bool polling = false;
  bool sending = false;

  /// Files waiting to go with the next message.
  final List<Map> pending = [];
  int uploading = 0;

  /// The position of the message being edited, or null.
  int? editing;

  bool get busy => sending || _openRun != null;
  bool get staff => const ['MODERATOR', 'COMPLIANCE', 'FINANCE', 'ADMIN']
      .contains(Api.user['role']);

  @override
  void initState() {
    super.initState();
    final me = (Api.user['id'] ?? '').toString();
    if (_keptFor != me) {
      _openChat = null;
      _openRun = null;
      _keptFor = me;
    }
    check();
  }

  @override
  void dispose() {
    poller?.cancel();
    stopReading();
    input.dispose();
    searching.dispose();
    scroll.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> check() async {
    setState(() => state = 'checking');
    try {
      final s = await AssistantRepository.getStatus() as Map;
      if (!mounted) return;
      setState(() {
        state = s['ready'] == true ? 'ready' : 'off';
        speech = s['speech'] == true;
      });
      if (state != 'ready') return;
      loadThemes();
      loadChats();
      if (_openChat != null) await open(_openChat!);
      if (_openRun != null) watch();
    } catch (e) {
      if (mounted) {
        setState(() {
          state = 'down';
          problem = Api.message(e);
        });
      }
    }
  }

  Future<void> loadThemes() async {
    try {
      final list = await AssistantRepository.getThemes() as List;
      if (mounted) {
        setState(() => themes = [for (final t in list) DocTheme(t as Map)]);
      }
    } catch (_) {
      // Without the list the chat still works; documents use the usual look.
    }
  }

  Future<void> loadChats() async {
    try {
      final list =
          await AssistantRepository.getChats(searching.text.trim()) as List;
      if (mounted) {
        setState(() => chats = [for (final c in list) Map.of(c as Map)]);
      }
    } catch (_) {
      // The list is tried again after the next message.
    }
  }

  Future<void> open(String id) async {
    try {
      final chat = await AssistantRepository.getChat(id) as Map;
      if (!mounted) return;
      setState(() {
        _openChat = id;
        editing = null;
        messages = [for (final m in chat['messages'] as List) Map.of(m as Map)];
      });
      down();
    } catch (e) {
      if (mounted) {
        setState(() {
          _openChat = null;
          messages = [];
        });
        toast(context, Api.message(e));
      }
    }
  }

  void newChat() {
    if (busy) {
      toast(context, 'Stop the current answer first.');
      return;
    }
    setState(() {
      _openChat = null;
      editing = null;
      messages = [];
      pending.clear();
      input.clear();
    });
    focus.requestFocus();
  }

  void down() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> send([String? preset, int? from, List<Map>? files]) async {
    var text = (preset ?? input.text).trim();
    if (uploading > 0 || busy || state != 'ready') return;
    final attached = files ?? [...pending];
    if (text.isEmpty && attached.isEmpty) return;
    if (text.isEmpty) text = 'Have a look at what I attached.';
    final at = from ?? editing;
    setState(() => sending = true);
    try {
      final r = await AssistantRepository.send({
        'chatId': _openChat,
        'text': text,
        'attachments': [for (final a in attached) a['id']],
        if (at != null) 'from': at,
      }) as Map;
      _openChat = '${r['chatId']}';
      _openRun = '${r['runId']}';
      if (!mounted) return;
      setState(() {
        if (at != null) messages = messages.sublist(0, at);
        messages.add({
          'role': 'user',
          'content': text,
          'attachments': attached,
        });
        input.clear();
        pending.clear();
        editing = null;
        live = {'text': '', 'doing': 'Thinking'};
      });
      down();
      watch();
      loadChats();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  /// Asks for the answer so far a few times a second until it is finished.
  void watch() {
    poller?.cancel();
    live ??= {'text': '', 'doing': 'Thinking'};
    poller = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      final run = _openRun;
      if (run == null || polling) return;
      polling = true;
      try {
        final r = await AssistantRepository.getRun(run) as Map;
        if (!mounted || run != _openRun) return;
        final near = scroll.hasClients &&
            scroll.position.maxScrollExtent - scroll.offset < 120;
        if (r['done'] == true) {
          finish();
          final error = r['error'];
          await open(_openChat!);
          if (error != null && mounted) {
            setState(() => messages
                .add({'role': 'assistant', 'content': '$error', 'failed': true}));
            down();
          }
          loadChats();
        } else {
          setState(() => live = r);
          if (near) down();
        }
      } catch (e) {
        if (mounted && run == _openRun) {
          finish();
          toast(context, Api.message(e));
        }
      } finally {
        polling = false;
      }
    });
  }

  void finish() {
    poller?.cancel();
    setState(() {
      _openRun = null;
      live = null;
    });
  }

  Future<void> stop() async {
    final run = _openRun;
    if (run == null) return;
    try {
      await AssistantRepository.stopRun(run);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  /// Sends the last question again, replacing its answer.
  void again() {
    final at = messages.lastIndexWhere((m) => m['role'] == 'user');
    if (at < 0) return;
    final mine = messages[at];
    send('${mine['content']}', at,
        [for (final a in (mine['attachments'] as List? ?? [])) a as Map]);
  }

  void edit(int i) => setState(() {
        editing = i;
        input.text = '${messages[i]['content']}';
        pending
          ..clear()
          ..addAll([
            for (final a in (messages[i]['attachments'] as List? ?? []))
              a as Map
          ]);
        focus.requestFocus();
      });

  Future<void> upload(String name, Uint8List bytes) async {
    if (pending.length + uploading >= 5) {
      toast(context, 'Five files are enough for one message.');
      return;
    }
    setState(() => uploading++);
    try {
      final r = await AssistantRepository.postUpload(name, bytes);
      if (!mounted) return;
      final kept = Map.of(r as Map);
      if (const ['png', 'jpg', 'gif', 'webp'].contains(kept['format'])) {
        kept['preview'] = bytes;
      }
      setState(() => pending.add(kept));
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => uploading--);
    }
  }

  Future<void> addAll(List<XFile> files) async {
    for (final file in files) {
      if (!mounted) return;
      await upload(file.name, await file.readAsBytes());
    }
  }

  Future<void> camera() async {
    final shot = await takePhoto(context);
    if (shot == null || !mounted) return;
    await upload('Photo ${_stamp()}.png', shot);
  }

  static String _stamp() => DateTime.now()
      .toIso8601String()
      .substring(0, 19)
      .replaceAll(':', '-')
      .replaceAll('T', ' ');

  Future<void> paste() async {
    try {
      final picture = await Pasteboard.image;
      if (!mounted) return;
      if (picture == null) {
        toast(context, 'There is no picture to paste.');
        return;
      }
      await upload('Pasted ${_stamp()}.png', picture);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Future<void> attach() async {
    final options = [
      (Icons.image_outlined, 'Pictures', 'PNG, JPG, GIF or WebP'),
      (Icons.description_outlined, 'Documents', 'PDF, Word, Excel, CSV or text'),
      (Icons.photo_camera_outlined, 'Camera', 'Take a photo now'),
      if (!kIsWeb)
        (Icons.content_paste, 'Paste picture', 'A screenshot you copied'),
    ];
    final choice = await showPanel<String>(context,
        title: 'Attach',
        subtitle: 'You can also drag files onto the chat.',
        icon: Icons.attach_file,
        builder: (c) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final o in options)
                    ListTile(
                      leading: Icon(o.$1, color: strong),
                      title: Text(o.$2, style: TextStyle(color: strong)),
                      subtitle: Text(o.$3, style: TextStyle(color: inkMuted)),
                      onTap: () => Navigator.pop(c, o.$2),
                    ),
                ]));
    if (!mounted || choice == null) return;
    if (choice == 'Camera') {
      await camera();
    } else if (choice == 'Paste picture') {
      await paste();
    } else {
      await addAll(await openFiles(acceptedTypeGroups: [
        choice == 'Pictures' ? _pictureTypes : _documentTypes
      ]));
    }
  }

  Future<void> settings() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => AssistantSettingsScreen(themes: themes)));
    if (!mounted) return;
    await loadChats();
    if (_openChat != null && !chats.any((c) => c['id'] == _openChat)) {
      newChat();
    }
  }

  Future<void> manage(Map chat) async {
    final choice = await showPanel<String>(context,
        title: '${chat['title']}',
        icon: Icons.chat_bubble_outline,
        builder: (c) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final o in [
                    (
                      Icons.push_pin_outlined,
                      chat['pinned'] == true ? 'Unpin' : 'Pin'
                    ),
                    (Icons.edit_outlined, 'Rename'),
                    (Icons.delete_outline, 'Delete'),
                  ])
                    ListTile(
                        leading: Icon(o.$1, color: strong),
                        title: Text(o.$2, style: TextStyle(color: strong)),
                        onTap: () => Navigator.pop(c, o.$2)),
                ]));
    if (!mounted || choice == null) return;
    final id = '${chat['id']}';
    try {
      if (choice == 'Rename') {
        final typed = await askForm(context, 'Rename chat',
            [PanelField('Name', initial: '${chat['title']}')]);
        if (typed == null) return;
        await AssistantRepository.putChat(id, {'title': typed[0]});
      } else if (choice == 'Delete') {
        final yes = await confirmPanel(context,
            title: 'Delete this chat?',
            message: 'This cannot be undone.',
            confirm: 'Delete',
            danger: true,
            icon: Icons.delete_outline);
        if (!yes) return;
        await AssistantRepository.deleteChat(id);
        if (id == _openChat) newChat();
      } else {
        await AssistantRepository.putChat(
            id, {'pinned': chat['pinned'] != true});
      }
      await loadChats();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Widget history({void Function()? picked}) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: PillButton('New chat', icon: Icons.add, onTap: () {
            picked?.call();
            newChat();
          }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: TextField(
            controller: searching,
            onSubmitted: (_) => loadChats(),
            decoration: InputDecoration(
                hintText: 'Search chats',
                prefixIcon: const Icon(Icons.search, size: 18),
                isDense: true),
          ),
        ),
        Expanded(
          child: ListView(children: [
            for (final c in chats)
              ListTile(
                dense: true,
                selected: c['id'] == _openChat,
                selectedTileColor: tint,
                leading: c['pinned'] == true
                    ? Icon(Icons.push_pin, size: 15, color: accent)
                    : null,
                title: Text('${c['title']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: strong)),
                trailing: IconButton(
                    tooltip: 'Rename, pin or delete',
                    iconSize: 18,
                    icon: const Icon(Icons.more_horiz),
                    onPressed: () {
                      picked?.call();
                      manage(c);
                    }),
                onTap: () {
                  if (busy) {
                    toast(context, 'Stop the current answer first.');
                    return;
                  }
                  picked?.call();
                  open('${c['id']}');
                },
              ),
          ]),
        ),
      ]);

  Widget header(bool wide) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
        child: Row(children: [
          if (!wide)
            IconButton(
                tooltip: 'Saved chats',
                icon: const Icon(Icons.history),
                onPressed: () async {
                  await loadChats();
                  if (!mounted) return;
                  await showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (c) => SizedBox(
                          height: MediaQuery.sizeOf(c).height * 0.75,
                          child: history(picked: () => Navigator.pop(c))));
                }),
          const SizedBox(width: 4),
          Expanded(
              child: Text('Brightforth AI',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: strong))),
          if (messages.isNotEmpty)
            IconButton(
                tooltip: 'New chat',
                icon: const Icon(Icons.add_comment_outlined),
                onPressed: newChat),
          IconButton(
              tooltip: 'Assistant settings',
              icon: const Icon(Icons.tune),
              onPressed: state == 'ready' ? settings : null),
        ]),
      );

  Widget welcome() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
                radius: 34,
                backgroundColor: tint,
                child: Icon(Icons.auto_awesome, size: 30, color: strong)),
            const SizedBox(height: 16),
            Text('How can I help?',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, color: strong)),
            const SizedBox(height: 20),
            Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final i in _ideas)
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        if (i.send) {
                          send(i.text);
                        } else {
                          input.text = i.text;
                          focus.requestFocus();
                        }
                      },
                      child: Container(
                        width: 190,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            color: surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: inkLine)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(i.icon, color: accent, size: 20),
                              const SizedBox(height: 10),
                              Text(i.label, style: TextStyle(color: strong)),
                            ]),
                      ),
                    ),
                ]),
          ]),
        ),
      );

  Widget notReady() {
    final off = state == 'off';
    final more = off
        ? (staff
            ? 'Add AI_API_KEY to brightforth-ai-service/.env, then restart the services.'
            : 'It will be available soon.')
        : (staff && problem.isNotEmpty
            ? problem
            : 'Please try again in a moment.');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
              off
                  ? 'The assistant is not switched on yet'
                  : 'The assistant cannot be reached',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 19, fontWeight: FontWeight.w800, color: strong)),
          const SizedBox(height: 8),
          Text(more,
              textAlign: TextAlign.center, style: TextStyle(color: inkMuted)),
          const SizedBox(height: 20),
          PillButton('Try again', icon: Icons.refresh, onTap: check),
        ]),
      ),
    );
  }

  /// A file going with a message: a small picture, or its name. With onRemove it can be taken off again.
  Widget chip(Map file, {VoidCallback? onRemove}) {
    final preview = file['preview'];
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
      constraints: const BoxConstraints(maxWidth: 260),
      decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: inkLine)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (preview is Uint8List)
          ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(preview,
                  width: 34, height: 34, fit: BoxFit.cover))
        else
          Icon(Icons.insert_drive_file_outlined, size: 20, color: strong),
        const SizedBox(width: 8),
        Flexible(
            child: Text('${file['name']}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: strong))),
        if (onRemove != null) ...[
          const SizedBox(width: 4),
          InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(12),
              child: Icon(Icons.close, size: 18, color: inkMuted)),
        ],
      ]),
    );
  }

  Widget tool(String tip, IconData icon, VoidCallback onTap,
          {bool on = false}) =>
      IconButton(
          tooltip: tip,
          iconSize: 17,
          visualDensity: VisualDensity.compact,
          color: on ? accent : inkMuted,
          icon: Icon(icon),
          onPressed: onTap);

  List<Map> maps(Object? v) => [for (final x in (v as List? ?? [])) x as Map];

  Future<void> rate(int i, int rating) async {
    final m = messages[i];
    final next = m['rating'] == rating ? 0 : rating;
    setState(() => m['rating'] = next);
    try {
      await AssistantRepository.rate(_openChat!, i, next);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Widget mine(int i) {
    final m = messages[i];
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      if (maps(m['attachments']).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 6,
              children: [for (final a in maps(m['attachments'])) chip(a)]),
        ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(
            color: mineBubble, borderRadius: BorderRadius.circular(20)),
        child: SelectableText('${m['content']}',
            style: const TextStyle(
                fontSize: 15, height: 1.45, color: Colors.white)),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        tool('Copy', Icons.copy, () {
          Clipboard.setData(ClipboardData(text: '${m['content']}'));
          toast(context, 'Copied');
        }),
        if (!busy) tool('Edit and send again', Icons.edit_outlined, () => edit(i)),
      ]),
    ]);
  }

  Widget answer(int i) {
    final m = messages[i];
    final text = '${m['content'] ?? ''}';
    final last = i == messages.length - 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (text.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Markdown(text, color: m['failed'] == true ? coral : strong),
        ),
      for (final c in maps(m['charts'])) ChartCard(chart: c),
      for (final f in maps(m['files']))
        FileCard(
            file: f,
            themes: themes,
            onMade: (made) => setState(
                () => m['files'] = [...maps(m['files']), Map.of(made)])),
      for (final e in maps(m['emails']))
        EmailCard(draft: e, onSent: () => setState(() {})),
      for (final a in maps(m['actions'])) ActionCard(action: a),
      if (maps(m['sources']).isNotEmpty) Sources(sources: maps(m['sources'])),
      Wrap(children: [
        if (text.isNotEmpty)
          tool('Copy', Icons.copy, () {
            Clipboard.setData(ClipboardData(text: text));
            toast(context, 'Copied');
          }),
        if (speech && text.isNotEmpty && m['failed'] != true)
          tool('Read aloud', Icons.volume_up_outlined,
              () => readAloud(context, text)),
        if (m['failed'] != true) ...[
          tool('Good answer', Icons.thumb_up_outlined, () => rate(i, 1),
              on: m['rating'] == 1),
          tool('Bad answer', Icons.thumb_down_outlined, () => rate(i, -1),
              on: m['rating'] == -1),
        ],
        if (last && !busy) tool('Answer again', Icons.refresh, again),
      ]),
      if (last && !busy && (m['next'] as List? ?? []).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in m['next'] as List)
              PillChip('$n', on: false, onTap: () => send('$n')),
          ]),
        ),
    ]);
  }

  Widget writing() {
    final text = '${live?['text'] ?? ''}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (text.isNotEmpty) Markdown(text, color: strong),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent)),
          const SizedBox(width: 10),
          Text('${live?['doing'] ?? 'Thinking'}',
              style: TextStyle(fontSize: 13, color: inkMuted)),
        ]),
      ),
    ]);
  }

  Widget body() {
    if (state == 'checking') return Center(child: BrandSpinner());
    if (state != 'ready') return notReady();
    if (messages.isEmpty && live == null) return welcome();
    return ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: messages.length + (live != null ? 1 : 0),
      itemBuilder: (c, i) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: i == messages.length
            ? writing()
            : messages[i]['role'] == 'user'
                ? mine(i)
                : answer(i),
      ),
    );
  }

  Widget composer() {
    final on = state == 'ready';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: inkLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (editing != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
              child: Row(children: [
                Expanded(
                    child: Text(
                        'Editing a message. What came after it will be replaced.',
                        style: TextStyle(fontSize: 12.5, color: inkMuted))),
                tool('Cancel editing', Icons.close, () {
                  setState(() {
                    editing = null;
                    input.clear();
                    pending.clear();
                  });
                }),
              ]),
            ),
          if (pending.isNotEmpty || uploading > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final a in pending)
                  chip(a, onRemove: () => setState(() => pending.remove(a))),
                if (uploading > 0)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: accent)),
                  ),
              ]),
            ),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            IconButton(
              tooltip: 'Attach a file, picture or photo',
              onPressed: on && !busy ? attach : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
            Expanded(
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.enter): () => send(),
                },
                child: TextField(
                  controller: input,
                  focusNode: focus,
                  enabled: on,
                  minLines: 1,
                  maxLines: 8,
                  maxLength: 8000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Ask Brightforth AI',
                    counterText: '',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  ),
                ),
              ),
            ),
            if (speech)
              DictateButton(onWords: (words) {
                input.text = '${input.text} $words'.trim();
                focus.requestFocus();
              }),
            _openRun != null
                ? IconButton.filled(
                    tooltip: 'Stop',
                    onPressed: stop,
                    icon: const Icon(Icons.stop),
                  )
                : IconButton.filled(
                    tooltip: 'Send',
                    onPressed:
                        on && !busy && uploading == 0 ? () => send() : null,
                    icon: const Icon(Icons.arrow_upward),
                  ),
          ]),
        ]),
      ),
    );
  }

  Widget conversation(bool wide) => DropTarget(
        onDragEntered: (_) => setState(() => dragging = true),
        onDragExited: (_) => setState(() => dragging = false),
        onDragDone: (details) {
          setState(() => dragging = false);
          // Not while another page, such as the settings, is on top.
          if (ModalRoute.of(context)?.isCurrent != true) return;
          if (state == 'ready' && !busy) addAll(details.files);
        },
        child: Container(
          decoration: dragging
              ? BoxDecoration(border: Border.all(color: accent, width: 2))
              : null,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(children: [
                header(wide),
                Expanded(child: body()),
                composer(),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 900;
        return Row(children: [
          if (wide && state == 'ready')
            Container(
              width: 260,
              decoration: BoxDecoration(
                  border: Border(right: BorderSide(color: inkLine))),
              child: history(),
            ),
          Expanded(child: conversation(wide)),
        ]);
      });
}
