// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/pictures.dart';
import '../../../messenger/presentation/screens/chats.dart';
import '../../data/repositories/social_repository.dart';
import 'profile.dart';

/// Asks for the words of a post and, for a new one, up to four pictures. Returns text and picture ids, or null.
Future<Map<String, dynamic>?> composePost(BuildContext context,
    {String title = 'New post', String text = '', bool withPictures = true}) {
  final controller = TextEditingController(text: text);
  final ids = <String>[];
  var busy = false;
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                      controller: controller,
                      minLines: 3,
                      maxLines: 8,
                      maxLength: 10000,
                      decoration: const InputDecoration(
                          labelText: 'What are you working on?')),
                  if (withPictures) ...[
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (var i = 0; i < ids.length; i++)
                        Chip(
                            label: Text('Picture ${i + 1}'),
                            onDeleted: () => setState(() => ids.removeAt(i))),
                    ]),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(busy ? 'Uploading...' : 'Add a picture'),
                      onPressed: busy || ids.length >= 4
                          ? null
                          : () async {
                              setState(() => busy = true);
                              try {
                                final id = await Media.pickAndUpload();
                                if (id != null) ids.add(id);
                              } catch (e) {
                                if (c.mounted) toast(c, Api.message(e));
                              }
                              if (c.mounted) setState(() => busy = false);
                            },
                    ),
                  ],
                ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: busy
                  ? null
                  : () => Navigator.pop(c, <String, dynamic>{
                        'text': controller.text.trim(),
                        'media': List<String>.of(ids),
                      }),
              child: Text(withPictures ? 'Post' : 'Save')),
        ],
      ),
    ),
  );
}

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  static const _pageSize = 20;
  String scope = 'all';
  final List<Map<String, dynamic>> posts = [];
  int page = 0;
  int _run = 0;
  bool loading = true;
  bool more = false;
  String? problem;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => load(true));
  }

  Future<void> load(bool fresh) async {
    final run = ++_run;
    final want = fresh ? 0 : page + 1;
    setState(() {
      loading = true;
      problem = null;
    });
    try {
      final rows = await SocialRepository.getFeed(want, scope) as List;
      final next = [
        for (final r in rows) Map<String, dynamic>.from(r as Map),
      ];
      if (!mounted || run != _run) return;
      setState(() {
        if (fresh) posts.clear();
        posts.addAll(next);
        page = want;
        more = next.length >= _pageSize;
        loading = false;
      });
    } catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        problem = Api.message(e);
        loading = false;
      });
    }
  }

  void switchTo(String next) {
    if (next == scope) return;
    setState(() {
      scope = next;
      posts.clear();
    });
    load(true);
  }

  Future<void> create() async {
    final v = await composePost(context);
    if (v == null || v['text'].toString().isEmpty || !mounted) return;
    await attempt(context, () async {
      await SocialRepository.postPosts(
          {'text': v['text'], 'media': v['media']});
      await load(true);
    });
  }

  Future<void> edit(Map<String, dynamic> p) async {
    final v = await composePost(context,
        title: 'Edit post', text: p['text'].toString(), withPictures: false);
    if (v == null || v['text'].toString().isEmpty || !mounted) return;
    await attempt(context, () async {
      final res =
          await SocialRepository.putPostsById(p['id'], {'text': v['text']});
      if (!mounted) return;
      setState(() => p.addAll(Map<String, dynamic>.from(res as Map)));
    });
  }

  Future<void> remove(Map<String, dynamic> p) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this post?'),
        content: const Text('Its likes and comments go with it.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep it')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await attempt(context, () async {
      await SocialRepository.deletePostsById(p['id']);
      if (mounted) setState(() => posts.remove(p));
    });
  }

  Future<void> comments(Map<String, dynamic> p) async {
    await attempt(context, () async {
      final rows = [
        for (final r
            in await SocialRepository.getPostsComments(p['id']) as List)
          Map<String, dynamic>.from(r as Map),
      ];
      if (!mounted) return;
      final me = Api.user['id'];
      final add = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(
          builder: (c, setDialog) => AlertDialog(
            title: const Text('Comments'),
            content: SizedBox(
              width: 400,
              child: ListView(shrinkWrap: true, children: [
                for (final r in rows)
                  ListTile(
                    title: Text((r['authorName'] ?? 'Member').toString()),
                    subtitle: Text(r['text'].toString()),
                    trailing: r['authorId'] == me || p['authorId'] == me
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'Remove comment',
                            onPressed: () async {
                              try {
                                await SocialRepository.deletePostsCommentsById(
                                    p['id'], r['id']);
                                setDialog(() => rows.remove(r));
                              } catch (e) {
                                if (c.mounted) toast(c, Api.message(e));
                              }
                            })
                        : null,
                  ),
                if (rows.isEmpty) const Text('No comments yet'),
              ]),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Close')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Add')),
            ],
          ),
        ),
      );
      if (mounted) setState(() => p['comments'] = rows.length);
      if (add != true || !mounted) return;
      final v = await ask(context, 'Add a comment', ['Comment']);
      if (v == null || v[0].isEmpty) return;
      await SocialRepository.postPostsComments(p['id'], {'text': v[0]});
      if (mounted) setState(() => p['comments'] = rows.length + 1);
    });
  }

  Widget card(Map<String, dynamic> p) {
    final mine = p['authorId'] == Api.user['id'];
    final media = (p['media'] as List?) ?? const [];
    final edited = p['editedAt'] != null ? ', edited' : '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: () => openProfile(context, p['authorId'].toString()),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((p['authorName'] ?? 'Member').toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${ago(p['createdAt'])}$edited',
                          style: TextStyle(color: inkMuted, fontSize: 12)),
                    ]),
              ),
            ),
            if (mine)
              PopupMenuButton<String>(
                onSelected: (v) => v == 'edit' ? edit(p) : remove(p),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
          ]),
          const SizedBox(height: 8),
          Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(p['text'].toString())),
          if (media.isNotEmpty) ...[
            const SizedBox(height: 10),
            PictureStrip(urls: [for (final m in media) Media.url(m)]),
          ],
          OverflowBar(children: [
            TextButton.icon(
              icon: Icon(
                  p['liked'] == true ? Icons.favorite : Icons.favorite_border),
              label: Text('${p['likes']}'),
              onPressed: () => attempt(context, () async {
                final liked = p['liked'] == true;
                final res = liked
                    ? await SocialRepository.deletePostsLike(p['id'])
                    : await SocialRepository.putPostsLike(p['id']);
                if (!mounted) return;
                setState(() => p.addAll(Map<String, dynamic>.from(res as Map)));
              }),
            ),
            TextButton.icon(
              icon: const Icon(Icons.mode_comment_outlined),
              label: Text('${p['comments']}'),
              onPressed: () => comments(p),
            ),
            if (!mine)
              TextButton(
                onPressed: () => attempt(context, () async {
                  await SocialRepository.putFollowsById(p['authorId']);
                  if (mounted) toast(context, 'You are following them');
                }),
                child: const Text('Follow'),
              ),
            if (!mine)
              TextButton(
                onPressed: () =>
                    openPrivateChat(context, p['authorId'].toString()),
                child: const Text('Message'),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () => load(true),
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                    label: const Text('Everyone'),
                    selected: scope == 'all',
                    onSelected: (_) => switchTo('all')),
                ChoiceChip(
                    label: const Text('Following'),
                    selected: scope == 'following',
                    onSelected: (_) => switchTo('following')),
                FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('New post'),
                    onPressed: create),
              ]),
          const SizedBox(height: 8),
          if (problem != null)
            EmptyState(problem!, icon: Icons.cloud_off_outlined),
          if (problem == null && !loading && posts.isEmpty)
            EmptyState(scope == 'following'
                ? 'Nobody you follow has posted yet. Follow people from the Everyone tab.'
                : 'No posts yet. Share your work.'),
          for (final p in posts) card(p),
          if (loading)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: BrandSpinner())),
          if (!loading && more)
            Center(
                child: TextButton(
                    onPressed: () => load(false),
                    child: const Text('Load more'))),
        ]),
      );
}
