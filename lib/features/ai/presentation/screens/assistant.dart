// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../data/repositories/assistant_repository.dart';
import '../widgets/artifacts.dart';
import '../widgets/camera.dart';
import '../../../../core/ui/panels.dart';

class _Turn {
  _Turn(this.mine, this.text,
      {this.failed = false,
      List<Map>? files,
      List<Map>? emails,
      this.attached = const []})
      : files = files ?? [],
        emails = emails ?? [];
  final bool mine;
  final String text;
  final bool failed;
  final List<Map> files, emails;

  /// Files the person sent with this message.
  final List<Map> attached;

  /// What the assistant is told it said, so a later message can refer to a file it made.
  String get history {
    final said = text.length > 11000 ? text.substring(0, 11000) : text;
    if (files.isEmpty) return said;
    final made = files.map((f) => '${f['name']} (id ${f['id']})').join(', ');
    return '$said\n[Files made: $made]';
  }
}

/// A starting point on an empty chat. It either sends at once or leaves the start of a sentence to finish.
class _Idea {
  const _Idea(this.label, this.text, {this.send = true});
  final String label, text;
  final bool send;
}

const _ideas = [
  _Idea('Check my wallet balance', 'What is my wallet balance?'),
  _Idea('PDF report of my activity',
      'Make me a PDF report of my wallet activity with a short summary.'),
  _Idea('Excel of my deposits', 'Make me an Excel sheet of all my deposits.'),
  _Idea('Email me a statement',
      'Make a PDF statement of my activity for this month and draft an email to me with it attached.'),
  _Idea('Help me write my campaign story',
      'Help me write the story for my campaign. Ask me what you need to know first.'),
  _Idea('Is this message a scam?', 'Is this message a scam? ', send: false),
  _Idea('Translate this', 'Translate this into Swahili: ', send: false),
];

const _pictureTypes = XTypeGroup(
    label: 'Pictures',
    extensions: ['png', 'jpg', 'jpeg', 'gif', 'webp'],
    mimeTypes: ['image/png', 'image/jpeg', 'image/gif', 'image/webp'],
    uniformTypeIdentifiers: ['public.image']);

const _documentTypes = XTypeGroup(label: 'Documents', extensions: [
  'pdf',
  'docx',
  'xlsx',
  'csv',
  'txt',
  'md',
  'json',
  'log'
], mimeTypes: [
  'application/pdf',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'text/csv',
  'text/plain',
  'text/markdown',
  'application/json'
], uniformTypeIdentifiers: [
  'public.data'
]);

/// The chat is kept while the app is open, so switching to another tab and back does not lose it.
final List<_Turn> _kept = [];
String? _keptFor;
String _theme = 'brightforth';

/// Plain text with **bold**, headings and dash lists turned into something readable.
List<InlineSpan> _spans(String text, TextStyle base) {
  final out = <InlineSpan>[];
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    var style = base;
    final heading = RegExp(r'^#{1,6}\s+').firstMatch(line);
    if (heading != null) {
      line = line.substring(heading.end);
      style = base.copyWith(fontWeight: FontWeight.w700);
    }
    final bullet = RegExp(r'^\s*[-*]\s+').firstMatch(line);
    if (bullet != null) line = '\u2022  ${line.substring(bullet.end)}';
    final parts = line.split('**');
    for (var j = 0; j < parts.length; j++) {
      if (parts[j].isEmpty) continue;
      out.add(TextSpan(
          text: parts[j],
          style:
              j.isOdd ? style.copyWith(fontWeight: FontWeight.w700) : style));
    }
    if (i < lines.length - 1) out.add(TextSpan(text: '\n', style: style));
  }
  return out;
}

/// Brightforth AI: a chat for questions about the app, writing a campaign story, spotting scams and translating.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final turns = _kept;
  final input = TextEditingController();
  final scroll = ScrollController();
  final focus = FocusNode();

  /// checking, ready, off (no key set on the server) or down (the service does not answer).
  String state = 'checking';
  String problem = '';
  bool waiting = false;

  /// Counts the chats started, so a late answer for a cleared chat is ignored.
  int chat = 0;

  /// The looks a document can have, as the service lists them.
  List<DocTheme> themes = [];

  /// Files waiting to go with the next message.
  final List<Map> pending = [];
  int uploading = 0;

  bool get staff => const ['MODERATOR', 'COMPLIANCE', 'FINANCE', 'ADMIN']
      .contains(Api.user['role']);

  @override
  void initState() {
    super.initState();
    final me = (Api.user['id'] ?? '').toString();
    if (_keptFor != me) {
      _kept.clear();
      _keptFor = me;
    }
    check();
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> check() async {
    setState(() => state = 'checking');
    try {
      final s = await AssistantRepository.getStatus();
      if (!mounted) return;
      setState(() => state = s is Map && s['ready'] == true ? 'ready' : 'off');
      if (state == 'ready') {
        down();
        loadThemes();
      }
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

  Future<void> chooseTheme() => showPanel<void>(context,
      title: 'Document style',
      subtitle: 'Used for new files. You can also describe a look in the chat.',
      icon: Icons.palette_outlined,
      maxWidth: 560,
      builder: (c) => ThemeChoices(
          themes: themes,
          chosen: _theme,
          onPick: (v) {
            setState(() => _theme = v);
            Navigator.pop(c);
          }));

  void down() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
            duration: Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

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

  Future<void> pick(XTypeGroup types) async {
    try {
      final chosen = await openFiles(acceptedTypeGroups: [types]);
      for (final file in chosen) {
        if (!mounted) return;
        await upload(file.name, await file.readAsBytes());
      }
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
  }

  Future<void> camera() async {
    final shot = await takePhoto(context);
    if (shot == null || !mounted) return;
    final now = DateTime.now().toIso8601String();
    final stamp =
        now.substring(0, 19).replaceAll(':', '-').replaceAll('T', ' ');
    await upload('Photo $stamp.png', shot);
  }

  Future<void> attach() async {
    final choice = await showPanel<String>(context,
        title: 'Attach',
        icon: Icons.attach_file,
        builder: (c) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final o in const [
                (Icons.image_outlined, 'Pictures', 'PNG, JPG, GIF or WebP'),
                (
                  Icons.description_outlined,
                  'Documents',
                  'PDF, Word, Excel, CSV or text'
                ),
                (Icons.photo_camera_outlined, 'Camera', 'Take a photo now'),
              ])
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
    } else {
      await pick(choice == 'Pictures' ? _pictureTypes : _documentTypes);
    }
  }

  Future<void> send([String? preset]) async {
    var text = (preset ?? input.text).trim();
    if (uploading > 0 || waiting || state != 'ready') return;
    if (text.isEmpty && pending.isEmpty) return;
    if (text.isEmpty) text = 'Have a look at what I attached.';
    final attached = [...pending];
    input.clear();
    final mine = chat;
    setState(() {
      turns.add(_Turn(true, text, attached: attached));
      pending.clear();
      waiting = true;
    });
    down();
    try {
      final history = [
        for (final t in turns)
          if (!t.failed)
            {
              'role': t.mine ? 'user' : 'assistant',
              'content': t.history,
              if (t.attached.isNotEmpty)
                'attachments': [for (final a in t.attached) a['id']],
            }
      ];
      final r = await AssistantRepository.postChat(
          {'messages': history, 'theme': _theme});
      if (!mounted || mine != chat) return;
      final answer = (r is Map ? r['answer'] : null)?.toString().trim() ?? '';
      List<Map> maps(String key) => [
            for (final x in ((r is Map ? r[key] : null) as List? ?? []))
              Map.of(x as Map)
          ];
      final files = maps('files'), emails = maps('emails');
      setState(() => turns.add(_Turn(
          false,
          answer.isEmpty
              ? (files.isEmpty && emails.isEmpty
                  ? 'I could not come up with an answer. Please try asking it another way.'
                  : 'Here it is.')
              : answer,
          files: files,
          emails: emails)));
    } catch (e) {
      if (mounted && mine == chat) {
        setState(() => turns.add(_Turn(false, Api.message(e), failed: true)));
      }
    } finally {
      if (mounted && mine == chat) setState(() => waiting = false);
      down();
    }
  }

  void useIdea(_Idea idea) {
    if (idea.send) {
      send(idea.text);
    } else {
      input.text = idea.text;
      input.selection = TextSelection.collapsed(offset: input.text.length);
      focus.requestFocus();
    }
  }

  void newChat() => setState(() {
        chat++;
        turns.clear();
        pending.clear();
        waiting = false;
      });

  Widget header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
        child: Row(children: [
          CircleAvatar(
              radius: 20,
              backgroundColor: tint,
              child: Icon(Icons.auto_awesome, color: strong, size: 20)),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Brightforth AI',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: strong)),
              Text('Your wallet, campaigns, reports and writing',
                  style: TextStyle(fontSize: 13, color: inkMuted)),
            ]),
          ),
          if (themes.isNotEmpty)
            IconButton(
                tooltip: 'Document style',
                onPressed: chooseTheme,
                icon: const Icon(Icons.palette_outlined)),
          if (turns.isNotEmpty)
            TextButton.icon(
                onPressed: newChat,
                icon: const Icon(Icons.add_comment_outlined, size: 18),
                label: const Text('New chat')),
        ]),
      );

  Widget welcome() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
                radius: 36,
                backgroundColor: tint,
                child: Icon(Icons.auto_awesome, size: 32, color: strong)),
            const SizedBox(height: 18),
            Text('How can I help?',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: strong)),
            const SizedBox(height: 8),
            Text(
                'I can check your account, make PDF, Word, Excel and CSV reports, prepare emails, help with a campaign, spot scam signs and translate.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.45, color: inkMuted)),
            const SizedBox(height: 22),
            Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final i in _ideas)
                    PillChip(i.label, on: false, onTap: () => useIdea(i)),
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
        : (staff
            ? (problem.isEmpty
                ? 'Check that the AI service is running on port 9106.'
                : problem)
            : 'Please try again in a moment.');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
                radius: 36,
                backgroundColor: tint,
                child: Icon(Icons.auto_awesome, size: 32, color: strong)),
            const SizedBox(height: 18),
            Text(
                off
                    ? 'The assistant is not switched on yet'
                    : 'The assistant cannot be reached',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800, color: strong)),
            const SizedBox(height: 8),
            Text(more,
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.45, color: inkMuted)),
            const SizedBox(height: 20),
            PillButton('Try again', icon: Icons.refresh, onTap: check),
          ]),
        ),
      ),
    );
  }

  Widget bubble(_Turn t) {
    final base = TextStyle(
        fontSize: 15,
        height: 1.45,
        color: t.mine ? Colors.white : (t.failed ? coral : strong));
    return Align(
      alignment: t.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: 640),
        decoration: BoxDecoration(
          color: t.mine ? mineBubble : surface,
          borderRadius: BorderRadius.circular(18),
          border: t.mine ? null : Border.all(color: t.failed ? coral : inkLine),
        ),
        child: SelectableText.rich(
            TextSpan(children: _spans(t.text, base), style: base)),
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

  Widget turn(_Turn t) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (t.attached.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 6,
                children: [for (final a in t.attached) chip(a)]),
          ),
        bubble(t),
        for (final f in t.files)
          Align(
              alignment: Alignment.centerLeft,
              child: FileCard(
                  file: f,
                  themes: themes,
                  onMade: (made) {
                    if (mounted) setState(() => t.files.add(made));
                    down();
                  })),
        for (final e in t.emails)
          Align(
              alignment: Alignment.centerLeft,
              child: EmailCard(
                  draft: e,
                  onSent: () {
                    if (mounted) setState(() {});
                  })),
      ]);

  Widget thinking() => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: inkLine)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: 16,
                height: 16,
                child:
                    CircularProgressIndicator(strokeWidth: 2, color: accent)),
            const SizedBox(width: 10),
            Text('Working on it', style: TextStyle(color: inkMuted)),
          ]),
        ),
      );

  Widget body() {
    if (state == 'checking') return Center(child: BrandSpinner());
    if (state != 'ready') return notReady();
    if (turns.isEmpty) return welcome();
    return ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: turns.length + (waiting ? 1 : 0),
      itemBuilder: (c, i) => i == turns.length ? thinking() : turn(turns[i]),
    );
  }

  Widget composer() {
    final on = state == 'ready';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (pending.isNotEmpty || uploading > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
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
            onPressed: on && !waiting ? attach : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: CallbackShortcuts(
              bindings: {
                SingleActivator(LogicalKeyboardKey.enter): () => send(),
              },
              child: TextField(
                controller: input,
                focusNode: focus,
                enabled: on,
                minLines: 1,
                maxLines: 5,
                maxLength: 4000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Ask Brightforth AI',
                  counterText: '',
                  filled: true,
                  fillColor: surface,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(26),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Send',
            onPressed: on && !waiting && uploading == 0 ? () => send() : null,
            icon: const Icon(Icons.arrow_upward),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 860),
          child: Column(children: [
            header(),
            Expanded(child: body()),
            composer(),
          ]),
        ),
      );
}
