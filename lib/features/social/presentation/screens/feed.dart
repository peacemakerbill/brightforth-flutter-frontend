// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../../core/ui/soft_card.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/social_repository.dart';
import '../widgets/post_card.dart';
import '../widgets/stories.dart';
import '../widgets/suggestions.dart';
import 'composer.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 12);

  @override
  Future<void> liveReload() async {
    if (loading) return;
    final run = _run;
    final rows = scope == 'saved'
        ? await SocialRepository.getBookmarks(0) as List
        : await SocialRepository.getFeed(0, scope) as List;
    if (!mounted || run != _run) return;
    final next = [for (final r in rows) asMap(r)];
    final have = {for (final x in posts) '${x['id']}'};
    final latest = {for (final x in next) '${x['id']}': x};
    // New posts would push the page down under someone reading further on, so they wait for the top.
    final atTop = !scroller.hasClients || scroller.offset < 300;
    setState(() {
      if (page == 0 && atTop) {
        posts
          ..clear()
          ..addAll(next);
        more = next.length >= _pageSize;
      } else {
        for (var i = 0; i < posts.length; i++) {
          posts[i] = latest['${posts[i]['id']}'] ?? posts[i];
        }
        if (atTop) {
          posts.insertAll(
              0, [for (final x in next) if (!have.contains('${x['id']}')) x]);
        }
      }
      problem = null;
    });
  }

  static const _pageSize = 20;
  String scope = 'all';
  String query = '';
  final List<Map<String, dynamic>> posts = [];
  int page = 0;
  int _run = 0;
  bool loading = true;
  bool more = false;
  String? problem;
  bool finding = false;

  /// Changes when the feed is pulled to refresh, so the stories are read again.
  int round = 0;
  final scroller = ScrollController();

  @override
  void dispose() {
    scroller.dispose();
    super.dispose();
  }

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
      final rows = scope == 'saved'
          ? await SocialRepository.getBookmarks(want) as List
          : await SocialRepository.getFeed(want, scope) as List;
      final next = [for (final r in rows) asMap(r)];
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
    final made = await openComposer(context);
    if (made == null || !mounted) return;
    if (scope == 'saved') {
      switchTo('all');
    } else {
      await load(true);
    }
  }

  Widget prompt() => Container(
        margin: EdgeInsets.only(bottom: 14),
        decoration: softCard(),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: create,
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Row(children: [
              const MyAvatar(radius: 20),
              SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                      color: tint, borderRadius: BorderRadius.circular(30)),
                  child: Text('Share what you are working on',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: inkMuted)),
                ),
              ),
              SizedBox(width: 10),
              Container(
                width: 44,
                height: 44,
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: tint),
                child: Icon(Icons.add_a_photo_outlined,
                    color: strong, size: 21),
              ),
            ]),
          ),
        ),
      );

  /// A feed tab: its name, underlined when it is the one showing.
  Widget tab(String value, String label) {
    final on = scope == value;
    return InkWell(
      onTap: () => switchTo(value),
      child: Container(
        margin: EdgeInsets.only(right: 22),
        padding: EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(
                    width: 2, color: on ? strong : Colors.transparent))),
        child: Text(label,
            style: TextStyle(
                fontSize: 15,
                fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                color: on ? strong : inkMuted)),
      ),
    );
  }

  String get emptyText => scope == 'following'
      ? 'Nobody you follow has posted yet. Follow people from the Everyone tab.'
      : scope == 'saved'
          ? 'Nothing saved yet. Use Save on a post to keep it here.'
          : 'No posts yet. Share your work.';

  Widget feed() => RefreshIndicator(
        onRefresh: () {
          setState(() => round++);
          return load(true);
        },
        child: ListView(
            controller: scroller,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            children: [
              Stories(key: ValueKey(round)),
              Row(children: [
                tab('all', 'For you'),
                tab('following', 'Following'),
                tab('saved', 'Saved'),
                Spacer(),
                IconButton(
                    tooltip: finding ? 'Close search' : 'Search posts and people',
                    icon: Icon(finding ? Icons.close : Icons.search),
                    onPressed: () => setState(() {
                          finding = !finding;
                          if (!finding) query = '';
                        })),
              ]),
              SizedBox(height: 10),
              if (finding) ...[
                LiveSearch(
                    hint: 'Search posts and people',
                    initial: query,
                    onQuery: (v) => setState(() => query = v)),
                SizedBox(height: 12),
              ],
              if (scope != 'saved') prompt(),
              if (problem != null)
                EmptyState(problem!, icon: Icons.cloud_off_outlined),
              if (problem == null && !loading && posts.isEmpty)
                EmptyState(emptyText),
              if (problem == null &&
                  query.isNotEmpty &&
                  posts.isNotEmpty &&
                  !posts.any((p) => matchesSearch(p, query)))
                EmptyState(
                    'No post you have loaded matches "$query". Load more to search further.',
                    icon: Icons.search_off),
              for (final p in posts)
                if (matchesSearch(p, query))
                  PostCard(
                      key: ValueKey('${p['id']}'),
                      post: p,
                      onRemoved: (x) => setState(() => posts.remove(x)),
                      onPosted: () => load(true)),
              if (loading)
                Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: BrandSpinner())),
              if (!loading && more)
                Center(
                    child: TextButton(
                        onPressed: () => load(false),
                        child: Text('Load more'))),
            ]),
      );

  /// A column beside the feed, starting at the top and scrolling on its own.
  Widget side(double width, List<Widget> cards) => SizedBox(
      width: width,
      child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
              key: ValueKey(round),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cards)));

  // Wide windows get a column on each side, medium ones a single column, narrow ones only the feed.
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final three = box.maxWidth >= 1280;
        final two = !three && box.maxWidth >= 940;
        final actions = QuickTiles(onPost: create);
        return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (three) side(320, [actions, const ClosingSoon()]),
              Flexible(
                  child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 640),
                      child: feed())),
              if (three) side(340, const [MeCard(), Suggestions()]),
              if (two)
                side(340, [
                  const MeCard(),
                  actions,
                  const ClosingSoon(),
                  const Suggestions(),
                ]),
            ]);
      });
}
