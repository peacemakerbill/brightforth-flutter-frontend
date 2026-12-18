// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/pictures.dart';
import '../../data/repositories/campaign_repository.dart';
import 'campaign_detail.dart';

const _categories = <String, String>{
  'EDUCATION': 'Education',
  'HEALTH': 'Health',
  'BUSINESS': 'Business',
  'COMMUNITY': 'Community',
  'EMERGENCY': 'Emergency',
  'FAMILY': 'Family',
  'OTHER': 'Other',
};

const _sorts = <String, String>{
  'newest': 'Newest',
  'ending': 'Ending soon',
  'raised': 'Most raised',
};

/// Browse what people are raising, see your own campaigns, and the ones you have backed.
class CampaignsScreen extends StatefulWidget {
  const CampaignsScreen({super.key});
  @override
  State<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends State<CampaignsScreen> {
  String view = 'browse';
  String type = '';
  String category = '';
  String sort = 'newest';
  String query = '';
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String get path {
    if (view == 'mine') return '/mine';
    if (view == 'backed') return '/backed';
    final parts = <String>[
      if (query.isNotEmpty) 'q=${Uri.encodeQueryComponent(query)}',
      if (type.isNotEmpty) 'type=$type',
      if (category.isNotEmpty) 'category=$category',
      'sort=$sort',
    ];
    return '?${parts.join('&')}';
  }

  Future<void> create(VoidCallback reload) async {
    final kind = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
          title: const Text('What do you need help with?'),
          children: [
            SimpleDialogOption(
                onPressed: () => Navigator.pop(c, 'PROJECT'),
                child: const Text('Funding a project')),
            SimpleDialogOption(
                onPressed: () => Navigator.pop(c, 'DEBT'),
                child: const Text('Clearing a debt')),
          ]),
    );
    if (kind == null || !mounted) return;
    final debt = kind == 'DEBT';
    final v = await ask(context, debt ? 'Debt campaign' : 'Project campaign', [
      'Title',
      'Your story',
      if (debt) 'Who do you owe?',
      if (debt)
        'Amount in USD'
      else
        'Milestones, e.g. Materials:40000, Prototype:25000',
      'Days to raise it, 2 to 365 (empty for no deadline)',
    ]);
    if (v == null || !mounted) return;
    final days = v.last.trim().isEmpty ? null : int.tryParse(v.last.trim());
    if (v.last.trim().isNotEmpty && (days == null || days < 2 || days > 365)) {
      toast(context, 'Days must be a number from 2 to 365');
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(title: const Text('Category'), children: [
        for (final e in _categories.entries)
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, e.key), child: Text(e.value)),
      ]),
    );
    if (chosen == null || !mounted) return;
    final pictures = await choosePictures(context,
        title: 'Add pictures (optional)', most: 6);
    if (!mounted) return;
    final milestones = debt
        ? [
            {'title': 'Pay ${v[2]}', 'amount': cents(v[3])}
          ]
        : [
            for (final part in v[2].split(',').where((s) => s.contains(':')))
              {
                'title': part.split(':')[0].trim(),
                'amount': cents(part.split(':')[1].trim())
              }
          ];
    await attempt(context, () async {
      await CampaignRepository.postCampaigns({
        'type': kind,
        'title': v[0],
        'story': v[1],
        'country': 'KE',
        'category': chosen,
        'media': pictures ?? const <String>[],
        if (days != null)
          'deadline': DateTime.now()
              .toUtc()
              .add(Duration(days: days))
              .toIso8601String(),
        if (debt) 'creditor': v[2],
        'milestones': milestones,
      });
      if (mounted) toast(context, 'Submitted for review');
      reload();
    });
  }

  void open(String id, VoidCallback reload) => Navigator.push(context,
          MaterialPageRoute(builder: (_) => CampaignDetailScreen(id: id)))
      .then((_) => reload());

  Widget card(Map<String, dynamic> x, VoidCallback reload) {
    final media = (x['media'] as List?) ?? const [];
    final target = (x['target'] as num?) ?? 0;
    final raised = (x['raised'] as num?) ?? 0;
    final days = dayText(x);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(x['id'].toString(), reload),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (media.isNotEmpty)
            SizedBox(
              height: 150,
              width: double.infinity,
              child: Image.network(Media.url(media.first),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => Container(
                      color: inkLine,
                      child:
                          Icon(Icons.broken_image_outlined, color: inkMuted))),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x['title'].toString(),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('By ${x['ownerName'] ?? 'a Brightforth member'}',
                  style: TextStyle(color: inkMuted, fontSize: 12)),
              const SizedBox(height: 10),
              LinearProgressIndicator(value: fraction(x), color: accent),
              const SizedBox(height: 6),
              Text('${money(raised)} of ${money(target)}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                  [
                    statusText(x['status']),
                    if (days.isNotEmpty) days,
                  ].join(', '),
                  style: TextStyle(color: inkMuted, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget backedRow(Map<String, dynamic> k, VoidCallback reload) {
    final c = k['campaign'];
    final amount = money(k['amount'] as num);
    final state = switch (k['status']) {
      'DONE' => 'In escrow',
      'FAILED' => 'Did not go through',
      'REFUNDED' => 'Refunded',
      _ => 'Processing',
    };
    if (c is! Map) {
      return Card(
          child: ListTile(
              title: Text(amount),
              subtitle: Text('$state, ${ago(k['createdAt'])}')));
    }
    final campaign = Map<String, dynamic>.from(c);
    return Card(
      child: ListTile(
        onTap: () => open(campaign['id'].toString(), reload),
        title: Text(campaign['title'].toString()),
        subtitle: Text(
            '$amount, $state, ${ago(k['createdAt'])}\n${statusText(campaign['status'])}, ${money((campaign['raised'] as num?) ?? 0)} of ${money((campaign['target'] as num?) ?? 0)}'),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  Widget header(VoidCallback reload) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                  label: const Text('Browse'),
                  selected: view == 'browse',
                  onSelected: (_) => setState(() => view = 'browse')),
              ChoiceChip(
                  label: const Text('My campaigns'),
                  selected: view == 'mine',
                  onSelected: (_) => setState(() => view = 'mine')),
              ChoiceChip(
                  label: const Text('Backed by me'),
                  selected: view == 'backed',
                  onSelected: (_) => setState(() => view = 'backed')),
            ]),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Start'),
              onPressed: () => create(reload)),
        ]),
        if (view == 'browse') ...[
          const SizedBox(height: 12),
          TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search campaigns',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Clear',
                      onPressed: () {
                        search.clear();
                        setState(() => query = '');
                      }),
            ),
            onSubmitted: (v) => setState(() => query = v.trim()),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
                label: const Text('All'),
                selected: type.isEmpty,
                onSelected: (_) => setState(() => type = '')),
            ChoiceChip(
                label: const Text('Projects'),
                selected: type == 'PROJECT',
                onSelected: (_) => setState(() => type = 'PROJECT')),
            ChoiceChip(
                label: const Text('Debts'),
                selected: type == 'DEBT',
                onSelected: (_) => setState(() => type = 'DEBT')),
            for (final e in _sorts.entries)
              ChoiceChip(
                  label: Text(e.value),
                  selected: sort == e.key,
                  onSelected: (_) => setState(() => sort = e.key)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
                label: const Text('Any category'),
                selected: category.isEmpty,
                onSelected: (_) => setState(() => category = '')),
            for (final e in _categories.entries)
              ChoiceChip(
                  label: Text(e.value),
                  selected: category == e.key,
                  onSelected: (_) => setState(() => category = e.key)),
          ]),
        ],
        const SizedBox(height: 8),
      ]);

  @override
  Widget build(BuildContext context) => Loader(
        key: ValueKey('$view|$type|$category|$sort|$query'),
        load: () async => await CampaignRepository.getCampaigns(path) as List,
        empty: view == 'backed'
            ? 'You have not backed a campaign yet'
            : 'No campaigns found',
        header: header,
        item: (c, x, reload) =>
            view == 'backed' ? backedRow(x, reload) : card(x, reload),
      );
}
