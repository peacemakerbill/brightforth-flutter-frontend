// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/pictures.dart';
import '../../../messenger/presentation/screens/chats.dart';
import '../../data/repositories/social_repository.dart';

Future<void> openProfile(BuildContext context, String userId) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => PersonScreen(userId: userId)));

/// A person's page: who they are, how they are rated, and what they have posted.
class PersonScreen extends StatefulWidget {
  const PersonScreen({super.key, required this.userId});
  final String userId;

  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  static const _pageSize = 20;
  Map<String, dynamic>? data;
  final List<Map<String, dynamic>> posts = [];
  bool following = false;
  double? average;
  int reviews = 0;
  int page = 0;
  bool more = false;
  bool loadingMore = false;
  String? problem;

  bool get mine => widget.userId == Api.user['id'];
  Map<String, dynamic> get profile =>
      Map<String, dynamic>.from((data?['profile'] as Map?) ?? const {});

  @override
  void initState() {
    super.initState();
    Future.microtask(load);
  }

  Future<void> load() async {
    try {
      final d = Map<String, dynamic>.from(
          await SocialRepository.getProfilesById(widget.userId) as Map);
      final rows =
          await SocialRepository.getUsersPosts(widget.userId, 0) as List;
      var isFollowing = false;
      double? stars;
      var reviewCount = 0;
      try {
        final reviewRows =
            await SocialRepository.getReviewsById(widget.userId) as List;
        reviewCount = reviewRows.length;
        if (reviewCount > 0) {
          final sum =
              reviewRows.fold<num>(0, (a, r) => a + (r['stars'] as num));
          stars = sum / reviewCount;
        }
        if (!mine) {
          final s = await SocialRepository.getFollowsStatus(widget.userId);
          isFollowing = s is Map && s['following'] == true;
        }
      } catch (_) {
        // The page is still useful without the rating or the follow state.
      }
      if (!mounted) return;
      setState(() {
        data = d;
        posts
          ..clear()
          ..addAll([
            for (final r in rows) Map<String, dynamic>.from(r as Map),
          ]);
        page = 0;
        more = rows.length >= _pageSize;
        following = isFollowing;
        average = stars;
        reviews = reviewCount;
        problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> loadMore() async {
    setState(() => loadingMore = true);
    try {
      final rows =
          await SocialRepository.getUsersPosts(widget.userId, page + 1) as List;
      if (!mounted) return;
      setState(() {
        posts.addAll([
          for (final r in rows) Map<String, dynamic>.from(r as Map),
        ]);
        page += 1;
        more = rows.length >= _pageSize;
      });
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
    if (mounted) setState(() => loadingMore = false);
  }

  Future<void> toggleFollow() => attempt(context, () async {
        if (following) {
          await SocialRepository.deleteFollowsById(widget.userId);
        } else {
          await SocialRepository.putFollowsById(widget.userId);
        }
        await load();
      });

  Future<void> review() async {
    final v = await ask(
        context, 'Review this person', ['Stars, 1 to 5', 'What was it like?']);
    if (v == null || !mounted) return;
    final stars = int.tryParse(v[0]);
    if (stars == null || stars < 1 || stars > 5) {
      toast(context, 'Give a number of stars from 1 to 5');
      return;
    }
    await attempt(context, () async {
      await SocialRepository.postReviewsById(
          widget.userId, {'stars': stars, 'text': v[1]});
      if (mounted) toast(context, 'Thank you for the review');
      await load();
    });
  }

  Future<void> editProfile() async {
    final p = profile;
    String keep(String typed, Object? old) =>
        typed.isEmpty ? (old ?? '').toString() : typed;
    final v = await ask(context, 'Edit your profile', [
      'Headline (empty keeps the current one)',
      'About you (empty keeps the current text)',
      'Where you are (empty keeps the current place)',
      'Skills, separated by commas (empty keeps the current ones)',
    ]);
    if (v == null || !mounted) return;
    await attempt(context, () async {
      await SocialRepository.putProfilesMe({
        'headline': keep(v[0], p['headline']),
        'bio': keep(v[1], p['bio']),
        'location': keep(v[2], p['location']),
        'avatarUrl': p['avatarUrl'],
        'skills': v[3].isEmpty
            ? (p['skills'] as List?) ?? const []
            : [
                for (final s in v[3].split(','))
                  if (s.trim().isNotEmpty) s.trim(),
              ],
      });
      await load();
    });
  }

  Future<void> changePicture() async {
    final p = profile;
    await attempt(context, () async {
      final id = await Media.pickAndUpload();
      if (id == null) return;
      await SocialRepository.putProfilesMe({
        'headline': p['headline'],
        'bio': p['bio'],
        'location': p['location'],
        'avatarUrl': '/api/v1/media/$id',
        'skills': (p['skills'] as List?) ?? const [],
      });
      await load();
    });
  }

  Widget count(String label, Object? n) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${n ?? 0}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(label, style: TextStyle(color: inkMuted, fontSize: 12)),
      ]);

  Widget header() {
    final d = data!;
    final p = profile;
    final name = (d['name'] ?? 'Member').toString();
    final skills = (p['skills'] as List?) ?? const [];
    final headline = (p['headline'] ?? '').toString();
    final bio = (p['bio'] ?? '').toString();
    final place = (p['location'] ?? '').toString();
    final avatar = Media.avatar(p['avatarUrl']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
                radius: 30,
                backgroundColor: ink,
                backgroundImage: avatar == null ? null : NetworkImage(avatar),
                child: avatar != null
                    ? null
                    : Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w700)),
                    if (headline.isNotEmpty) Text(headline),
                    if (place.isNotEmpty)
                      Row(children: [
                        Icon(Icons.location_on_outlined,
                            size: 16, color: inkMuted),
                        const SizedBox(width: 4),
                        Flexible(
                            child:
                                Text(place, style: TextStyle(color: inkMuted))),
                      ]),
                  ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            count('Followers', d['followers']),
            count('Following', d['following']),
            count('Posts', d['posts']),
          ]),
          const SizedBox(height: 12),
          Text(
              average == null
                  ? 'No reviews yet'
                  : 'Rated ${average!.toStringAsFixed(1)} out of 5 from $reviews ${reviews == 1 ? 'review' : 'reviews'}',
              style: TextStyle(color: inkMuted)),
          if (bio.isNotEmpty) ...[const SizedBox(height: 12), Text(bio)],
          if (skills.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in skills) Chip(label: Text(s.toString())),
            ]),
          ],
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (mine)
              OutlinedButton.icon(
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit profile'),
                  onPressed: editProfile),
            if (mine)
              OutlinedButton.icon(
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Change picture'),
                  onPressed: changePicture),
            if (!mine)
              following
                  ? OutlinedButton(
                      onPressed: toggleFollow, child: const Text('Following'))
                  : FilledButton(
                      onPressed: toggleFollow, child: const Text('Follow')),
            if (!mine)
              OutlinedButton(
                  onPressed: () => openPrivateChat(context, widget.userId),
                  child: const Text('Message')),
            if (!mine)
              OutlinedButton(onPressed: review, child: const Text('Review')),
          ]),
        ]),
      ),
    );
  }

  Widget post(Map<String, dynamic> p) {
    final media = (p['media'] as List?) ?? const [];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ago(p['createdAt']),
              style: TextStyle(color: inkMuted, fontSize: 12)),
          const SizedBox(height: 6),
          Text(p['text'].toString()),
          if (media.isNotEmpty) ...[
            const SizedBox(height: 10),
            PictureStrip(urls: [for (final m in media) Media.url(m)]),
          ],
          const SizedBox(height: 6),
          Text('${p['likes']} likes, ${p['comments']} comments',
              style: TextStyle(color: inkMuted, fontSize: 12)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text((data?['name'] ?? 'Profile').toString())),
        body: data == null
            ? Center(
                child: problem == null
                    ? const BrandSpinner()
                    : EmptyState(problem!, icon: Icons.cloud_off_outlined))
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(padding: const EdgeInsets.all(12), children: [
                  header(),
                  const SizedBox(height: 8),
                  if (posts.isEmpty) const EmptyState('No posts yet'),
                  for (final p in posts) post(p),
                  if (more)
                    Center(
                        child: TextButton(
                            onPressed: loadingMore ? null : loadMore,
                            child: Text(
                                loadingMore ? 'Loading...' : 'Load more'))),
                ]),
              ),
      );
}
