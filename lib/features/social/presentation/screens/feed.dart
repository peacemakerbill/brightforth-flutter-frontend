// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/social_repository.dart';
import '../widgets/post_card.dart';
import 'composer.dart';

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

  Widget prompt() {
    final name = (Api.user['name'] ?? '').toString();
    return Card(
      margin: EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: create,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Row(children: [
            Initial(name),
            SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: inkLine)),
                child: Text('What are you working on?',
                    style: TextStyle(color: inkMuted)),
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.image_outlined, color: inkMuted),
            SizedBox(width: 6),
            Icon(Icons.videocam_outlined, color: inkMuted),
          ]),
        ),
      ),
    );
  }

  String get emptyText => scope == 'following'
      ? 'Nobody you follow has posted yet. Follow people from the Everyone tab.'
      : scope == 'saved'
          ? 'Nothing saved yet. Use Save on a post to keep it here.'
          : 'No posts yet. Share your work.';

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () => load(true),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: ListView(padding: EdgeInsets.all(12), children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                ChoiceChip(
                    label: Text('Everyone'),
                    selected: scope == 'all',
                    onSelected: (_) => switchTo('all')),
                ChoiceChip(
                    label: Text('Following'),
                    selected: scope == 'following',
                    onSelected: (_) => switchTo('following')),
                ChoiceChip(
                    label: Text('Saved'),
                    selected: scope == 'saved',
                    onSelected: (_) => switchTo('saved')),
              ]),
              SizedBox(height: 10),
              if (scope != 'saved') prompt(),
              if (problem != null)
                EmptyState(problem!, icon: Icons.cloud_off_outlined),
              if (problem == null && !loading && posts.isEmpty)
                EmptyState(emptyText),
              for (final p in posts)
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
          ),
        ),
      );
}
