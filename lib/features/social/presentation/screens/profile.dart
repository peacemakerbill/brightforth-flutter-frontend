// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import '../widgets/story_or_profile.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../messenger/presentation/screens/chats.dart';
import '../../data/repositories/social_repository.dart';
import '../widgets/person_panel.dart';
import '../widgets/post_card.dart';
import '../widgets/profile_parts.dart';
import '../widgets/stars.dart';
import 'connections.dart';
import 'post_detail.dart';

Future<void> openProfile(BuildContext context, String userId) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => PersonScreen(userId: userId)));

/// A person's page: picture, counts, follow and message buttons, their posts as a grid or a timeline, and their reviews.
class PersonScreen extends StatefulWidget {
  const PersonScreen({super.key, required this.userId});
  final String userId;

  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() async {
    if (loadingMore || page > 0) return;
    await load();
  }

  static const _pageSize = 20;
  Map<String, dynamic>? data;
  final List<Map<String, dynamic>> posts = [];
  List<Map<String, dynamic>> reviewRows = [];
  List<Map<String, dynamic>> people = [];
  Map<String, dynamic> contact = const {};
  final Set<String> followed = {};
  bool following = false;
  String tab = 'grid';
  int page = 0;
  bool more = false;
  bool loadingMore = false;
  String? problem;

  bool get mine => widget.userId == myId;
  Map<String, dynamic> get profile =>
      Map<String, dynamic>.from((data?['profile'] as Map?) ?? const {});

  double? get average {
    if (reviewRows.isEmpty) return null;
    final sum =
        reviewRows.fold<num>(0, (a, r) => a + ((r['stars'] as num?) ?? 0));
    return sum / reviewRows.length;
  }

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
      var reviewList = <Map<String, dynamic>>[];
      var suggested = <Map<String, dynamic>>[];
      try {
        reviewList = [
          for (final r
              in await SocialRepository.getReviewsById(widget.userId) as List)
            Map<String, dynamic>.from(r as Map),
        ];
      } catch (_) {
        // The page is still useful without the reviews.
      }
      try {
        if (!mine) {
          final s = await SocialRepository.getFollowsStatus(widget.userId);
          isFollowing = s is Map && s['following'] == true;
        }
      } catch (_) {
        // The follow button then starts as Follow.
      }
      try {
        suggested = [
          for (final r in await SocialRepository.getPeopleSuggested() as List)
            Map<String, dynamic>.from(r as Map),
        ];
      } catch (_) {
        // Suggestions are a bonus.
      }
      var details = <String, dynamic>{};
      try {
        details = Map<String, dynamic>.from(
            await AuthRepository.getPerson(widget.userId) as Map);
      } catch (_) {
        // The page is still useful without the contact details.
      }
      if (!mounted) return;
      setState(() {
        data = d;
        contact = details;
        posts
          ..clear()
          ..addAll([
            for (final r in rows) Map<String, dynamic>.from(r as Map),
          ]);
        page = 0;
        more = rows.length >= _pageSize;
        following = isFollowing;
        reviewRows = reviewList;
        people = [
          for (final s in suggested)
            if (s['id'].toString() != widget.userId && s['following'] != true)
              s,
        ];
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
        await setFollowing(widget.userId, !following);
        await load();
      });

  Future<void> followPerson(Map<String, dynamic> p) {
    final id = p['id'].toString();
    final now = !followed.contains(id);
    return attempt(context, () async {
      await setFollowing(id, now);
      if (!mounted) return;
      setState(() => now ? followed.add(id) : followed.remove(id));
    });
  }

  /// The review the signed-in person already left for this profile, if any. There is one each, and it can be edited.
  Map<String, dynamic>? get myReview {
    for (final r in reviewRows) {
      if (r['authorId'].toString() == myId) return r;
    }
    return null;
  }

  Future<void> review() async {
    final old = myReview;
    final v = await askForReview(context,
        name: (data?['name'] ?? '').toString(),
        stars: ((old?['stars'] as num?) ?? 0).toInt(),
        text: (old?['text'] ?? '').toString());
    if (v == null || !mounted) return;
    await attempt(context, () async {
      await SocialRepository.postReviewsById(
          widget.userId, {'stars': v['stars'], 'text': v['text']});
      if (mounted) {
        toast(
            context,
            old == null
                ? 'Thank you for the review'
                : 'Your review is updated');
      }
      await load();
    });
  }

  Widget actions() {
    if (mine) {
      return ProfileButtons(main: [
        FilledButton.icon(
            style: ProfileButtons.filled,
            icon: Icon(Icons.edit_outlined, size: 18),
            label: buttonText('Edit profile'),
            onPressed: () async {
              if (await editPublicProfile(context, profile)) await load();
            }),
        FilledButton.icon(
            style: ProfileButtons.quiet,
            icon: Icon(Icons.add_a_photo_outlined, size: 18),
            label: buttonText('Picture'),
            onPressed: () async {
              if (await changeProfilePicture(context, profile)) await load();
            }),
      ]);
    }
    return ProfileButtons(main: [
      following
          ? FilledButton(
              style: ProfileButtons.quiet,
              onPressed: toggleFollow,
              child: buttonText('Following'))
          : FilledButton(
              style: ProfileButtons.filled,
              onPressed: toggleFollow,
              child: buttonText('Follow')),
      FilledButton(
          style: ProfileButtons.quiet,
          onPressed: () => openPrivateChat(context, widget.userId),
          child: buttonText('Message')),
    ], round: [
      IconButton.filledTonal(
          tooltip: myReview == null ? 'Review' : 'Edit your review',
          style: IconButton.styleFrom(
              backgroundColor: tint, foregroundColor: strong),
          icon: Icon(myReview == null
              ? Icons.star_outline_rounded
              : Icons.star_rounded),
          onPressed: review),
    ]);
  }

  List<Widget> contactChips() => contactChipsFor(contact);

  String text(String key) => (contact[key] ?? '').toString().trim();

  Widget header() {
    final d = data!;
    final p = profile;
    return ProfileHeader(
      name: (d['name'] ?? 'Member').toString(),
      username: text('username'),
      badges: contactChips(),
      headline: (p['headline'] ?? '').toString(),
      bio: (p['bio'] ?? '').toString(),
      location: (p['location'] ?? '').toString(),
      avatarUrl: p['avatarUrl'],
      coverUrl: p['coverUrl'],
      skills: [
        for (final s in (p['skills'] as List?) ?? const []) s.toString()
      ],
      rating: average,
      reviews: reviewRows.length,
      onReviews: () => setState(() => tab = 'reviews'),
      onCoverTap: mine
          ? () async {
              if (await changeCoverPhoto(context)) await load();
            }
          : null,
      onFaceTap: mine
          ? null
          : () => viewFace(context, widget.userId, p['avatarUrl']),
      onAvatarTap: mine
          ? () async {
              if (await changeProfilePicture(context, p)) await load();
            }
          : null,
      stats: [
        ProfileStat(label: 'Posts', value: d['posts']),
        ProfileStat(
            label: 'Followers',
            value: d['followers'],
            onTap: mine
                ? () => openConnections(context, followers: true)
                    .then((_) => load())
                : null),
        ProfileStat(
            label: 'Following',
            value: d['following'],
            onTap: mine
                ? () => openConnections(context, followers: false)
                    .then((_) => load())
                : null),
        ProfileStat(label: 'Likes', value: d['likes']),
      ],
      actions: actions(),
    );
  }

  Widget reviewTile(Map<String, dynamic> r) {
    final name = (r['authorName'] ?? 'Member').toString();
    final text = (r['text'] ?? '').toString();
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
            onTap: () =>
                showPerson(context, r['authorId'].toString(), name: name),
            child: Initial(name, size: 40, url: r['authorAvatar'])),
        SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
                onTap: () => openProfile(context, r['authorId'].toString()),
                child:
                    Text(name, style: TextStyle(fontWeight: FontWeight.w700))),
            SizedBox(height: 2),
            Row(children: [
              StarRow((r['stars'] as num?) ?? 0, size: 15),
              if (r['authorId'].toString() == myId) ...[
                SizedBox(width: 10),
                Text('Your review',
                    style: TextStyle(color: inkMuted, fontSize: 12.5)),
                SizedBox(width: 8),
                InkWell(
                  onTap: review,
                  child: Text('Edit',
                      style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ]),
            if (text.isNotEmpty)
              Padding(padding: EdgeInsets.only(top: 4), child: Text(text)),
          ]),
        ),
      ]),
    );
  }

  List<Widget> content() {
    switch (tab) {
      case 'list':
        return [
          if (posts.isEmpty) EmptyState('No posts yet'),
          for (final p in posts)
            PostCard(
                key: ValueKey('${p['id']}'),
                post: p,
                onRemoved: (x) => setState(() => posts.remove(x))),
        ];
      case 'reviews':
        return [
          if (reviewRows.isEmpty)
            EmptyState(
                mine
                    ? 'Nobody has reviewed you yet.'
                    : 'No reviews yet. Be the first to review this person.',
                icon: Icons.star_outline_rounded),
          if (!mine && reviewRows.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                  myReview == null
                      ? 'You can leave one review for each person.'
                      : 'You can leave one review for each person. Yours can be edited.',
                  style: TextStyle(color: inkMuted, fontSize: 13)),
            ),
          for (final r in reviewRows) reviewTile(r),
        ];
      default:
        return [
          if (posts.isEmpty)
            EmptyState(
                mine
                    ? 'Your posts will show here. Share what you are working on from the Home tab.'
                    : 'No posts yet',
                icon: Icons.grid_view_rounded)
          else
            PostGrid(
                posts: posts,
                onOpen: (p) =>
                    openPostById(context, p['id']).then((_) => load())),
        ];
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text((data?['name'] ?? 'Profile').toString())),
        body: data == null
            ? Center(
                child: problem == null
                    ? BrandSpinner()
                    : EmptyState(problem!, icon: Icons.cloud_off_outlined))
            : RefreshIndicator(
                onRefresh: load,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 820),
                    child: ListView(padding: EdgeInsets.all(16), children: [
                      header(),
                      if (mine || following)
                        PeopleStrip(
                            people: people,
                            followed: followed,
                            onFollow: followPerson,
                            onOpen: (p) =>
                                openProfile(context, p['id'].toString())),
                      SizedBox(height: 16),
                      PillTabs<String>(
                        value: tab,
                        options: {
                          'grid': 'Posts',
                          'list': 'Timeline',
                          'reviews': 'Reviews (${reviewRows.length})',
                        },
                        onChanged: (v) => setState(() => tab = v),
                      ),
                      SizedBox(height: 12),
                      ...content(),
                      if (more && tab != 'reviews')
                        Center(
                            child: TextButton(
                                onPressed: loadingMore ? null : loadMore,
                                child: Text(
                                    loadingMore ? 'Loading...' : 'Load more'))),
                      SizedBox(height: 24),
                    ]),
                  ),
                ),
              ),
      );
}
