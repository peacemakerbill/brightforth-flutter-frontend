// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/backgrounds.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/social_repository.dart';
import 'post_card.dart';

/// 1200 becomes 1.2K and 1500000 becomes 1.5M, so a count always fits under a profile picture.
String compact(Object? n) {
  final v = (n is num ? n : num.tryParse('${n ?? 0}') ?? 0).toDouble();
  String trim(double x) {
    final s = x.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  if (v >= 1000000) return '${trim(v / 1000000)}M';
  if (v >= 10000) return '${(v / 1000).round()}K';
  if (v >= 1000) return '${trim(v / 1000)}K';
  return '${v.round()}';
}

/// A count with its label, like the numbers beside a profile picture.
class ProfileStat extends StatelessWidget {
  const ProfileStat(
      {super.key, required this.label, required this.value, this.onTap});
  final String label;
  final Object? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(compact(value),
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800, color: strong)),
            SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: inkMuted)),
          ]),
        ),
      );
}

/// Five stars, filled to the rating.
class StarRow extends StatelessWidget {
  const StarRow(this.stars, {super.key, this.size = 16});
  final num stars;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
              stars >= i
                  ? Icons.star_rounded
                  : (stars >= i - 0.5
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded),
              size: size,
              color: Color(0xFFF5A623)),
      ]);
}

/// The top of a profile: picture, counts, name, what the person does, and the buttons that matter.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.name,
    required this.stats,
    this.username,
    this.headline,
    this.bio,
    this.location,
    this.avatarUrl,
    this.skills = const [],
    this.rating,
    this.reviews = 0,
    this.badges = const [],
    this.actions,
    this.onAvatarTap,
    this.onReviews,
  });
  final String name;
  final String? username, headline, bio, location;
  final Object? avatarUrl;
  final List<String> skills;
  final num? rating;
  final int reviews;
  final List<Widget> stats;
  final List<Widget> badges;
  final Widget? actions;
  final VoidCallback? onAvatarTap, onReviews;

  Widget picture(double size) {
    final face = Container(
      padding: EdgeInsets.all(3),
      decoration: BoxDecoration(
          shape: BoxShape.circle, border: Border.all(color: accent, width: 2)),
      child: Initial(name, size: size, url: avatarUrl),
    );
    if (onAvatarTap == null) return face;
    return GestureDetector(
      onTap: onAvatarTap,
      child: Stack(children: [
        face,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.all(6),
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
                border: Border.all(color: surface, width: 2)),
            child:
                Icon(Icons.camera_alt_rounded, size: 14, color: Colors.white),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 560;
        final size = wide ? 112.0 : 78.0;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            picture(size),
            SizedBox(width: wide ? 36 : 14),
            Expanded(
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: stats)),
          ]),
          SizedBox(height: 14),
          Text(name,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, color: strong)),
          if ((username ?? '').isNotEmpty)
            Text('@$username', style: TextStyle(color: inkMuted)),
          if ((headline ?? '').isNotEmpty)
            Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(headline!,
                    style:
                        TextStyle(fontWeight: FontWeight.w600, color: strong))),
          if (rating != null)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: InkWell(
                onTap: onReviews,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  StarRow(rating!),
                  SizedBox(width: 6),
                  Text(
                      '${rating!.toStringAsFixed(1)}  ($reviews ${reviews == 1 ? 'review' : 'reviews'})',
                      style: TextStyle(color: inkMuted, fontSize: 13)),
                ]),
              ),
            ),
          if ((location ?? '').isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.place_outlined, size: 15, color: inkMuted),
                SizedBox(width: 4),
                Flexible(
                    child: Text(location!, style: TextStyle(color: inkMuted))),
              ]),
            ),
          if ((bio ?? '').isNotEmpty)
            Padding(padding: EdgeInsets.only(top: 8), child: Text(bio!)),
          if (skills.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 10),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final s in skills)
                  Chip(
                      label: Text(s),
                      visualDensity: VisualDensity.compact,
                      side: BorderSide(color: inkLine)),
              ]),
            ),
          if (badges.isNotEmpty)
            Padding(
                padding: EdgeInsets.only(top: 10),
                child: Wrap(spacing: 8, runSpacing: 8, children: badges)),
          if (actions != null)
            Padding(padding: EdgeInsets.only(top: 14), child: actions!),
        ]);
      });
}

/// The posts of a person as small squares: the first picture, a video marker, or the words on their background.
class PostGrid extends StatelessWidget {
  const PostGrid({super.key, required this.posts, required this.onOpen});
  final List<Map<String, dynamic>> posts;
  final void Function(Map<String, dynamic> post) onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        final columns = w >= 900 ? 5 : (w >= 600 ? 4 : 3);
        return GridView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.82),
          itemCount: posts.length,
          itemBuilder: (_, i) =>
              _GridTile(post: posts[i], onTap: () => onOpen(posts[i])),
        );
      });
}

class _GridTile extends StatelessWidget {
  const _GridTile({required this.post, required this.onTap});
  final Map<String, dynamic> post;
  final VoidCallback onTap;

  Widget face(Map<String, dynamic> src) {
    final items = Attachments.of(src);
    if (items.isNotEmpty) {
      final first = items.first;
      if (first['kind'] == 'video') {
        return Container(
            color: Color(0xFF16161A),
            child: Center(
                child: Icon(Icons.play_circle_outline,
                    color: Colors.white70, size: 42)));
      }
      return Image.network(Media.url(first['id']),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(color: tint));
    }
    final text = (src['text'] ?? '').toString();
    final bg = backgroundFor(src['background']);
    if (bg != null) {
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
              width: 240,
              height: 292,
              child:
                  BackgroundPost(background: bg, text: text, minHeight: 292)),
        ),
      );
    }
    return Container(
      color: tint,
      padding: EdgeInsets.all(10),
      alignment: Alignment.center,
      child: Text(text.isEmpty ? 'Post' : text,
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(color: strong, fontSize: 13)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shared = post['kind'] == 'REPOST' && post['original'] is Map;
    final src = shared ? asMap(post['original']) : post;
    final count = (post['likes'] as num?) ?? 0;
    final many = Attachments.of(src).length > 1;
    return InkWell(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(fit: StackFit.expand, children: [
          face(src),
          if (shared || many)
            Positioned(
                top: 6,
                right: 6,
                child: Icon(shared ? Icons.repeat : Icons.collections,
                    size: 16, color: Colors.white)),
          Positioned(
            left: 6,
            bottom: 6,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.favorite, size: 12, color: Colors.white),
                SizedBox(width: 4),
                Text(compact(count),
                    style: TextStyle(color: Colors.white, fontSize: 11)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A row of people to follow that scrolls sideways.
class PeopleStrip extends StatelessWidget {
  const PeopleStrip(
      {super.key,
      required this.people,
      required this.followed,
      required this.onFollow,
      required this.onOpen,
      this.title = 'People you may know'});
  final List<Map<String, dynamic>> people;
  final Set<String> followed;
  final void Function(Map<String, dynamic> person) onFollow;
  final void Function(Map<String, dynamic> person) onOpen;
  final String title;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Text(title,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: strong)),
      ),
      SizedBox(
        height: 190,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: people.length,
          separatorBuilder: (_, __) => SizedBox(width: 10),
          itemBuilder: (_, i) {
            final p = people[i];
            final id = p['id'].toString();
            final on = followed.contains(id);
            final name = (p['name'] ?? 'Member').toString();
            final line = (p['headline'] ?? '').toString();
            return SizedBox(
              width: 150,
              child: Card(
                margin: EdgeInsets.zero,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onOpen(p),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(10, 14, 10, 12),
                    child: Column(children: [
                      Initial(name, size: 58, url: p['avatarUrl']),
                      SizedBox(height: 8),
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: strong)),
                      Text(
                          line.isNotEmpty
                              ? line
                              : '${compact(p['followers'])} followers',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: inkMuted, fontSize: 12)),
                      Spacer(),
                      SizedBox(
                        width: double.infinity,
                        child: on
                            ? OutlinedButton(
                                onPressed: () => onFollow(p),
                                child: Text('Following'))
                            : FilledButton(
                                onPressed: () => onFollow(p),
                                child: Text('Follow')),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

/// Asks for new profile words and saves them. An empty answer keeps what is there. True when something was saved.
Future<bool> editPublicProfile(
    BuildContext context, Map<String, dynamic> profile) async {
  String keep(String typed, Object? old) =>
      typed.isEmpty ? (old ?? '').toString() : typed;
  final v = await ask(context, 'Edit your profile', [
    'Headline (empty keeps the current one)',
    'About you (empty keeps the current text)',
    'Where you are (empty keeps the current place)',
    'Skills, separated by commas (empty keeps the current ones)',
  ]);
  if (v == null || !context.mounted) return false;
  var saved = false;
  await attempt(context, () async {
    await SocialRepository.putProfilesMe({
      'headline': keep(v[0], profile['headline']),
      'bio': keep(v[1], profile['bio']),
      'location': keep(v[2], profile['location']),
      'avatarUrl': profile['avatarUrl'],
      'skills': v[3].isEmpty
          ? (profile['skills'] as List?) ?? const []
          : [
              for (final s in v[3].split(','))
                if (s.trim().isNotEmpty) s.trim(),
            ],
    });
    saved = true;
  });
  return saved;
}

/// Lets the person pick a picture, uploads it and makes it their profile picture. True when it was saved.
Future<bool> changeProfilePicture(
    BuildContext context, Map<String, dynamic> profile) async {
  var saved = false;
  await attempt(context, () async {
    final id = await Media.pickAndUpload();
    if (id == null) return;
    await SocialRepository.putProfilesMe({
      'headline': profile['headline'],
      'bio': profile['bio'],
      'location': profile['location'],
      'avatarUrl': '/api/v1/media/$id',
      'skills': (profile['skills'] as List?) ?? const [],
    });
    saved = true;
  });
  if (saved && context.mounted) toast(context, 'Your picture is updated');
  return saved;
}

/// Follows or unfollows one person.
Future<void> setFollowing(String userId, bool follow) => follow
    ? SocialRepository.putFollowsById(userId)
    : SocialRepository.deleteFollowsById(userId);

/// The signed-in person's id, as text.
String get myId => Api.user['id'].toString();

/// One line of contact or place details, shown as a chip. Tapping it copies the text.
class ContactChip extends StatelessWidget {
  const ContactChip(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: Icon(icon, size: 18, color: accent),
        label: Text(text),
        backgroundColor: tint,
        side: BorderSide(color: inkLine),
        visualDensity: VisualDensity.compact,
        tooltip: 'Copy',
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: text));
          if (context.mounted) toast(context, 'Copied');
        },
      );
}
