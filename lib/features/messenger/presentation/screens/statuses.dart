// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'extras.dart';
import '../../data/services/live.dart';
import '../widgets/people.dart';
import 'safety.dart';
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
    final v = await ask(context, 'New status', ['What is happening?']);
    if (v == null || v[0].isEmpty || !mounted) return;
    await post(() => StatusRepository.postStatus({'text': v[0]}));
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
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
              onPressed: posting ? null : text,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Text status')),
          OutlinedButton.icon(
              onPressed: posting ? null : media,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Photo, video or audio')),
          TextButton.icon(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PastStatusesScreen())),
              icon: const Icon(Icons.history),
              label: const Text('Past statuses')),
        ]),
        const SizedBox(height: 12),
        if (own.isNotEmpty)
          Card(
            child: ListTile(
              leading: avatar('Me'),
              title: const Text('My status'),
              subtitle:
                  Text(own.length == 1 ? '1 update' : '${own.length} updates'),
              onTap: () => view('My status', own),
            ),
          ),
        if (groups.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text('Statuses from people you follow will show up here',
                textAlign: TextAlign.center),
          ),
        for (final g in groups)
          Card(
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      width: 2.5,
                      color: (g['unseenCount'] ?? 0) > 0
                          ? accent
                          : Colors.black12),
                ),
                child: avatar(personName(g['user']), radius: 19),
              ),
              title: Text(personName(g['user'])),
              subtitle: Text((g['unseenCount'] ?? 0) > 0
                  ? '${g['unseenCount']} new'
                  : 'Seen'),
              onTap: () => view(personName(g['user']), _maps(g['statuses'])),
            ),
          ),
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
                  style: TextStyle(
                      color: Colors.white, fontSize: media == null ? 28 : 17)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = current;
    final own = s['mine'] == true;
    return Scaffold(
      backgroundColor: background(s['backgroundColor']),
      appBar: AppBar(
        backgroundColor: Colors.black26,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('${widget.title}  ${index + 1}/${items.length}'),
      ),
      body: Row(children: [
        IconButton(
            color: paper,
            icon: const Icon(Icons.chevron_left),
            onPressed: index == 0 ? null : () => go(-1)),
        Expanded(child: body()),
        IconButton(
            color: paper,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => go(1)),
      ]),
      bottomNavigationBar: SafeArea(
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
                      style:
                          TextStyle(fontSize: s['myReaction'] == e ? 30 : 22)),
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
