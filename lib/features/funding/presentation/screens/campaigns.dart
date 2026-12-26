// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/campaign_repository.dart';
import '../widgets/campaign_parts.dart';
import 'campaign_detail.dart';
import 'start_campaign.dart';

const _sorts = <String, String>{
  'newest': 'Newest',
  'ending': 'Ending soon',
  'raised': 'Most raised',
};

const _pageSize = 20;

/// Browse what people are raising, see your own campaigns, and the ones you have backed.
class CampaignsScreen extends StatefulWidget {
  const CampaignsScreen({super.key});
  @override
  State<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends State<CampaignsScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() async {
    if (loading || page > 0) return;
    final mine = ticket;
    final list = await CampaignRepository.getCampaigns(pathFor(0)) as List;
    if (!mounted || mine != ticket) return;
    setState(() {
      rows
        ..clear()
        ..addAll([for (final r in list) Map<String, dynamic>.from(r as Map)]);
      more = shown == 'browse' && list.length >= _pageSize;
      problem = null;
    });
  }

  String view = 'browse';
  String type = '';
  String category = '';
  String sort = 'newest';
  String query = '';

  final List<Map<String, dynamic>> rows = [];
  int page = 0;
  bool more = false;
  bool loading = true;
  bool loadingMore = false;
  String? problem;
  // Each load gets a number, so a slow answer to an old search cannot replace a newer one.
  int ticket = 0;
  // The view the rows on screen were loaded for. Until it matches the chosen view they are not drawn.
  String shown = 'browse';

  @override
  void initState() {
    super.initState();
    Future.microtask(load);
  }

  String pathFor(int p) {
    if (view == 'mine') return '/mine';
    if (view == 'backed') return '/backed';
    final parts = <String>[
      if (query.isNotEmpty) 'q=${Uri.encodeQueryComponent(query)}',
      if (type.isNotEmpty) 'type=$type',
      if (category.isNotEmpty) 'category=$category',
      'sort=$sort',
      if (p > 0) 'page=$p',
    ];
    return '?${parts.join('&')}';
  }

  Future<void> load() async {
    final mine = ++ticket;
    final asked = view;
    setState(() {
      loading = true;
      problem = null;
    });
    try {
      final list = await CampaignRepository.getCampaigns(pathFor(0)) as List;
      if (!mounted || mine != ticket) return;
      setState(() {
        rows
          ..clear()
          ..addAll([for (final r in list) Map<String, dynamic>.from(r as Map)]);
        page = 0;
        shown = asked;
        more = asked == 'browse' && list.length >= _pageSize;
        loading = false;
      });
    } catch (e) {
      if (!mounted || mine != ticket) return;
      setState(() {
        problem = Api.message(e);
        loading = false;
      });
    }
  }

  Future<void> loadMore() async {
    final mine = ticket;
    setState(() => loadingMore = true);
    try {
      final list =
          await CampaignRepository.getCampaigns(pathFor(page + 1)) as List;
      if (!mounted || mine != ticket) return;
      setState(() {
        rows.addAll(
            [for (final r in list) Map<String, dynamic>.from(r as Map)]);
        page += 1;
        more = list.length >= _pageSize;
      });
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    }
    if (mounted) setState(() => loadingMore = false);
  }

  void change(VoidCallback f) {
    setState(f);
    load();
  }

  void open(String id) => Navigator.push(context,
          MaterialPageRoute(builder: (_) => CampaignDetailScreen(id: id)))
      .then((_) => load());

  Future<void> start() => edit(null);

  /// Opens the wizard on a new campaign, or on a saved draft to finish.
  Future<void> edit(Map<String, dynamic>? draft) async {
    final result = await Navigator.push<String>(context,
        MaterialPageRoute(builder: (_) => StartCampaignScreen(draft: draft)));
    if (!mounted) return;
    if (result == 'submitted') {
      toast(context,
          'Submitted for review. You can follow it under My campaigns.');
      change(() => view = 'mine');
    } else if (result == 'draft') {
      toast(
          context, 'Draft saved. You can carry on any time from My campaigns.');
      change(() => view = 'mine');
    } else if (view == 'mine') {
      load();
    }
  }

  Future<void> deleteDraft(Map<String, dynamic> c) async {
    final yes = await confirmPanel(context,
        title: 'Delete this draft?',
        message:
            'The draft and any documents you added to it will be deleted. This cannot be undone.',
        confirm: 'Delete',
        cancel: 'Keep it',
        danger: true);
    if (yes != true || !mounted) return;
    await attempt(context, () async {
      await CampaignRepository.deleteCampaign(c['id']);
    });
    if (mounted) load();
  }

  bool get filtered =>
      type.isNotEmpty ||
      category.isNotEmpty ||
      query.isNotEmpty ||
      sort != _sorts.keys.first;

  void clearFilters() => change(() {
        type = '';
        category = '';
        query = '';
        sort = _sorts.keys.first;
      });

  Widget tabs() => Row(children: [
        Expanded(
          child: PillTabs<String>(
            value: view,
            options: const {
              'browse': 'Browse',
              'mine': 'My campaigns',
              'backed': 'Backed by me',
            },
            onChanged: (v) => change(() => view = v),
          ),
        ),
        SizedBox(width: 8),
        FilledButton.icon(
            icon: Icon(Icons.add, size: 20),
            label: Text('Start'),
            onPressed: start),
      ]);

  Widget intro() => Padding(
        padding: EdgeInsets.only(top: 18, bottom: 4),
        child: LayoutBuilder(builder: (context, box) {
          final narrow = box.maxWidth < 560;
          final points = Wrap(spacing: 18, runSpacing: 6, children: [
            for (final p in const [
              (Icons.lock_outline, 'Held in escrow'),
              (Icons.flag_outlined, 'Paid out by milestone'),
              (Icons.verified_outlined, 'Every campaign is reviewed'),
            ])
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(p.$1, size: 16, color: accent),
                SizedBox(width: 6),
                Text(p.$2, style: TextStyle(color: inkMuted, fontSize: 13)),
              ]),
          ]);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Back people and projects you believe in',
                    style: TextStyle(
                        fontSize: narrow ? 22 : 28,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: strong)),
                SizedBox(height: 8),
                points,
              ]);
        }),
      );

  Widget categoryPills() => SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          _CategoryPill(
              label: 'All',
              icon: Icons.apps_rounded,
              selected: category.isEmpty,
              onTap: () => change(() => category = '')),
          for (final e in categoryNames.entries)
            _CategoryPill(
                label: e.value,
                icon: categoryIcon(e.key),
                selected: category == e.key,
                onTap: () =>
                    change(() => category = category == e.key ? '' : e.key)),
        ]),
      );

  Widget browseControls() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(height: 16),
        LiveSearch(
            hint: 'Search campaigns by title',
            initial: query,
            onQuery: (v) {
              if (v != query) change(() => query = v);
            }),
        SizedBox(height: 12),
        categoryPills(),
        SizedBox(height: 12),
        FilterBar(
          onClear: filtered ? clearFilters : null,
          children: [
            FilterPill<String>(
              label: 'Type',
              icon: Icons.tune,
              value: type,
              options: const {
                '': 'All types',
                'PROJECT': 'Projects',
                'DEBT': 'Debts',
              },
              onChanged: (v) => change(() => type = v),
            ),
            FilterPill<String>(
              label: 'Sort',
              icon: Icons.sort,
              value: sort,
              options: _sorts,
              onChanged: (v) => change(() => sort = v),
            ),
          ],
        ),
      ]);

  Widget skeletons() => Padding(
        padding: EdgeInsets.only(top: 20),
        child: CardGrid(children: [for (var i = 0; i < 6; i++) CardSkeleton()]),
      );

  Widget failed() => Nothing(
        icon: Icons.cloud_off_outlined,
        title: 'Campaigns could not be loaded',
        text: problem ?? '',
        action: 'Try again',
        onAction: load,
      );

  Widget none() {
    if (view == 'mine') {
      return Nothing(
          icon: Icons.rocket_launch_outlined,
          title: 'You have not started a campaign',
          text:
              'Raise money for a project, or ask your community to help clear a debt. Every campaign is reviewed before it opens.',
          action: 'Start a campaign',
          onAction: start);
    }
    if (view == 'backed') {
      return Nothing(
          icon: Icons.favorite_border,
          title: 'You have not backed a campaign yet',
          text:
              'When you support someone, it shows here with where the money stands.',
          action: 'Browse campaigns',
          onAction: () => change(() => view = 'browse'));
    }
    if (filtered) {
      return Nothing(
          icon: Icons.search_off,
          title: 'No campaigns match',
          text: 'Try a different word, another category, or clear the filters.',
          action: 'Clear filters',
          onAction: clearFilters);
    }
    return Nothing(
        icon: Icons.volunteer_activism_outlined,
        title: 'No campaigns are open yet',
        text:
            'Be the first. Start a campaign and it will show here once it is approved.',
        action: 'Start a campaign',
        onAction: start);
  }

  Widget draftRow(Map<String, dynamic> c) {
    final name = (c['title'] ?? '').toString().trim();
    final target = (c['target'] as num?) ?? 0;
    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: inkLine)),
      child: InkWell(
        customBorder:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onTap: () => edit(c),
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(shape: BoxShape.circle, color: tint),
              child: Icon(categoryIcon(c['category'], c['type']),
                  color: accent, size: 22),
            ),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name.isEmpty ? 'Untitled draft' : name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: strong)),
                    SizedBox(height: 6),
                    Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Tag('Draft'),
                          if (target > 0)
                            Text(shortMoney(target),
                                style: TextStyle(
                                    color: strong,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13)),
                          Text('Saved ${ago(c['updatedAt'] ?? c['createdAt'])}',
                              style: TextStyle(color: inkMuted, fontSize: 12)),
                        ]),
                  ]),
            ),
            IconButton(
                tooltip: 'Delete this draft',
                icon: Icon(Icons.delete_outline, size: 22),
                onPressed: () => deleteDraft(c)),
            Icon(Icons.chevron_right, color: inkMuted),
            SizedBox(width: 6),
          ]),
        ),
      ),
    );
  }

  Widget backedRow(Map<String, dynamic> k) {
    final c = k['campaign'];
    final amount = shortMoney((k['amount'] as num?) ?? 0);
    final (state, color) = switch (k['status']) {
      'DONE' => ('In escrow', Color(0xFF1B8F5A)),
      'FAILED' => ('Did not go through', Color(0xFFC53030)),
      'REFUNDED' => ('Refunded', Color(0xFF6B7280)),
      _ => ('Processing', Color(0xFFB7791F)),
    };
    final campaign =
        c is Map ? Map<String, dynamic>.from(c) : <String, dynamic>{};
    final hasCampaign = campaign['id'] != null;
    return Material(
      color: surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: inkLine)),
      child: InkWell(
        onTap: hasCampaign ? () => open(campaign['id'].toString()) : null,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Row(children: [
            if (hasCampaign)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                    width: 84, child: CampaignCover(campaign, aspect: 1)),
              ),
            if (hasCampaign) SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        hasCampaign
                            ? campaign['title'].toString()
                            : 'A campaign that is no longer listed',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: strong)),
                    SizedBox(height: 6),
                    Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('You gave $amount',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600, color: strong)),
                          Tag(state, color: color),
                          Text(ago(k['createdAt']),
                              style: TextStyle(color: inkMuted, fontSize: 12)),
                        ]),
                    if (hasCampaign) ...[
                      SizedBox(height: 10),
                      FundingBar(fraction(campaign), height: 6),
                      SizedBox(height: 4),
                      Text(
                          '${shortMoney((campaign['raised'] as num?) ?? 0)} of ${shortMoney((campaign['target'] as num?) ?? 0)}, ${statusText(campaign['status']).toLowerCase()}',
                          style: TextStyle(color: inkMuted, fontSize: 12)),
                    ],
                  ]),
            ),
            if (hasCampaign) Icon(Icons.chevron_right, color: inkMuted),
          ]),
        ),
      ),
    );
  }

  Widget results() {
    if (shown != view) return problem != null ? failed() : skeletons();
    if (loading && rows.isEmpty) return skeletons();
    if (problem != null && rows.isEmpty) return failed();
    if (rows.isEmpty) return none();
    if (view == 'backed') {
      return Padding(
        padding: EdgeInsets.only(top: 16),
        child: Column(children: [
          for (final k in rows)
            Padding(padding: EdgeInsets.only(bottom: 12), child: backedRow(k)),
        ]),
      );
    }
    final lead = view == 'browse' &&
        !filtered &&
        rows.first['status'] == 'LIVE' &&
        ((rows.first['media'] as List?) ?? const []).isNotEmpty;
    final drafts = view == 'mine'
        ? [
            for (final c in rows)
              if (c['status'] == 'DRAFT') c
          ]
        : <Map<String, dynamic>>[];
    final others = view == 'mine'
        ? [
            for (final c in rows)
              if (c['status'] != 'DRAFT') c
          ]
        : rows;
    final grid = lead ? others.skip(1).toList() : others;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (lead) ...[
        SizedBox(height: 20),
        FeaturedCampaign(
            campaign: rows.first,
            onTap: () => open(rows.first['id'].toString())),
      ],
      SizedBox(height: 22),
      if (drafts.isNotEmpty) ...[
        Row(children: [
          Text('Drafts',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: strong)),
          SizedBox(width: 8),
          Text('${drafts.length}',
              style: TextStyle(color: inkMuted, fontWeight: FontWeight.w600)),
        ]),
        SizedBox(height: 4),
        Text(
            'Only you can see these. Open one to finish it and send it for review.',
            style: TextStyle(color: inkMuted, fontSize: 13)),
        SizedBox(height: 14),
        for (final c in drafts)
          Padding(padding: EdgeInsets.only(bottom: 12), child: draftRow(c)),
        SizedBox(height: 10),
      ],
      if (others.isNotEmpty) ...[
        Row(children: [
          Text(
              view == 'mine'
                  ? 'Your campaigns'
                  : filtered
                      ? 'Results'
                      : 'All campaigns',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: strong)),
          SizedBox(width: 8),
          Text('${others.length}${more ? '+' : ''}',
              style: TextStyle(color: inkMuted, fontWeight: FontWeight.w600)),
          if (loading) ...[
            SizedBox(width: 12),
            SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
        SizedBox(height: 14),
        CardGrid(children: [
          for (final c in grid)
            CampaignCard(campaign: c, onTap: () => open(c['id'].toString())),
        ]),
      ],
      if (more)
        Padding(
          padding: EdgeInsets.only(top: 24),
          child: Center(
            child: OutlinedButton(
                onPressed: loadingMore ? null : loadMore,
                child: Text(loadingMore ? 'Loading...' : 'Show more')),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: pageInsets(box.maxWidth, top: 12, bottom: 40),
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                tabs(),
                if (view == 'browse') ...[
                  intro(),
                  browseControls(),
                ],
                results(),
              ]),
            ],
          ),
        ),
      );
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill(
      {required this.label,
      required this.icon,
      required this.selected,
      required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Color(0xFFFFFFFF) : strong;
    return Padding(
      padding: EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? mineBubble : surface,
        shape: StadiumBorder(
            side: BorderSide(color: selected ? mineBubble : inkLine)),
        child: InkWell(
          customBorder: StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 17, color: fg),
              SizedBox(width: 7),
              Text(label,
                  style: TextStyle(
                      color: fg, fontWeight: FontWeight.w600, fontSize: 13.5)),
            ]),
          ),
        ),
      ),
    );
  }
}
