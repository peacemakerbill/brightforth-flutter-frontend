// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/social_repository.dart';
import '../widgets/post_card.dart';
import 'profile.dart';

Future<void> openConnections(BuildContext context, {required bool followers}) =>
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ConnectionsScreen(followers: followers)));

/// The people who follow you, or the people you follow, with a search box and a follow button on each.
class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key, required this.followers});
  final bool followers;

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() async {
    if (loading) return;
    final mine = await SocialRepository.getFollowsMeFollowing() as List;
    final rows = widget.followers
        ? await SocialRepository.getFollowsMeFollowers() as List
        : mine;
    if (!mounted) return;
    setState(() {
      following
        ..clear()
        ..addAll([for (final r in mine) r.toString()]);
      ids = [for (final r in rows) r.toString()];
      problem = null;
    });
    await fetchPeople();
  }

  List<String> ids = [];
  final Set<String> following = {};
  final Map<String, Map<String, dynamic>> people = {};
  bool loading = true;
  String? problem;
  String query = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      problem = null;
    });
    try {
      final mine = await SocialRepository.getFollowsMeFollowing() as List;
      final rows = widget.followers
          ? await SocialRepository.getFollowsMeFollowers() as List
          : mine;
      if (!mounted) return;
      setState(() {
        following
          ..clear()
          ..addAll([for (final r in mine) r.toString()]);
        ids = [for (final r in rows) r.toString()];
        loading = false;
      });
      await fetchPeople();
    } catch (e) {
      if (mounted) {
        setState(() {
          problem = Api.message(e);
          loading = false;
        });
      }
    }
  }

  /// Names are fetched a few at a time so a long list does not stall the screen.
  Future<void> fetchPeople() async {
    final todo = [
      for (final id in ids)
        if (!people.containsKey(id)) id
    ];
    for (var i = 0; i < todo.length; i += 6) {
      final batch = todo.skip(i).take(6);
      await Future.wait([
        for (final id in batch)
          () async {
            try {
              people[id] = Map<String, dynamic>.from(
                  await SocialRepository.getProfilesById(id) as Map);
            } catch (_) {
              people[id] = {'name': 'Member'};
            }
          }(),
      ]);
      if (!mounted) return;
      setState(() {});
    }
  }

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

  Widget row(String id) {
    final d = people[id];
    final p = Map<String, dynamic>.from((d?['profile'] as Map?) ?? const {});
    final name = (d?['name'] ?? '').toString();
    final headline = (p['headline'] ?? '').toString();
    final on = following.contains(id);
    return ListTile(
      onTap: () => openProfile(context, id).then((_) => load()),
      leading: Initial(name.isEmpty ? '?' : name, url: p['avatarUrl']),
      title: Text(d == null ? 'Loading...' : (name.isEmpty ? 'Member' : name),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: headline.isEmpty
          ? null
          : Text(headline, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: on
          ? OutlinedButton(
              onPressed: () => toggle(id), child: Text('Following'))
          : FilledButton(
              onPressed: () => toggle(id),
              child: Text(widget.followers ? 'Follow back' : 'Follow')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final id in ids)
        if (query.isEmpty ||
            (people[id] != null && matchesSearch(people[id], query)))
          id
    ];
    return Scaffold(
      appBar: AppBar(title: Text(widget.followers ? 'Followers' : 'Following')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 720),
          child: Column(children: [
            Padding(
              padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: LiveSearch(
                  hint: widget.followers
                      ? 'Search your followers'
                      : 'Search the people you follow',
                  onQuery: (v) => setState(() => query = v)),
            ),
            Expanded(
              child: loading
                  ? Center(child: BrandSpinner())
                  : problem != null
                      ? EmptyState(problem!, icon: Icons.cloud_off_outlined)
                      : ids.isEmpty
                          ? EmptyState(widget.followers
                              ? 'Nobody follows you yet. Post your work and they will.'
                              : 'You are not following anyone yet.')
                          : shown.isEmpty
                              ? EmptyState('Nobody matches "$query"',
                                  icon: Icons.search_off)
                              : RefreshIndicator(
                                  onRefresh: load,
                                  child: ListView(children: [
                                    for (final id in shown) row(id),
                                  ]),
                                ),
            ),
          ]),
        ),
      ),
    );
  }
}
