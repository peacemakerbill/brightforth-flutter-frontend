// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../../social/presentation/widgets/post_card.dart' show Initial;
import '../../data/repositories/campaign_repository.dart';
import '../widgets/campaign_parts.dart';
import '../widgets/documents.dart';

/// One campaign in full: pictures, story, milestones and supporters, with the actions that fit who is looking.
class CampaignDetailScreen extends StatefulWidget {
  const CampaignDetailScreen({super.key, required this.id});
  final String id;

  @override
  State<CampaignDetailScreen> createState() => _CampaignDetailScreenState();
}

class _CampaignDetailScreenState extends State<CampaignDetailScreen> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() async {
    final d = Map<String, dynamic>.from(
        await CampaignRepository.getCampaignById(widget.id) as Map);
    if (mounted) {
      setState(() {
        data = d;
        problem = null;
      });
    }
  }

  Map<String, dynamic>? data;
  String? problem;
  bool paying = false;
  // One key per intended contribution, kept until it succeeds, so a retry after a timeout cannot pay twice.
  final Map<String, String> keys = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(load);
  }

  Future<void> load() async {
    try {
      final d = Map<String, dynamic>.from(
          await CampaignRepository.getCampaignById(widget.id) as Map);
      if (mounted) {
        setState(() {
          data = d;
          problem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Map<String, dynamic> get campaign =>
      Map<String, dynamic>.from(data!['campaign'] as Map);

  bool get canSupport =>
      data != null &&
      campaign['status'] == 'LIVE' &&
      data!['owner'] != true &&
      data!['ended'] != true;

  Future<void> support() async {
    final c = campaign;
    final left = ((c['target'] as num?) ?? 0) - ((c['raised'] as num?) ?? 0);
    final choice = await showModalBottomSheet<(int, bool)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(maxWidth: 520),
      builder: (_) => _BackSheet(title: c['title'].toString(), left: left),
    );
    if (choice == null || !mounted) return;
    final (amount, hide) = choice;
    final slot = '${c['id']}:$amount:$hide';
    final key = keys.putIfAbsent(slot, Api.newKey);
    setState(() => paying = true);
    await attempt(context, () async {
      final res = await CampaignRepository.postCampaignsContributions(
          c['id'], {'amount': amount, 'anonymous': hide},
          key: key);
      keys.remove(slot);
      if (mounted) {
        toast(
            context,
            res is Map && res['status'] == 'FAILED'
                ? 'That payment did not go through and you have not been charged. Please try again.'
                : 'Thank you. Your support is held in escrow.');
      }
      await load();
    });
    if (mounted) setState(() => paying = false);
  }

  Future<void> proof(Map<String, dynamic> c, int index) async {
    final v = await ask(context, 'Proof of work',
        ['Describe it and paste links to photos or receipts']);
    if (v == null || v[0].isEmpty || !mounted) return;
    await attempt(context, () async {
      await CampaignRepository.postCampaignsMilestonesEvidence(
          c['id'], index, {'evidence': v[0]});
      await load();
    });
  }

  // ---------------------------------------------------------------- pieces

  Widget header(Map<String, dynamic> c, bool owner) {
    final category = (c['category'] ?? '').toString();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        Tag(statusText(c['status']),
            color: statusColor(c['status']), icon: Icons.circle),
        Tag(c['type'] == 'DEBT' ? 'Clearing a debt' : 'Project'),
        if (category.isNotEmpty && category != 'OTHER')
          Tag(categoryNames[category] ?? category,
              icon: categoryIcon(category)),
      ]),
      SizedBox(height: 14),
      Text(c['title'].toString(),
          style: TextStyle(
              fontSize: 30,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: strong)),
      SizedBox(height: 14),
      Row(children: [
        Initial((c['ownerName'] ?? '').toString(), size: 38),
        SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                '${c['ownerName'] ?? 'Brightforth member'}${owner ? ' (you)' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, color: strong)),
            Text(
                c['type'] == 'DEBT'
                    ? 'Asking for help with a debt'
                    : 'Organiser',
                style: TextStyle(color: inkMuted, fontSize: 12)),
          ]),
        ),
      ]),
    ]);
  }

  Widget notice(IconData icon, String text, Color color) => Container(
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: color),
          SizedBox(width: 10),
          Expanded(
              child: Text(text, style: TextStyle(color: strong, height: 1.4))),
        ]),
      );

  Widget fundingPanel(Map<String, dynamic> c, bool owner, bool ended) {
    final raised = (c['raised'] as num?) ?? 0;
    final target = (c['target'] as num?) ?? 0;
    final pct = (fraction(c) * 100).round();
    final days = c['daysLeft'];
    final (dayValue, dayLabel) = c['deadline'] == null
        ? ('Open', 'no deadline')
        : ended
            ? ('Ended', 'deadline passed')
            : ('${days ?? 0}', days == 1 ? 'day left' : 'days left');
    final status = c['status'];
    return Container(
      padding: EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: inkLine)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(shortMoney(raised),
            style: TextStyle(
                fontSize: 32,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: strong)),
        SizedBox(height: 4),
        Text('raised of ${shortMoney(target)} goal',
            style: TextStyle(color: inkMuted)),
        SizedBox(height: 16),
        FundingBar(fraction(c), height: 12),
        SizedBox(height: 18),
        FactRow([
          ('$pct%', 'funded'),
          ('${data!['contributions'] ?? 0}', 'supporters'),
          (dayValue, dayLabel),
        ]),
        SizedBox(height: 20),
        if (canSupport)
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
                onPressed: paying ? null : support,
                child: Text(paying ? 'Processing...' : 'Back this campaign')),
          )
        else if (owner && status == 'UNDER_REVIEW')
          notice(
              Icons.hourglass_top,
              'Your campaign is being reviewed. It opens for support once it is approved.',
              statusColor(status))
        else if (owner && status == 'REJECTED')
          notice(Icons.block, 'This campaign was not approved.',
              statusColor(status))
        else if (owner)
          notice(Icons.person_outline, 'This is your campaign.', inkMuted)
        else if (status == 'LIVE' && ended)
          notice(
              Icons.event_busy_outlined,
              'This campaign has ended and is not taking contributions.',
              inkMuted)
        else
          notice(
              Icons.info_outline,
              'This campaign is ${statusText(status).toLowerCase()}.',
              inkMuted),
        SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline, size: 16, color: accent),
          SizedBox(width: 8),
          Expanded(
            child: Text(
                'Support is held in escrow and paid out as each milestone is completed.',
                style: TextStyle(color: inkMuted, fontSize: 12.5, height: 1.4)),
          ),
        ]),
      ]),
    );
  }

  Widget section(String title, Widget child, {Widget? trailing}) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(22),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: inkLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: strong))),
            if (trailing != null) trailing,
          ]),
          SizedBox(height: 14),
          child,
        ]),
      );

  Widget story(Map<String, dynamic> c) => section(
      'The story',
      SelectableText(c['story'].toString(),
          style: TextStyle(fontSize: 15, height: 1.65, color: strong)));

  /// The owner adds and follows documents here. Everyone else sees which ones are verified, never the files.
  Widget? documents(
      Map<String, dynamic> c, Map<String, dynamic> d, bool owner) {
    final open = const ['UNDER_REVIEW', 'LIVE', 'FUNDED', 'COMPLETED']
        .contains(c['status']);
    if (owner && open) {
      return section(
          'Documents',
          DocumentManager(
              campaignId: c['id'].toString(),
              draft: false,
              ensure: () async => c['id'].toString()));
    }
    final shown = [
      for (final x in (d['documents'] as List?) ?? const [])
        if (((x as Map)['status'] ?? 'VERIFIED') == 'VERIFIED' &&
            x['shared'] != false)
          Map<String, dynamic>.from(x)
    ];
    if (shown.isEmpty) return null;
    return section('Verified documents', PublicDocuments(shown));
  }

  Widget milestones(Map<String, dynamic> c, bool owner) {
    final list = (c['milestones'] as List?) ?? const [];
    final total = (c['target'] as num?) ?? 0;
    return section(
      'Milestones',
      Column(children: [
        for (var i = 0; i < list.length; i++)
          _MilestoneRow(
            title: list[i]['title'].toString(),
            amount: (list[i]['amount'] as num?) ?? 0,
            status: list[i]['status'],
            last: i == list.length - 1,
            onProof: owner &&
                    c['status'] == 'FUNDED' &&
                    list[i]['status'] == 'LOCKED'
                ? () => proof(c, i)
                : null,
          ),
      ]),
      trailing: Text('${list.length} to reach ${shortMoney(total)}',
          style: TextStyle(color: inkMuted, fontSize: 12)),
    );
  }

  Widget supporters(List sponsors) => section(
        'Supporters',
        sponsors.isEmpty
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('No one has backed this campaign yet.',
                    style: TextStyle(color: inkMuted)),
                if (canSupport) ...[
                  SizedBox(height: 14),
                  OutlinedButton(
                      onPressed: support, child: Text('Be the first')),
                ],
              ])
            : Column(children: [
                for (final s in sponsors)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 7),
                    child: Row(children: [
                      s['name'] == 'Anonymous'
                          ? Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle, color: tint),
                              child: Icon(Icons.visibility_off_outlined,
                                  size: 18, color: inkMuted))
                          : Initial(s['name'].toString(), size: 40),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  '${s['name']}${s['mine'] == true ? ' (you)' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: strong)),
                              Text(ago(s['createdAt']),
                                  style:
                                      TextStyle(color: inkMuted, fontSize: 12)),
                            ]),
                      ),
                      Text(shortMoney(s['amount'] as num),
                          style: TextStyle(
                              fontWeight: FontWeight.w800, color: strong)),
                    ]),
                  ),
              ]),
      );

  Widget content(BuildContext context, Map<String, dynamic> d) {
    final c = Map<String, dynamic>.from(d['campaign'] as Map);
    final owner = d['owner'] == true;
    final ended = d['ended'] == true;
    final media = [for (final m in (c['media'] as List?) ?? const []) m];
    final sponsors = (d['sponsors'] as List?) ?? const [];
    final papers = documents(c, d, owner);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 920;
      final left = <Widget>[
        _Gallery(campaign: c, ids: media),
        SizedBox(height: 22),
        header(c, owner),
        if (!wide) ...[SizedBox(height: 22), fundingPanel(c, owner, ended)],
        SizedBox(height: 22),
        story(c),
        if (papers != null) ...[SizedBox(height: 16), papers],
        SizedBox(height: 16),
        milestones(c, owner),
        SizedBox(height: 16),
        supporters(sponsors),
      ];
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1120),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: left)),
                    SizedBox(width: 28),
                    SizedBox(width: 380, child: fundingPanel(c, owner, ended)),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: left),
          ),
        ),
      );
    });
  }

  Widget? bottomBar() {
    final width = MediaQuery.sizeOf(context).width;
    if (data == null || !canSupport || width >= 920) return null;
    final c = campaign;
    return SafeArea(
      child: Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
            color: surface, border: Border(top: BorderSide(color: inkLine))),
        child: Row(children: [
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(shortMoney((c['raised'] as num?) ?? 0),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: strong)),
              Text('${(fraction(c) * 100).round()}% funded',
                  style: TextStyle(color: inkMuted, fontSize: 12)),
            ]),
          ),
          SizedBox(
            height: 48,
            child: FilledButton(
                onPressed: paying ? null : support,
                child: Text(paying ? 'Processing...' : 'Back this campaign')),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    return Scaffold(
      appBar: AppBar(title: Text('Campaign')),
      bottomNavigationBar: bottomBar(),
      body: d == null
          ? Center(
              child: problem == null
                  ? BrandSpinner()
                  : Nothing(
                      icon: Icons.cloud_off_outlined,
                      title: 'This campaign could not be opened',
                      text: problem!,
                      action: 'Try again',
                      onAction: () {
                        setState(() => problem = null);
                        load();
                      }))
          : Column(children: [
              if (paying) LinearProgressIndicator(minHeight: 3),
              Expanded(
                child: RefreshIndicator(
                    onRefresh: load,
                    child: ListView(children: [content(context, d)])),
              ),
            ]),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow(
      {required this.title,
      required this.amount,
      required this.status,
      required this.last,
      this.onProof});
  final String title;
  final num amount;
  final Object? status;
  final bool last;
  final VoidCallback? onProof;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (status) {
      'RELEASED' => (Icons.check_circle, Color(0xFF1B8F5A)),
      'RELEASING' => (Icons.sync, Color(0xFF1F6FEB)),
      'IN_REVIEW' => (Icons.hourglass_top, Color(0xFFB7791F)),
      _ => (Icons.radio_button_unchecked, inkMuted),
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 28,
          child: Column(children: [
            Icon(icon, size: 22, color: color),
            if (!last)
              Expanded(
                  child: Container(
                      width: 2,
                      margin: EdgeInsets.symmetric(vertical: 4),
                      color: inkLine)),
          ]),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: strong))),
                SizedBox(width: 8),
                Text(shortMoney(amount),
                    style:
                        TextStyle(fontWeight: FontWeight.w800, color: strong)),
              ]),
              SizedBox(height: 6),
              Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Tag(milestoneText(status), color: color),
                    if (onProof != null)
                      OutlinedButton(
                          onPressed: onProof, child: Text('Submit proof')),
                  ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// The pictures of a campaign as a swipeable page with small previews beneath.
class _Gallery extends StatefulWidget {
  const _Gallery({required this.campaign, required this.ids});
  final Map<String, dynamic> campaign;
  final List ids;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final controller = PageController();
  int page = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void zoom(String url) => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          child: InteractiveViewer(
            child: Image.network(url,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) => Padding(
                    padding: EdgeInsets.all(40),
                    child: Icon(Icons.broken_image_outlined, color: inkMuted))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final urls = [for (final m in widget.ids) Media.url(m)];
    if (urls.isEmpty) {
      return ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: CampaignCover(widget.campaign, aspect: 16 / 7));
    }
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(children: [
            PageView.builder(
              controller: controller,
              itemCount: urls.length,
              onPageChanged: (i) => setState(() => page = i),
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => zoom(urls[i]),
                child: Image.network(urls[i],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => Container(
                        color: tint,
                        child: Icon(Icons.broken_image_outlined,
                            color: inkMuted))),
              ),
            ),
            if (urls.length > 1)
              Positioned(
                  right: 12,
                  bottom: 12,
                  child: Tag('${page + 1} / ${urls.length}', onMedia: true)),
          ]),
        ),
      ),
      if (urls.length > 1) ...[
        SizedBox(height: 10),
        SizedBox(
          height: 60,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: urls.length,
            separatorBuilder: (context, i) => SizedBox(width: 8),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => controller.animateToPage(i,
                  duration: Duration(milliseconds: 250), curve: Curves.easeOut),
              child: AnimatedContainer(
                duration: Duration(milliseconds: 200),
                width: 84,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        width: 2,
                        color: i == page ? accent : Color(0x00000000))),
                clipBehavior: Clip.antiAlias,
                child: Image.network(urls[i],
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) =>
                        Container(color: tint)),
              ),
            ),
          ),
        ),
      ],
    ]);
  }
}

/// Choose how much to give. Closes with the amount in cents and whether to hide the name.
class _BackSheet extends StatefulWidget {
  const _BackSheet({required this.title, required this.left});
  final String title;
  final num left;

  @override
  State<_BackSheet> createState() => _BackSheetState();
}

class _BackSheetState extends State<_BackSheet> {
  final amount = TextEditingController();
  bool hide = false;
  String? problem;

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  int get value => cents(amount.text.trim().replaceAll(',', ''));

  String? check() {
    if (amount.text.trim().isEmpty) return 'Enter an amount to give';
    if (value < 100) return 'The smallest contribution is USD 1.00';
    if (widget.left > 0 && value > widget.left) {
      return 'This campaign can only take ${shortMoney(widget.left)} more';
    }
    return null;
  }

  void pick(int dollars) => setState(() {
        amount.text = '$dollars';
        problem = null;
      });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final preset = [5, 10, 25, 50, 100]
        .where((d) => widget.left <= 0 || d * 100 <= widget.left)
        .toList();
    final ready = amount.text.trim().isNotEmpty && check() == null;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Back this campaign',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: strong)),
          SizedBox(height: 4),
          Text(widget.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: inkMuted)),
          SizedBox(height: 20),
          TextField(
            controller: amount,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            onChanged: (_) => setState(() => problem = null),
            decoration: InputDecoration(
                prefixText: 'USD  ',
                hintText: '0',
                errorText: problem,
                prefixStyle: TextStyle(fontSize: 18, color: inkMuted)),
          ),
          SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in preset)
              ActionChip(
                  shape: StadiumBorder(),
                  label: Text('USD $d'),
                  onPressed: () => pick(d)),
          ]),
          SizedBox(height: 14),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: hide,
              onChanged: (v) => setState(() => hide = v),
              title: Text('Hide my name'),
              subtitle:
                  Text('You will show as Anonymous in the supporters list.')),
          SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lock_outline, size: 16, color: accent),
            SizedBox(width: 8),
            Expanded(
                child: Text(
                    'Your money is held in escrow. It is paid out only as the organiser completes each milestone.',
                    style: TextStyle(
                        color: inkMuted, fontSize: 12.5, height: 1.4))),
          ]),
          SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: () {
                final why = check();
                if (why != null) {
                  setState(() => problem = why);
                  return;
                }
                Navigator.pop(context, (value, hide));
              },
              child: Text(ready ? 'Give ${shortMoney(value)}' : 'Continue'),
            ),
          ),
        ]),
      ),
    );
  }
}
