// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/data/repositories/chat_repository.dart';
import '../../../messenger/presentation/screens/calls.dart' show callPerson;
import '../../../messenger/presentation/screens/chats.dart'
    show openPrivateChat;
import '../../../messenger/presentation/widgets/people.dart'
    show avatar, personName;
import '../../../messenger/presentation/widgets/pills.dart';
import '../../data/repositories/social_repository.dart';
import 'profile.dart';

/// Find people, follow them and keep in touch: suggestions, friends, who you follow and who follows you.
class SocialScreen extends StatefulWidget {
  const SocialScreen({super.key});
  @override
  State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen> {
  int tab = 0;
  String query = '';
  Timer? debounce;
  int ticket = 0;
  bool loading = true, searching = false;
  String? problem;
  final Set<String> following = {}, followers = {};
  final Map<String, Map<String, dynamic>> known = {};
  List<Map<String, dynamic>> suggested = [], found = [];
  static const _pageSize = 40;
  bool more = false, loadingMore = false;

  String get me => (Api.user['id'] ?? '').toString();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        loading = true;
        problem = null;
      });
    }
    try {
      final a = await SocialRepository.getFollowsMeFollowing() as List;
      final b = await SocialRepository.getFollowsMeFollowers() as List;
      var s = <Map<String, dynamic>>[];
      try {
        s = [
          for (final r
              in await SocialRepository.getPeopleSuggested(limit: _pageSize)
                  as List)
            Map<String, dynamic>.from(r as Map)
        ];
      } catch (_) {
        // Suggestions are a bonus. Search and the lists still work.
      }
      if (!mounted) return;
      setState(() {
        following
          ..clear()
          ..addAll([for (final r in a) r.toString()]);
        followers
          ..clear()
          ..addAll([for (final r in b) r.toString()]);
        suggested = s;
        more = s.length >= _pageSize;
        for (final p in s) {
          known[p['id'].toString()] = p;
        }
        loading = false;
      });
      await hydrate([...following, ...followers]);
    } catch (e) {
      if (mounted) {
        setState(() {
          problem = Api.message(e);
          loading = false;
        });
      }
    }
  }

  Future<void> loadMore() async {
    setState(() => loadingMore = true);
    try {
      final got = await SocialRepository.getPeopleSuggested(
          limit: _pageSize, offset: suggested.length) as List;
      if (!mounted) return;
      final have = {for (final p in suggested) p['id'].toString()};
      setState(() {
        for (final r in got) {
          final p = Map<String, dynamic>.from(r as Map);
          if (have.add(p['id'].toString())) {
            suggested.add(p);
            known[p['id'].toString()] = p;
          }
        }
        more = got.length >= _pageSize;
      });
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => loadingMore = false);
    }
  }

  /// Names and pictures are fetched a few at a time so a long list does not stall the page.
  Future<void> hydrate(Iterable<String> ids) async {
    final todo = [
      for (final id in ids.toSet())
        if (!known.containsKey(id)) id
    ];
    for (var i = 0; i < todo.length && i < 120; i += 6) {
      await Future.wait([
        for (final id in todo.skip(i).take(6))
          () async {
            try {
              final d = Map<String, dynamic>.from(
                  await SocialRepository.getProfilesById(id) as Map);
              final p =
                  Map<String, dynamic>.from((d['profile'] as Map?) ?? const {});
              known[id] = {
                'id': id,
                'name': (d['name'] ?? 'Member').toString(),
                'headline': p['headline'],
                'avatarUrl': p['avatarUrl'],
                'followers': d['followers'],
              };
            } catch (_) {
              known[id] = {'id': id, 'name': 'Member'};
            }
          }(),
      ]);
      if (!mounted) return;
      setState(() {});
    }
  }

  Map<String, dynamic> person(String id) =>
      known[id] ?? {'id': id, 'name': 'Loading...'};

  Future<void> toggle(String id) => attempt(context, () async {
        if (following.contains(id)) {
          await SocialRepository.deleteFollowsById(id);
          following.remove(id);
        } else {
          await SocialRepository.putFollowsById(id);
          following.add(id);
        }
        if (mounted) setState(() {});
      });

  void typed(String v) {
    debounce?.cancel();
    final t = v.trim();
    ticket++;
    setState(() {
      query = t;
      searching = t.length >= 2;
      if (t.length < 2) found = [];
    });
    if (t.length < 2) return;
    debounce = Timer(const Duration(milliseconds: 350), () => search(t));
  }

  Future<void> search(String t) async {
    final mine = ++ticket;
    try {
      final rows =
          await ChatRepository.getUsersSearch(Uri.encodeQueryComponent(t))
              as List;
      if (!mounted || mine != ticket) return;
      final list = <Map<String, dynamic>>[];
      for (final r in rows) {
        if (r is! Map || r['id'].toString() == me) continue;
        final id = r['id'].toString();
        final user = (r['username'] ?? '').toString();
        final p = {
          'id': id,
          'name': personName(r),
          'headline': user.isEmpty ? null : '@$user',
          'avatarUrl': r['profilePictureUrl'],
        };
        list.add(p);
        known.putIfAbsent(id, () => p);
      }
      setState(() {
        found = list;
        searching = false;
      });
    } catch (e) {
      if (mounted && mine == ticket) {
        setState(() => searching = false);
        toast(context, Api.message(e));
      }
    }
  }

  String relation(String id) {
    final a = following.contains(id), b = followers.contains(id);
    if (a && b) return 'Friends';
    if (b) return 'Follows you';
    return '';
  }

  Widget followButton(String id) {
    final on = following.contains(id);
    return PillButton(
        on
            ? 'Following'
            : followers.contains(id)
                ? 'Follow back'
                : 'Follow',
        icon: on ? Icons.check : Icons.person_add_alt_1_outlined,
        filled: !on,
        onTap: () => toggle(id));
  }

  void openPerson(String id) =>
      openProfile(context, id).then((_) => load(quiet: true));

  Widget row(Map<String, dynamic> p) {
    final id = p['id'].toString();
    final name = (p['name'] ?? 'Member').toString();
    final rel = relation(id);
    final headline = (p['headline'] ?? '').toString();
    final sub =
        [if (rel.isNotEmpty) rel, if (headline.isNotEmpty) headline].join(', ');
    return Column(children: [
      InkWell(
        onTap: () => openPerson(id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            avatar(name, radius: 26, url: p['avatarUrl']),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: strong)),
                    if (sub.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: inkMuted)),
                      ),
                  ]),
            ),
            const SizedBox(width: 8),
            RoundIcon(Icons.chat_bubble_outline,
                tooltip: 'Message', onTap: () => openPrivateChat(context, id)),
            RoundIcon(Icons.videocam_outlined,
                tooltip: 'Video call',
                onTap: () => callPerson(context, id, video: true)),
            followButton(id),
          ]),
        ),
      ),
      Divider(height: 1, thickness: 1, indent: 72, color: inkLine),
    ]);
  }

  Widget card(Map<String, dynamic> p, double width) {
    final id = p['id'].toString();
    final name = (p['name'] ?? 'Member').toString();
    final n = p['followers'];
    return SizedBox(
      width: width,
      child: Material(
        color: surface,
        shape: softShape(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openPerson(id),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
            child: Column(children: [
              avatar(name, radius: 38, url: p['avatarUrl']),
              const SizedBox(height: 12),
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: strong)),
              const SizedBox(height: 3),
              SizedBox(
                height: 36,
                child: Text((p['headline'] ?? '').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 13, height: 1.3, color: inkMuted)),
              ),
              if (n is num)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(n == 1 ? '1 follower' : '$n followers',
                      style: TextStyle(fontSize: 12.5, color: inkMuted)),
                ),
              if (p['place'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.place_outlined, size: 14, color: accent),
                    const SizedBox(width: 3),
                    Text(p['place'].toString(),
                        style: TextStyle(fontSize: 12.5, color: accent)),
                  ]),
                ),
              const SizedBox(height: 12),
              followButton(id),
            ]),
          ),
        ),
      ),
    );
  }

  Widget empty(IconData icon, String title, String body) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
        child: Column(children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: accent.withValues(alpha: 0.12)),
            child: Icon(icon, size: 38, color: accent),
          ),
          const SizedBox(height: 18),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700, color: strong)),
          const SizedBox(height: 8),
          Text(body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.4, color: inkMuted)),
        ]),
      );

  Widget heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700, color: strong)),
      );

  Widget people(List<String> ids, Widget Function() none) {
    if (ids.isEmpty) return none();
    return Column(children: [for (final id in ids) row(person(id))]);
  }

  Widget discover() {
    if (suggested.isEmpty) {
      return empty(Icons.explore_outlined, 'No suggestions right now',
          'Search for people by name or username above, and follow the ones you know.');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading(suggested.any((p) => p['place'] != null)
          ? 'People near you first'
          : 'People on Brightforth'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LayoutBuilder(builder: (context, box) {
          final cols = (box.maxWidth / 200).floor().clamp(2, 4);
          final w = (box.maxWidth - 12 * (cols - 1)) / cols;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (final p in suggested) card(p, w),
          ]);
        }),
      ),
      if (more)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Center(
              child: PillButton(loadingMore ? 'Loading' : 'Show more people',
                  filled: false, onTap: loadingMore ? null : loadMore)),
        ),
    ]);
  }

  Widget body() {
    if (query.length >= 2) {
      if (searching && found.isEmpty) {
        return const Padding(
            padding: EdgeInsets.all(48), child: Center(child: BrandSpinner()));
      }
      if (found.isEmpty) {
        return empty(Icons.search_off, 'Nobody found',
            'Try another name or a username. People appear here as soon as they join.');
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Results'),
        for (final p in found) row(p),
      ]);
    }
    final friends = [
      for (final id in following)
        if (followers.contains(id)) id
    ];
    switch (tab) {
      case 1:
        return people(
            friends,
            () => empty(Icons.people_outline, 'No friends yet',
                'When you follow someone and they follow you back, you become friends and they show up here.'));
      case 2:
        return people(
            following.toList(),
            () => empty(
                Icons.person_add_alt_1_outlined,
                'You are not following anyone',
                'Follow people to see their posts and stay in touch.'));
      case 3:
        return people(
            followers.toList(),
            () => empty(Icons.groups_outlined, 'Nobody follows you yet',
                'Share your work and people will find you.'));
      default:
        return discover();
    }
  }

  @override
  Widget build(BuildContext context) {
    final friends = following.where(followers.contains).length;
    final field = OutlineInputBorder(
        borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: loading
            ? const Center(child: BrandSpinner())
            : problem != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(problem!),
                    const SizedBox(height: 14),
                    PillButton('Try again', onTap: load),
                  ]))
                : RefreshIndicator(
                    onRefresh: () => load(quiet: true),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 40),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                          child: TextField(
                            onChanged: typed,
                            decoration: InputDecoration(
                              hintText: 'Search people by name or username',
                              prefixIcon: Icon(Icons.search, color: inkMuted),
                              filled: true,
                              fillColor: tint,
                              isDense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              border: field,
                              enabledBorder: field,
                              focusedBorder: field,
                            ),
                          ),
                        ),
                        if (query.length < 2)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                            child: PillTabs<int>(
                              value: tab,
                              options: {
                                0: 'Discover',
                                1: friends > 0 ? 'Friends $friends' : 'Friends',
                                2: following.isNotEmpty
                                    ? 'Following ${following.length}'
                                    : 'Following',
                                3: followers.isNotEmpty
                                    ? 'Followers ${followers.length}'
                                    : 'Followers',
                              },
                              onChanged: (v) => setState(() => tab = v),
                            ),
                          ),
                        body(),
                      ],
                    ),
                  ),
      ),
    );
  }
}
