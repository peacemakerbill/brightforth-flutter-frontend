// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/backgrounds.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/post_video.dart';
import '../../../messenger/presentation/screens/chats.dart';
import '../../data/repositories/social_repository.dart';
import '../screens/composer.dart';
import '../screens/post_detail.dart';
import '../screens/profile.dart';

const reactionTypes = [
  'LIKE',
  'LOVE',
  'CELEBRATE',
  'SUPPORT',
  'INSIGHT',
  'LAUGH'
];

const reactionLabels = {
  'LIKE': 'Like',
  'LOVE': 'Love',
  'CELEBRATE': 'Celebrate',
  'SUPPORT': 'Support',
  'INSIGHT': 'Insightful',
  'LAUGH': 'Funny',
};

const reactionIcons = {
  'LIKE': Icons.thumb_up_alt,
  'LOVE': Icons.favorite,
  'CELEBRATE': Icons.celebration,
  'SUPPORT': Icons.volunteer_activism,
  'INSIGHT': Icons.lightbulb,
  'LAUGH': Icons.sentiment_very_satisfied,
};

const reactionColors = {
  'LIKE': Color(0xFF2F6FDE),
  'LOVE': Color(0xFFD64562),
  'CELEBRATE': Color(0xFFD98A1F),
  'SUPPORT': Color(0xFF7A55C7),
  'INSIGHT': Color(0xFF2E9D7A),
  'LAUGH': Color(0xFFD9A21F),
};

Map<String, dynamic> asMap(Object? v) =>
    Map<String, dynamic>.from((v as Map?) ?? const {});

/// A small round mark with the person's picture, or their initial when they have none.
class Initial extends StatelessWidget {
  const Initial(this.name, {super.key, this.size = 40, this.url});
  final String name;
  final double size;

  /// What a profile stores for the picture: a path on the social service or a full link. Empty shows the initial.
  final Object? url;

  Widget letter() {
    final t = name.trim();
    final first =
        t.isEmpty ? '?' : String.fromCharCodes(t.runes.take(1)).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent.withValues(alpha: 0.16),
          border: Border.all(color: accent.withValues(alpha: 0.4))),
      child: Text(first,
          style: TextStyle(
              color: strong,
              fontWeight: FontWeight.w700,
              fontSize: size * 0.4)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final picture = Media.avatar(url);
    if (picture == null) return letter();
    return ClipOval(
      child: Image.network(picture,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => letter()),
    );
  }
}

/// The pictures, GIFs or video of a post.
class Attachments extends StatelessWidget {
  const Attachments({super.key, required this.items});
  final List<Map<String, dynamic>> items;

  static List<Map<String, dynamic>> of(Map<String, dynamic> post) => [
        for (final a in (post['attachments'] as List?) ?? const []) asMap(a),
      ];

  void open(BuildContext context, int first) => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: EdgeInsets.all(8),
          child: SizedBox(
            height: MediaQuery.of(c).size.height * 0.8,
            child: Stack(children: [
              PageView(
                  controller: PageController(initialPage: first),
                  children: [
                    for (final a in items)
                      InteractiveViewer(
                          child: Image.network(Media.url(a['id']),
                              fit: BoxFit.contain,
                              errorBuilder: (x, e, s) => Center(
                                  child: Icon(Icons.broken_image_outlined,
                                      color: Colors.white54)))),
                  ]),
              Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                      tooltip: 'Close',
                      icon: Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(c))),
            ]),
          ),
        ),
      );

  Widget tile(BuildContext context, int i, {double? height}) {
    final a = items[i];
    final isGif = a['kind'] == 'gif';
    return GestureDetector(
      onTap: () => open(context, i),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(fit: StackFit.expand, children: [
          Image.network(Media.url(a['id']),
              fit: BoxFit.cover,
              loadingBuilder: (x, child, progress) =>
                  progress == null ? child : Container(color: tint),
              errorBuilder: (x, e, s) => Container(
                  color: tint,
                  child: Icon(Icons.broken_image_outlined, color: inkMuted))),
          if (isGif)
            Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(6)),
                  child: Text('GIF',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                )),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return SizedBox.shrink();
    if (items.first['kind'] == 'video') {
      return PostVideo(url: Media.url(items.first['id']));
    }
    final n = items.length;
    Widget grid;
    if (n == 1) {
      grid = ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 460),
          child: AspectRatio(aspectRatio: 4 / 3, child: tile(context, 0)));
    } else if (n == 2) {
      grid = AspectRatio(
          aspectRatio: 16 / 9,
          child: Row(children: [
            Expanded(child: tile(context, 0)),
            SizedBox(width: 3),
            Expanded(child: tile(context, 1)),
          ]));
    } else if (n == 3) {
      grid = AspectRatio(
          aspectRatio: 16 / 9,
          child: Row(children: [
            Expanded(flex: 3, child: tile(context, 0)),
            SizedBox(width: 3),
            Expanded(
                flex: 2,
                child: Column(children: [
                  Expanded(child: tile(context, 1)),
                  SizedBox(height: 3),
                  Expanded(child: tile(context, 2)),
                ])),
          ]));
    } else {
      grid = AspectRatio(
          aspectRatio: 16 / 9,
          child: Column(children: [
            Expanded(
                child: Row(children: [
              Expanded(child: tile(context, 0)),
              SizedBox(width: 3),
              Expanded(child: tile(context, 1)),
            ])),
            SizedBox(height: 3),
            Expanded(
                child: Row(children: [
              Expanded(child: tile(context, 2)),
              SizedBox(width: 3),
              Expanded(child: tile(context, 3)),
            ])),
          ]));
    }
    return ClipRRect(borderRadius: BorderRadius.circular(14), child: grid);
  }
}

/// The words of a post, cut short with a way to read the rest when they are long.
class ExpandableText extends StatefulWidget {
  const ExpandableText(this.text, {super.key, this.expanded = false});
  final String text;
  final bool expanded;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  static const _limit = 420;
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > _limit && !widget.expanded;
    final shown = long && !open
        ? '${widget.text.substring(0, _limit).trimRight()}...'
        : widget.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      widget.expanded
          ? SelectableText(shown, style: TextStyle(fontSize: 15.5, height: 1.4))
          : Text(shown, style: TextStyle(fontSize: 15.5, height: 1.4)),
      if (long)
        GestureDetector(
            onTap: () => setState(() => open = !open),
            child: Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(open ? 'Show less' : 'Show more',
                    style: TextStyle(
                        color: accent, fontWeight: FontWeight.w600)))),
    ]);
  }
}

/// What a post says: words on a background, or words with pictures, GIFs or a video.
class PostBody extends StatelessWidget {
  const PostBody({super.key, required this.post, this.full = false});
  final Map<String, dynamic> post;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final text = (post['text'] ?? '').toString();
    final bg = backgroundFor(post['background']);
    final items = Attachments.of(post);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (bg != null && text.isNotEmpty)
        BackgroundPost(background: bg, text: text)
      else if (text.isNotEmpty)
        ExpandableText(text, expanded: full),
      if (items.isNotEmpty) ...[
        if (text.isNotEmpty && bg == null) SizedBox(height: 10),
        Attachments(items: items),
      ],
    ]);
  }
}

/// A post that someone shared with their own words, shown inside the new one.
class QuotedPost extends StatelessWidget {
  const QuotedPost({super.key, required this.original, this.onTap});
  final Map<String, dynamic> original;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final gone = original['deleted'] == true;
    final items = Attachments.of(original);
    final text = (original['text'] ?? '').toString();
    final bg = backgroundFor(original['background']);
    return GestureDetector(
      onTap: gone ? null : onTap,
      child: Container(
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
            border: Border.all(color: inkLine),
            borderRadius: BorderRadius.circular(14)),
        child: gone
            ? Text('This post was removed by its author.',
                style: TextStyle(color: inkMuted))
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Initial((original['authorName'] ?? '').toString(),
                      size: 24, url: original['authorAvatar']),
                  SizedBox(width: 8),
                  Flexible(
                      child: Text(
                          (original['authorName'] ?? 'Member').toString(),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700))),
                  SizedBox(width: 6),
                  Text(ago(original['createdAt']),
                      style: TextStyle(color: inkMuted, fontSize: 12)),
                ]),
                SizedBox(height: 8),
                if (bg != null && text.isNotEmpty)
                  BackgroundPost(background: bg, text: text, minHeight: 150)
                else if (text.isNotEmpty)
                  Text(text,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(height: 1.35)),
                if (items.isNotEmpty) ...[
                  SizedBox(height: 8),
                  if (items.first['kind'] == 'video')
                    Row(children: [
                      Icon(Icons.videocam_outlined, size: 18, color: inkMuted),
                      SizedBox(width: 6),
                      Text('Video', style: TextStyle(color: inkMuted)),
                    ])
                  else
                    ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                            height: 150,
                            width: double.infinity,
                            child: Image.network(Media.url(items.first['id']),
                                fit: BoxFit.cover,
                                errorBuilder: (x, e, s) =>
                                    Container(color: tint)))),
                ],
              ]),
      ),
    );
  }
}

/// Asks which reaction to leave. Returns its type, or null.
Future<String?> chooseReaction(BuildContext context, String? current) =>
    showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text('React'),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 4, runSpacing: 4, children: [
              for (final t in reactionTypes)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pop(c, t),
                  child: Container(
                    width: 84,
                    padding: EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                        color: t == current
                            ? reactionColors[t]!.withValues(alpha: 0.14)
                            : null,
                        borderRadius: BorderRadius.circular(12)),
                    child: Column(children: [
                      Icon(reactionIcons[t],
                          color: reactionColors[t], size: 28),
                      SizedBox(height: 4),
                      Text(reactionLabels[t]!, style: TextStyle(fontSize: 12)),
                    ]),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );

/// Writes a short report against a post or a comment.
Future<void> reportThis(BuildContext context, String type, Object? id) async {
  final v = await ask(context, 'Report', ['What is wrong with it?']);
  if (v == null || v[0].isEmpty || !context.mounted) return;
  await attempt(context, () async {
    await SocialRepository.postReports(
        {'targetType': type, 'targetId': id.toString(), 'reason': v[0]});
    if (context.mounted) {
      toast(context, 'Thank you. The moderators will look at it.');
    }
  });
}

/// One post as the feed, a profile and the saved list show it.
///
/// A plain repost shows the post it shares, with the reposter named above it; reacting, commenting and reposting
/// then act on the shared post. A quote shows the person's own words with the shared post inside.
class PostCard extends StatefulWidget {
  const PostCard(
      {super.key,
      required this.post,
      required this.onRemoved,
      this.onPosted,
      this.detail = false});
  final Map<String, dynamic> post;
  final void Function(Map<String, dynamic> post) onRemoved;
  final VoidCallback? onPosted;
  final bool detail;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  Map<String, dynamic> get post => widget.post;
  bool get isRepost => post['kind'] == 'REPOST';
  Map<String, dynamic> get shown {
    if (!isRepost) return post;
    final o = post['original'];
    if (o is Map<String, dynamic>) return o;
    final m = asMap(o);
    post['original'] = m;
    return m;
  }

  bool get mine => post['authorId'] == Api.user['id'];
  bool get shownMine => shown['authorId'] == Api.user['id'];

  void merge(Object? res) {
    if (!mounted) return;
    setState(() => shown.addAll(asMap(res)));
  }

  Future<void> refresh() async {
    final fresh = await SocialRepository.getPost(shown['id']);
    merge(fresh);
  }

  void openDetail() {
    if (widget.detail) return;
    openPost(context, shown, onRemoved: () => widget.onRemoved(post)).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> react(String type) => attempt(context, () async {
        merge(await SocialRepository.putPostsReaction(shown['id'], type));
      });

  Future<void> tapReaction() async {
    if (shown['myReaction'] != null) {
      await attempt(context, () async {
        merge(await SocialRepository.deletePostsLike(shown['id']));
      });
    } else {
      await react('LIKE');
    }
  }

  Future<void> pickReaction() async {
    final t = await chooseReaction(context, shown['myReaction']?.toString());
    if (t != null && mounted) await react(t);
  }

  Future<void> repostMenu() async {
    final shared = shown['repostedByMe'] == true;
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: Icon(shared ? Icons.undo : Icons.repeat),
              title: Text(shared ? 'Undo repost' : 'Repost'),
              subtitle: Text(shared
                  ? 'Remove it from your page'
                  : 'Share it with your followers as it is'),
              onTap: () => Navigator.pop(c, 'repost')),
          ListTile(
              leading: Icon(Icons.format_quote),
              title: Text('Quote'),
              subtitle: Text('Add your own words, pictures or video'),
              onTap: () => Navigator.pop(c, 'quote')),
        ]),
      ),
    );
    if (v == null || !mounted) return;
    if (v == 'repost') {
      await attempt(context, () async {
        if (shared) {
          await SocialRepository.deletePostsRepost(shown['id']);
        } else {
          await SocialRepository.postPostsRepost(shown['id']);
        }
        await refresh();
        if (mounted) {
          toast(context, shared ? 'Repost removed' : 'Reposted');
          widget.onPosted?.call();
        }
      });
    } else {
      final made = await openComposer(context, quote: shown);
      if (made == null || !mounted) return;
      await attempt(context, refresh);
      if (mounted) {
        toast(context, 'Posted');
        widget.onPosted?.call();
      }
    }
  }

  Future<void> bookmark() => attempt(context, () async {
        final saved = shown['bookmarked'] == true;
        merge(saved
            ? await SocialRepository.deletePostsBookmark(shown['id'])
            : await SocialRepository.putPostsBookmark(shown['id']));
        if (mounted) toast(context, saved ? 'Removed from saved' : 'Saved');
      });

  Future<void> edit() async {
    final background = post['background'] != null;
    final v = await editText(context,
        title: 'Edit post',
        text: (post['text'] ?? '').toString(),
        most: background ? 300 : 10000);
    if (v == null || v.isEmpty || !mounted) return;
    await attempt(context, () async {
      final res = await SocialRepository.putPostsById(post['id'], {'text': v});
      if (!mounted) return;
      setState(() => post.addAll(asMap(res)));
    });
  }

  Future<void> remove() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(isRepost ? 'Undo this repost?' : 'Delete this post?'),
        content: Text(isRepost
            ? 'It will no longer show on your page.'
            : 'Its reactions and comments go with it. Posts that quote it stay, and say it was removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false), child: Text('Keep it')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(isRepost ? 'Undo' : 'Delete')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await attempt(context, () async {
      await SocialRepository.deletePostsById(post['id']);
      if (mounted) widget.onRemoved(post);
    });
  }

  Widget menu() => PopupMenuButton<String>(
        tooltip: 'More',
        icon: Icon(Icons.more_horiz, color: inkMuted),
        onSelected: (v) {
          switch (v) {
            case 'edit':
              edit();
            case 'delete':
              remove();
            case 'follow':
              attempt(context, () async {
                await SocialRepository.putFollowsById(shown['authorId']);
                if (mounted) toast(context, 'You are following them');
              });
            case 'message':
              openPrivateChat(context, shown['authorId'].toString());
            case 'report':
              reportThis(context, 'POST', shown['id']);
          }
        },
        itemBuilder: (_) => [
          if (mine && !isRepost)
            PopupMenuItem(value: 'edit', child: Text('Edit')),
          if (mine)
            PopupMenuItem(
                value: 'delete',
                child: Text(isRepost ? 'Undo repost' : 'Delete')),
          if (!shownMine) PopupMenuItem(value: 'follow', child: Text('Follow')),
          if (!shownMine)
            PopupMenuItem(value: 'message', child: Text('Message')),
          if (!shownMine) PopupMenuItem(value: 'report', child: Text('Report')),
        ],
      );

  Widget summary() {
    final reactions = asMap(shown['reactions']);
    final total = (shown['likes'] as num?)?.toInt() ?? 0;
    final comments = (shown['comments'] as num?)?.toInt() ?? 0;
    final shares = ((shown['reposts'] as num?)?.toInt() ?? 0) +
        ((shown['quotes'] as num?)?.toInt() ?? 0);
    if (total == 0 && comments == 0 && shares == 0) return SizedBox.shrink();
    final top = reactions.entries.toList()
      ..sort((a, b) => (b.value as num).compareTo(a.value as num));
    return Padding(
      padding: EdgeInsets.only(top: 10),
      child: Row(children: [
        if (total > 0) ...[
          for (final e in top.take(3))
            Padding(
                padding: EdgeInsets.only(right: 2),
                child: Icon(reactionIcons[e.key] ?? Icons.thumb_up_alt,
                    size: 15, color: reactionColors[e.key] ?? accent)),
          SizedBox(width: 4),
          Text('$total', style: TextStyle(color: inkMuted, fontSize: 13)),
        ],
        Spacer(),
        GestureDetector(
          onTap: openDetail,
          child: Text(
              [
                if (comments > 0)
                  '$comments ${comments == 1 ? 'comment' : 'comments'}',
                if (shares > 0) '$shares ${shares == 1 ? 'repost' : 'reposts'}',
              ].join('   '),
              style: TextStyle(color: inkMuted, fontSize: 13)),
        ),
      ]),
    );
  }

  Widget action(IconData icon, String label, VoidCallback onTap,
      {Color? color, VoidCallback? onLong, String? tip}) {
    final c = color ?? inkMuted;
    return Expanded(
      child: Tooltip(
        message: tip ?? label,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          onLongPress: onLong,
          onSecondaryTap: onLong,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 20, color: c),
              SizedBox(width: 6),
              Flexible(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: c,
                          fontSize: 13,
                          fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isRepost && shown['deleted'] == true || isRepost && shown.isEmpty) {
      return SizedBox.shrink();
    }
    final my = shown['myReaction']?.toString();
    final quoted = shown['kind'] == 'QUOTE' && shown['original'] != null
        ? asMap(shown['original'])
        : null;
    final edited = shown['editedAt'] != null ? ' (edited)' : '';
    return Card(
      margin: EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 8, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (isRepost)
            Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Icon(Icons.repeat, size: 16, color: inkMuted),
                SizedBox(width: 6),
                Flexible(
                    child: GestureDetector(
                        onTap: () =>
                            openProfile(context, post['authorId'].toString()),
                        child: Text(
                            '${mine ? 'You' : (post['authorName'] ?? 'Someone')} reposted',
                            style: TextStyle(
                                color: inkMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)))),
              ]),
            ),
          Row(children: [
            Initial((shown['authorName'] ?? '').toString(),
                url: shown['authorAvatar']),
            SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: () => openProfile(context, shown['authorId'].toString()),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((shown['authorName'] ?? 'Member').toString(),
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      Text('${ago(shown['createdAt'])}$edited',
                          style: TextStyle(color: inkMuted, fontSize: 12)),
                    ]),
              ),
            ),
            menu(),
          ]),
          SizedBox(height: 10),
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.detail ? null : openDetail,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PostBody(post: shown, full: widget.detail),
                    if (quoted != null) ...[
                      SizedBox(height: 10),
                      QuotedPost(
                          original: quoted,
                          onTap: () => openPostById(context, quoted['id'])),
                    ],
                  ]),
            ),
          ),
          Padding(padding: EdgeInsets.only(right: 8), child: summary()),
          Divider(height: 14),
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: Row(children: [
              action(
                  my == null ? Icons.thumb_up_alt_outlined : reactionIcons[my]!,
                  my == null ? 'React' : reactionLabels[my]!,
                  tapReaction,
                  color: my == null ? null : reactionColors[my],
                  onLong: pickReaction,
                  tip: 'Tap to like, hold to choose a reaction'),
              action(Icons.mode_comment_outlined, 'Comment', openDetail),
              action(Icons.repeat, 'Repost', repostMenu,
                  color: shown['repostedByMe'] == true ? accent : null),
              action(
                  shown['bookmarked'] == true
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                  'Save',
                  bookmark,
                  color: shown['bookmarked'] == true ? accent : null),
            ]),
          ),
        ]),
      ),
    );
  }
}
