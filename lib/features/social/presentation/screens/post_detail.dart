// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import '../widgets/person_panel.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/emoji/emoji.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/social_repository.dart';
import '../widgets/post_card.dart';
import 'composer.dart';
import 'profile.dart';

/// Opens a post with its comments.
Future<void> openPost(BuildContext context, Map<String, dynamic> post,
        {VoidCallback? onRemoved}) =>
    Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => PostScreen(post: post, onRemoved: onRemoved)));

/// Opens a post that is only known by its id, for example the one inside a quote.
Future<void> openPostById(BuildContext context, Object? id) async {
  try {
    final post = asMap(await SocialRepository.getPost(id));
    if (context.mounted) await openPost(context, post);
  } catch (e) {
    if (context.mounted) toast(context, Api.message(e));
  }
}

/// A post, with the comments under it in threads: replies sit under the comment they answer.
class PostScreen extends StatefulWidget {
  const PostScreen({super.key, required this.post, this.onRemoved});
  final Map<String, dynamic> post;
  final VoidCallback? onRemoved;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 12);

  @override
  Future<void> liveReload() async {
    await refreshPost();
    if (loading || page > 0) return;
    final run = _run;
    final rows = [
      for (final r
          in await SocialRepository.getPostComments(post['id'], sort, 0)
              as List)
        asMap(r),
    ];
    if (!mounted || run != _run) return;
    setState(() {
      comments
        ..clear()
        ..addAll(rows);
      more = rows.length >= _pageSize;
    });
  }

  static const _pageSize = 20;
  Map<String, dynamic> get post => widget.post;
  final List<Map<String, dynamic>> comments = [];
  final Map<String, List<Map<String, dynamic>>> threads = {};
  final Set<String> opening = {};
  final text = TextEditingController();
  final focus = FocusNode();
  String sort = 'top';
  int page = 0;
  int _run = 0;
  bool loading = true;
  bool more = false;
  bool sending = false;
  bool uploading = false;
  String? problem;
  Map<String, dynamic>? replyingTo;
  Uploaded? picture;

  @override
  void initState() {
    super.initState();
    text.addListener(() => setState(() {}));
    Future.microtask(() async {
      await loadComments(true);
      await refreshPost();
    });
  }

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> refreshPost() async {
    try {
      final fresh = asMap(await SocialRepository.getPost(post['id']));
      if (mounted) setState(() => post.addAll(fresh));
    } catch (_) {
      // The post stays as it was shown.
    }
  }

  Future<void> loadComments(bool fresh) async {
    final run = ++_run;
    final want = fresh ? 0 : page + 1;
    setState(() {
      loading = true;
      problem = null;
    });
    try {
      final rows = [
        for (final r
            in await SocialRepository.getPostComments(post['id'], sort, want)
                as List)
          asMap(r),
      ];
      if (!mounted || run != _run) return;
      setState(() {
        if (fresh) {
          comments.clear();
          threads.clear();
        }
        comments.addAll(rows);
        page = want;
        more = rows.length >= _pageSize;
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

  Future<void> openThread(Map<String, dynamic> top) async {
    final id = top['id'].toString();
    setState(() => opening.add(id));
    try {
      final rows = [
        for (final r in await SocialRepository.getReplies(id) as List) asMap(r),
      ];
      if (mounted) setState(() => threads[id] = rows);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
    if (mounted) setState(() => opening.remove(id));
  }

  String rootOf(Map<String, dynamic> c) => (c['rootId'] ?? c['id']).toString();

  Map<String, dynamic>? topOf(Map<String, dynamic> c) {
    final root = rootOf(c);
    for (final t in comments) {
      if (t['id'] == root) return t;
    }
    return null;
  }

  void startReply(Map<String, dynamic> c) {
    setState(() => replyingTo = c);
    focus.requestFocus();
  }

  Future<void> attach() async {
    setState(() => uploading = true);
    try {
      final got = await Media.pickPicture(context: context);
      if (got != null && mounted) setState(() => picture = got);
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
    if (mounted) setState(() => uploading = false);
  }

  Future<void> send() async {
    final words = text.text.trim();
    if (words.isEmpty && picture == null) return;
    final parent = replyingTo;
    setState(() => sending = true);
    try {
      final made = asMap(await SocialRepository.postPostsComments(
          post['id'],
          {
            'text': words,
            if (parent != null) 'parentId': parent['id'],
            if (picture != null) 'media': picture!.id,
          },
          key: Api.newKey()));
      if (!mounted) return;
      setState(() {
        if (parent == null) {
          if (sort == 'old') {
            comments.add(made);
          } else {
            comments.insert(0, made);
          }
        } else {
          final top = topOf(parent);
          final root = rootOf(parent);
          if (top != null) {
            top['replies'] = ((top['replies'] as num?)?.toInt() ?? 0) + 1;
          }
          final list = threads[root];
          if (list != null) list.add(made);
        }
        post['comments'] = ((post['comments'] as num?)?.toInt() ?? 0) + 1;
        text.clear();
        picture = null;
        replyingTo = null;
        sending = false;
      });
      if (parent != null && threads[rootOf(parent)] == null) {
        final top = topOf(parent);
        if (top != null) await openThread(top);
      }
    } catch (e) {
      if (mounted) {
        setState(() => sending = false);
        toast(context, Api.message(e));
      }
    }
  }

  Future<void> like(Map<String, dynamic> c) => attempt(context, () async {
        final res = c['liked'] == true
            ? await SocialRepository.deleteCommentsLike(c['id'])
            : await SocialRepository.putCommentsLike(c['id']);
        if (mounted) setState(() => c.addAll(asMap(res)));
      });

  Future<void> edit(Map<String, dynamic> c) async {
    final v = await editText(context,
        title: 'Edit comment', text: (c['text'] ?? '').toString(), most: 4000);
    if (v == null || v.isEmpty || !mounted) return;
    await attempt(context, () async {
      final res = await SocialRepository.putComments(c['id'], {'text': v});
      if (mounted) setState(() => c.addAll(asMap(res)));
    });
  }

  Future<void> remove(Map<String, dynamic> c) async {
    final replies = (c['replies'] as num?)?.toInt() ?? 0;
    final sure = await confirmPanel(context,
        title: 'Delete this comment?',
        message: c['rootId'] == null && replies > 0
            ? 'Its $replies ${replies == 1 ? 'reply' : 'replies'} will be deleted too.'
            : 'This cannot be undone.',
        confirm: 'Delete',
        cancel: 'Keep it',
        danger: true);
    if (sure != true || !mounted) return;
    await attempt(context, () async {
      await SocialRepository.deletePostsCommentsById(post['id'], c['id']);
      if (replyingTo != null && replyingTo!['id'] == c['id']) replyingTo = null;
      await loadComments(true);
      await refreshPost();
    });
  }

  Widget commentTile(Map<String, dynamic> c, {bool reply = false}) {
    final me = Api.user['id'];
    final mine = c['authorId'] == me;
    final canRemove = mine || post['authorId'] == me;
    final likes = (c['likes'] as num?)?.toInt() ?? 0;
    final liked = c['liked'] == true;
    final items = Attachments.of(c);
    final directReply = reply && c['parentId'] != c['rootId'];
    return Padding(
      padding: EdgeInsets.only(left: reply ? 42 : 0, top: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
            onTap: () => showPerson(context, c['authorId'].toString(),
                name: (c['authorName'] ?? '').toString()),
            child: Initial((c['authorName'] ?? '').toString(),
                size: reply ? 28 : 34, url: c['authorAvatar'])),
        SizedBox(width: 8),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                  color: tint, borderRadius: BorderRadius.circular(14)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                          child: GestureDetector(
                              onTap: () => openProfile(
                                  context, c['authorId'].toString()),
                              child: Text(
                                  (c['authorName'] ?? 'Member').toString(),
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5)))),
                      if (c['authorId'] == post['authorId']) ...[
                        SizedBox(width: 6),
                        Container(
                          padding:
                              EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                              border: Border.all(color: accent),
                              borderRadius: BorderRadius.circular(6)),
                          child: Text('Author',
                              style: TextStyle(
                                  color: accent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ]),
                    if (directReply && c['replyToName'] != null)
                      Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Text('Replying to ${c['replyToName']}',
                              style: TextStyle(color: inkMuted, fontSize: 12))),
                    if ((c['text'] ?? '').toString().isNotEmpty)
                      Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: SelectableText(c['text'].toString(),
                              style: TextStyle(height: 1.35))),
                    if (items.isNotEmpty)
                      Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: 280),
                              child: Attachments(items: items))),
                  ]),
            ),
            Padding(
              padding: EdgeInsets.only(left: 4, top: 2),
              child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 14,
                  children: [
                    Text(
                        '${ago(c['createdAt'])}${c['editedAt'] != null ? ' (edited)' : ''}',
                        style: TextStyle(color: inkMuted, fontSize: 12)),
                    InkWell(
                        onTap: () => like(c),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(liked ? Icons.favorite : Icons.favorite_border,
                                size: 15,
                                color:
                                    liked ? reactionColors['LOVE'] : inkMuted),
                            if (likes > 0) ...[
                              SizedBox(width: 4),
                              Text('$likes',
                                  style:
                                      TextStyle(color: inkMuted, fontSize: 12)),
                            ],
                          ]),
                        )),
                    InkWell(
                        onTap: () => startReply(c),
                        child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text('Reply',
                                style: TextStyle(
                                    color: inkMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700)))),
                    if (mine || canRemove)
                      PopupMenuButton<String>(
                        tooltip: 'More',
                        padding: EdgeInsets.zero,
                        child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Icon(Icons.more_horiz,
                                size: 18, color: inkMuted)),
                        onSelected: (v) => v == 'edit' ? edit(c) : remove(c),
                        itemBuilder: (_) => [
                          if (mine)
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      )
                    else
                      InkWell(
                          onTap: () => reportThis(context, 'COMMENT', c['id']),
                          child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 6),
                              child: Text('Report',
                                  style: TextStyle(
                                      color: inkMuted, fontSize: 12)))),
                  ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget thread(Map<String, dynamic> top) {
    final id = top['id'].toString();
    final count = (top['replies'] as num?)?.toInt() ?? 0;
    final loaded = threads[id];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      commentTile(top),
      if (loaded != null) ...[
        for (final r in loaded) commentTile(r, reply: true),
        if (loaded.isNotEmpty)
          Padding(
              padding: EdgeInsets.only(left: 42),
              child: TextButton(
                  onPressed: () => setState(() => threads.remove(id)),
                  child: Text('Hide replies'))),
      ] else if (count > 0)
        Padding(
          padding: EdgeInsets.only(left: 42),
          child: TextButton.icon(
              icon: opening.contains(id)
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.subdirectory_arrow_right, size: 16),
              label: Text('View $count ${count == 1 ? 'reply' : 'replies'}'),
              onPressed: opening.contains(id) ? null : () => openThread(top)),
        ),
    ]);
  }

  Widget inputBar() {
    final target = replyingTo;
    return Material(
      color: surface,
      elevation: 6,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (target != null)
              Row(children: [
                Expanded(
                    child: Text(
                        'Replying to ${target['authorName'] ?? 'Member'}',
                        style: TextStyle(color: inkMuted, fontSize: 13))),
                IconButton(
                    tooltip: 'Cancel reply',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => replyingTo = null)),
              ]),
            if (picture != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Stack(children: [
                    ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(Media.url(picture!.id),
                            width: 84,
                            height: 84,
                            fit: BoxFit.cover,
                            errorBuilder: (x, e, s) =>
                                Container(width: 84, height: 84, color: tint))),
                    Positioned(
                        top: 2,
                        right: 2,
                        child: GestureDetector(
                            onTap: () => setState(() => picture = null),
                            child: Container(
                                padding: EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle),
                                child: Icon(Icons.close,
                                    size: 14, color: Colors.white)))),
                  ]),
                ),
              ),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              IconButton(
                  tooltip: 'Add a picture or GIF',
                  icon: uploading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.image_outlined),
                  onPressed: uploading || picture != null ? null : attach),
              Expanded(
                child: TextField(
                  controller: text,
                  focusNode: focus,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 4000,
                  textCapitalization: TextCapitalization.sentences,
                  buildCounter: (c,
                          {required currentLength,
                          required isFocused,
                          maxLength}) =>
                      null,
                  decoration: InputDecoration(
                      hintText:
                          target == null ? 'Write a comment' : 'Write a reply',
                      isDense: true,
                      suffixIcon: EmojiButton(controller: text)),
                ),
              ),
              IconButton(
                  tooltip: 'Send',
                  icon: sending
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.send_rounded, color: accent),
                  onPressed: sending ||
                          uploading ||
                          (text.text.trim().isEmpty && picture == null)
                      ? null
                      : send),
            ]),
          ]),
        ),
      ),
    );
  }

  static const _sorts = {'top': 'Top', 'new': 'Newest', 'old': 'Oldest'};

  @override
  Widget build(BuildContext context) {
    final count = (post['comments'] as num?)?.toInt() ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text('Post')),
      body: Column(children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              await loadComments(true);
              await refreshPost();
            },
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 720),
                child: ListView(padding: EdgeInsets.all(12), children: [
                  PostCard(
                      post: post,
                      detail: true,
                      onRemoved: (_) {
                        widget.onRemoved?.call();
                        Navigator.pop(context);
                      }),
                  Row(children: [
                    Expanded(
                        child: Text(
                            '$count ${count == 1 ? 'comment' : 'comments'}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16))),
                    PopupMenuButton<String>(
                      tooltip: 'Sort comments',
                      onSelected: (v) {
                        if (v == sort) return;
                        setState(() => sort = v);
                        loadComments(true);
                      },
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(_sorts[sort]!,
                              style: TextStyle(color: inkMuted)),
                          Icon(Icons.arrow_drop_down, color: inkMuted),
                        ]),
                      ),
                      itemBuilder: (_) => [
                        for (final e in _sorts.entries)
                          PopupMenuItem(value: e.key, child: Text(e.value)),
                      ],
                    ),
                  ]),
                  if (problem != null)
                    EmptyState(problem!, icon: Icons.cloud_off_outlined),
                  if (problem == null && !loading && comments.isEmpty)
                    EmptyState('No comments yet. Start the conversation.',
                        icon: Icons.mode_comment_outlined),
                  for (final c in comments) thread(c),
                  if (loading)
                    Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: BrandSpinner())),
                  if (!loading && more)
                    Center(
                        child: TextButton(
                            onPressed: () => loadComments(false),
                            child: Text('More comments'))),
                ]),
              ),
            ),
          ),
        ),
        Center(
            child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 720), child: inputBar())),
      ]),
    );
  }
}
