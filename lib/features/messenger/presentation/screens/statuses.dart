// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/status_backdrops.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import 'extras.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import '../widgets/pills.dart';
import 'safety.dart';
import 'status_composer.dart';
import '../../data/repositories/status_repository.dart';

String get _status => '$messenger/status';

class StatusesTab extends StatefulWidget {
  const StatusesTab({super.key});
  @override
  State<StatusesTab> createState() => _StatusesTabState();
}

class _StatusesTabState extends State<StatusesTab> {
  List<Map<String, dynamic>>? mine, feed;
  String? problem;
  bool posting = false;
  late final Live live =
      Live(queues: const ['status'], onEvent: (_) => load(), onConnected: load);

  @override
  void initState() {
    super.initState();
    load();
    live.start();
  }

  List<Map<String, dynamic>> _maps(dynamic rows) => [
        for (final r in (rows is List ? rows : const []))
          Map<String, dynamic>.from(r as Map)
      ];

  Future<void> load() async {
    try {
      final got = await Future.wait(
          [StatusRepository.getStatusMine(), StatusRepository.getStatusFeed()]);
      if (!mounted) return;
      setState(() {
        mine = _maps(got[0]);
        feed = _maps(got[1]);
        problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> post(Future<dynamic> Function() send) async {
    setState(() => posting = true);
    try {
      await send();
      await load();
      if (mounted) toast(context, 'Status posted');
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => posting = false);
    }
  }

  Future<void> text() async {
    final v = await composeTextStatus(context);
    if (v == null || !mounted) return;
    await post(() => StatusRepository.postStatus(
        {'text': v.text, 'backgroundColor': v.backdropId}));
  }

  Future<void> media() async {
    final file = await openFile();
    if (file == null || !mounted) return;
    final v = await ask(context, 'New status', ['Caption (optional)']);
    if (v == null || !mounted) return;
    await post(() async => StatusRepository.postStatus(FormData.fromMap({
          'file': MultipartFile.fromBytes(await file.readAsBytes(),
              filename: file.name),
          if (v[0].isNotEmpty) 'caption': v[0],
        })));
  }

  Future<void> view(String title, List<Map<String, dynamic>> items) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => StatusViewer(title: title, items: items)));
    load();
  }

  @override
  void dispose() {
    live.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = feed, own = mine;
    if (groups == null || own == null) {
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
    final unseen = [
      for (final g in groups)
        if ((g['unseenCount'] ?? 0) > 0) g
    ];
    final viewed = [
      for (final g in groups)
        if ((g['unseenCount'] ?? 0) <= 0) g
    ];
    final myName = (Api.user['name'] ?? 'Me').toString();
    Widget heading(String label) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: inkMuted)),
        );
    Widget ring(Map<String, dynamic> g, bool fresh) {
      final user = g['user'];
      final items = _maps(g['statuses']);
      final latest = items.isEmpty ? null : items.last['createdAt'];
      final n = (g['unseenCount'] ?? 0) as num;
      final time = latest == null ? '' : ago(latest);
      return InkWell(
        onTap: () => view(personName(user), items),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(width: 2.5, color: fresh ? accent : inkLine),
              ),
              child: avatar(personName(user),
                  radius: 24,
                  url: user is Map ? user['profilePictureUrl'] : null),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(personName(user),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: strong)),
                    const SizedBox(height: 2),
                    Text(
                        [fresh ? '$n new' : 'Viewed', if (time.isNotEmpty) time]
                            .join(', '),
                        style: TextStyle(fontSize: 13.5, color: inkMuted)),
                  ]),
            ),
          ]),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        InkWell(
          onTap: own.isNotEmpty ? () => view('My status', own) : text,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(children: [
              Stack(children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        width: 2.5, color: own.isNotEmpty ? accent : inkLine),
                  ),
                  child: avatar(myName, radius: 24, url: MyPicture.url.value),
                ),
                if (own.isEmpty)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                          color: mineBubble,
                          shape: BoxShape.circle,
                          border: Border.all(color: surface, width: 2)),
                      child:
                          const Icon(Icons.add, size: 14, color: Colors.white),
                    ),
                  ),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('My status',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: strong)),
                      const SizedBox(height: 2),
                      Text(
                          own.isEmpty
                              ? 'Share what you are up to'
                              : own.length == 1
                                  ? '1 update'
                                  : '${own.length} updates',
                          style: TextStyle(fontSize: 13.5, color: inkMuted)),
                    ]),
              ),
              RoundIcon(Icons.edit_outlined,
                  tooltip: 'Text status', onTap: posting ? null : text),
              RoundIcon(Icons.photo_camera_outlined,
                  tooltip: 'Photo, video or audio',
                  onTap: posting ? null : media),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PillButton('Past statuses',
                icon: Icons.history,
                filled: false,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PastStatusesScreen()))),
          ),
        ),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
            child: Column(children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.12)),
                child: Icon(Icons.auto_awesome_motion_outlined,
                    size: 38, color: accent),
              ),
              const SizedBox(height: 18),
              Text('No updates yet',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: strong)),
              const SizedBox(height: 8),
              Text('Statuses from people you follow will show up here.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 14.5, height: 1.4, color: inkMuted)),
            ]),
          ),
        if (unseen.isNotEmpty) heading('RECENT UPDATES'),
        for (final g in unseen) ring(g, true),
        if (viewed.isNotEmpty) heading('VIEWED'),
        for (final g in viewed) ring(g, false),
      ]),
    );
  }
}

class StatusViewer extends StatefulWidget {
  const StatusViewer({super.key, required this.title, required this.items});
  final String title;
  final List<Map<String, dynamic>> items;
  @override
  State<StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<StatusViewer> {
  int index = 0;
  late final List<Map<String, dynamic>> items = [...widget.items];

  Map<String, dynamic> get current => items[index];
  String get path => '$_status/${current['id']}';

  @override
  void initState() {
    super.initState();
    seen();
  }

  void seen() {
    if (items.isEmpty || current['mine'] == true) return;
    StatusRepository.postStatusView(current['id'], {})
        .then((_) {}, onError: (_) {});
  }

  void go(int step) {
    final next = index + step;
    if (next < 0) return;
    if (next >= items.length) {
      Navigator.pop(context);
      return;
    }
    setState(() => index = next);
    seen();
  }

  Future<void> like() => attempt(context, () async {
        final liked = current['likedByMe'] == true;
        final r = liked
            ? await StatusRepository.deleteStatusLike(current['id'])
            : await StatusRepository.putStatusLike(current['id'], {});
        if (mounted && r is Map) {
          setState(() => items[index] = Map<String, dynamic>.from(r));
        }
      });

  Future<void> react(String emoji) => attempt(context, () async {
        final r = current['myReaction'] == emoji
            ? await StatusRepository.deleteStatusReaction(current['id'])
            : await StatusRepository.putStatusReaction(
                current['id'], {'emoji': emoji});
        if (mounted && r is Map) {
          setState(() => items[index] = Map<String, dynamic>.from(r));
        }
      });

  Future<void> comments() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _Comments(statusId: current['id'].toString()),
    );
  }

  Future<void> insights() => attempt(context, () async {
        final r = await StatusRepository.getStatusInsights(current['id']);
        if (!mounted) return;
        final viewers = (r['viewers'] as List? ?? []);
        final likers = {
          for (final l in (r['likers'] as List? ?? [])) l['user']?['id']
        };
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => ListView(children: [
            ListTile(
                title: Text(viewers.length == 1
                    ? 'Seen by 1 person'
                    : 'Seen by ${viewers.length} people')),
            for (final v in viewers)
              ListTile(
                leading: avatar(personName(v['user']), radius: 18),
                title: Text(personName(v['user'])),
                trailing: likers.contains(v['user']?['id'])
                    ? Icon(Icons.favorite, color: accent)
                    : null,
              ),
          ]),
        );
      });

  Future<void> delete() => attempt(context, () async {
        await StatusRepository.deleteStatusById(current['id']);
        if (!mounted) return;
        if (items.length == 1) {
          Navigator.pop(context);
          return;
        }
        setState(() {
          items.removeAt(index);
          if (index >= items.length) index = items.length - 1;
        });
      });

  Color background(dynamic hex) {
    final s = (hex ?? '').toString().replaceFirst('#', '');
    final n = s.length == 6 ? int.tryParse(s, radix: 16) : null;
    return n == null ? ink : Color(0xFF000000 | n);
  }

  Widget body() {
    final s = current;
    final backdrop = statusBackdropFor(s['backgroundColor']);
    final url = s['mediaUrl']?.toString();
    final words = (s['text'] ?? s['caption'] ?? '').toString();
    Widget? media;
    if (url != null && s['type'] == 'IMAGE') {
      media = Image.network(url,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) =>
              const Icon(Icons.broken_image_outlined, color: paper, size: 64));
    } else if (url != null) {
      media = FilledButton.icon(
        icon: Icon(s['type'] == 'AUDIO' ? Icons.graphic_eq : Icons.play_arrow),
        label: Text(s['type'] == 'AUDIO' ? 'Play audio' : 'Play video'),
        onPressed: () =>
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (media != null) Flexible(child: media),
          if (words.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(words,
                  textAlign: TextAlign.center,
                  style: backdrop != null && media == null
                      ? statusTextStyle(backdrop, words)
                      : TextStyle(
                          color: Colors.white,
                          fontSize: media == null ? 28 : 17)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = current;
    final own = s['mine'] == true;
    final backdrop = statusBackdropFor(s['backgroundColor']);
    final arrows = backdrop?.text ?? paper;
    return Scaffold(
      backgroundColor: background(s['backgroundColor']),
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black26,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('${widget.title}  ${index + 1}/${items.length}'),
      ),
      body: Stack(children: [
        if (backdrop != null)
          Positioned.fill(child: StatusBackdropView(backdrop: backdrop)),
        Padding(
          padding: EdgeInsets.only(
              top: kToolbarHeight + MediaQuery.paddingOf(context).top,
              bottom: 56 + MediaQuery.paddingOf(context).bottom),
          child: Row(children: [
            IconButton(
                color: arrows,
                icon: const Icon(Icons.chevron_left),
                onPressed: index == 0 ? null : () => go(-1)),
            Expanded(child: body()),
            IconButton(
                color: arrows,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => go(1)),
          ]),
        ),
      ]),
      bottomNavigationBar: Container(
        color: Colors.black26,
        child: SafeArea(
          child: Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
            if (own) ...[
              IconButton(
                  tooltip: 'Who saw this',
                  color: paper,
                  icon: const Icon(Icons.visibility_outlined),
                  onPressed: insights),
              IconButton(
                  tooltip: 'Delete',
                  color: paper,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: delete),
            ] else ...[
              IconButton(
                  tooltip: 'Like',
                  color: s['likedByMe'] == true ? accent : paper,
                  icon: Icon(s['likedByMe'] == true
                      ? Icons.favorite
                      : Icons.favorite_border),
                  onPressed: like),
              for (final e in const [
                '\u{1F44D}',
                '\u{1F602}',
                '\u{1F62E}',
                '\u{1F64F}'
              ])
                IconButton(
                    icon: Text(e,
                        style: TextStyle(
                            fontSize: s['myReaction'] == e ? 30 : 22)),
                    onPressed: () => react(e)),
            ],
            if (!own)
              IconButton(
                  tooltip: 'Report',
                  color: paper,
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: () =>
                      report(context, 'STATUS', current['id'].toString())),
            IconButton(
                tooltip: 'Comments',
                color: paper,
                icon: const Icon(Icons.mode_comment_outlined),
                onPressed: comments),
          ]),
        ),
      ),
    );
  }
}

class _Comments extends StatefulWidget {
  const _Comments({required this.statusId});
  final String statusId;
  @override
  State<_Comments> createState() => _CommentsState();
}

class _CommentsState extends State<_Comments> {
  final input = TextEditingController();
  List<dynamic> rows = [];

  String get path => '$_status/${widget.statusId}/comments';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => attempt(context, () async {
        final r =
            await StatusRepository.getStatusComments(widget.statusId) as List;
        if (mounted) setState(() => rows = r);
      });

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    await attempt(context, () async {
      await StatusRepository.postStatusComments(
          widget.statusId, {'content': text});
      await load();
    });
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: 420,
          child: Column(children: [
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('No comments yet'))
                  : ListView(children: [
                      for (final c in rows)
                        ListTile(
                          leading: avatar(personName(c['author']), radius: 18),
                          title: Text(personName(c['author'])),
                          subtitle: Text((c['content'] ?? '').toString()),
                          trailing: c['canDelete'] == true
                              ? IconButton(
                                  tooltip: 'Delete comment',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => attempt(context, () async {
                                        await StatusRepository
                                            .deleteStatusCommentsById(
                                                widget.statusId, c['id']);
                                        await load();
                                      }))
                              : null,
                        ),
                    ]),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: TextField(
                controller: input,
                onSubmitted: (_) => send(),
                decoration: InputDecoration(
                    hintText: 'Add a comment',
                    suffixIcon: IconButton(
                        icon: const Icon(Icons.send), onPressed: send)),
              ),
            ),
          ]),
        ),
      );
}
