// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/network/media.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/pictures.dart';
import '../../data/repositories/campaign_repository.dart';

/// What a status from the funding service means to a person.
String statusText(Object? status) => switch (status) {
      'UNDER_REVIEW' => 'Under review',
      'LIVE' => 'Open for support',
      'FUNDED' => 'Fully funded',
      'COMPLETED' => 'Completed',
      'REJECTED' => 'Not approved',
      'REFUNDING' => 'Being refunded',
      'REFUNDED' => 'Refunded',
      _ => status?.toString() ?? '',
    };

String milestoneText(Object? status) => switch (status) {
      'LOCKED' => 'Waiting for funding',
      'IN_REVIEW' => 'Proof under review',
      'RELEASING' => 'Paying out',
      'RELEASED' => 'Paid out',
      _ => status?.toString() ?? '',
    };

double fraction(Map<String, dynamic> c) {
  final target = (c['target'] as num?) ?? 0;
  final raised = (c['raised'] as num?) ?? 0;
  return target <= 0 ? 0 : (raised / target).clamp(0, 1).toDouble();
}

String dayText(Map<String, dynamic> c) {
  final days = c['daysLeft'];
  if (c['deadline'] == null) return '';
  if (days is num && days > 0) {
    return days == 1 ? '1 day left' : '${days.toInt()} days left';
  }
  return 'Ended';
}

/// One campaign in full: pictures, story, milestones and sponsors, with the actions that fit who is looking.
class CampaignDetailScreen extends StatefulWidget {
  const CampaignDetailScreen({super.key, required this.id});
  final String id;

  @override
  State<CampaignDetailScreen> createState() => _CampaignDetailScreenState();
}

class _CampaignDetailScreenState extends State<CampaignDetailScreen> {
  Map<String, dynamic>? data;
  String? problem;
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

  Future<void> support(Map<String, dynamic> c) async {
    final amount = TextEditingController();
    var hide = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setDialog) => AlertDialog(
          title: const Text('Support this campaign'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount in USD')),
            CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: hide,
                onChanged: (v) => setDialog(() => hide = v ?? false),
                title: const Text('Do not show my name')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Support')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final cents0 = cents(amount.text.trim());
    if (cents0 < 100) {
      toast(context, 'The smallest contribution is USD 1.00');
      return;
    }
    final slot = '${c['id']}:$cents0:$hide';
    final key = keys.putIfAbsent(slot, Api.newKey);
    await attempt(context, () async {
      final res = await CampaignRepository.postCampaignsContributions(
          c['id'], {'amount': cents0, 'anonymous': hide},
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

  @override
  Widget build(BuildContext context) {
    final d = data;
    return Scaffold(
      appBar: AppBar(title: const Text('Campaign')),
      body: d == null
          ? Center(
              child: problem == null
                  ? const BrandSpinner()
                  : EmptyState(problem!, icon: Icons.cloud_off_outlined))
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                  padding: const EdgeInsets.all(12), children: body(d)),
            ),
    );
  }

  List<Widget> body(Map<String, dynamic> d) {
    final c = Map<String, dynamic>.from(d['campaign'] as Map);
    final owner = d['owner'] == true;
    final ended = d['ended'] == true;
    final media = (c['media'] as List?) ?? const [];
    final milestones = (c['milestones'] as List?) ?? const [];
    final sponsors = (d['sponsors'] as List?) ?? const [];
    final raised = (c['raised'] as num?) ?? 0;
    final target = (c['target'] as num?) ?? 0;
    final days = dayText(c);
    final category = (c['category'] ?? '').toString();
    return [
      if (media.isNotEmpty) ...[
        PictureStrip(urls: [for (final m in media) Media.url(m)], height: 230),
        const SizedBox(height: 12),
      ],
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c['title'].toString(),
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
                'By ${c['ownerName'] ?? 'a Brightforth member'}${owner ? ' (you)' : ''}',
                style: TextStyle(color: inkMuted)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 4, children: [
              Chip(label: Text(statusText(c['status']))),
              Chip(
                  label: Text(
                      c['type'] == 'DEBT' ? 'Clearing a debt' : 'Project')),
              if (category.isNotEmpty && category != 'OTHER')
                Chip(
                    label: Text(
                        category[0] + category.substring(1).toLowerCase())),
            ]),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: fraction(c), color: accent),
            const SizedBox(height: 8),
            Text('${money(raised)} raised of ${money(target)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
                [
                  '${(fraction(c) * 100).round()}% funded',
                  '${d['contributions'] ?? 0} contributions',
                  if (days.isNotEmpty) days,
                ].join(', '),
                style: TextStyle(color: inkMuted)),
            if (c['status'] == 'LIVE' && !owner) ...[
              const SizedBox(height: 14),
              ended
                  ? Text(
                      'This campaign has ended and is not taking contributions.',
                      style: TextStyle(color: inkMuted))
                  : FilledButton(
                      onPressed: () => support(c),
                      child: const Text('Support this campaign')),
            ],
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('The story',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(c['story'].toString()),
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text('Milestones',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            for (var i = 0; i < milestones.length; i++)
              ListTile(
                title: Text(milestones[i]['title'].toString()),
                subtitle: Text(
                    '${money(milestones[i]['amount'] as num)}, ${milestoneText(milestones[i]['status'])}'),
                trailing: owner &&
                        c['status'] == 'FUNDED' &&
                        milestones[i]['status'] == 'LOCKED'
                    ? TextButton(
                        onPressed: () => proof(c, i),
                        child: const Text('Submit proof'))
                    : null,
              ),
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text('Sponsors',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            if (sponsors.isEmpty)
              Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text('Be the first to back this campaign.',
                      style: TextStyle(color: inkMuted))),
            for (final s in sponsors)
              ListTile(
                dense: true,
                title: Text('${s['name']}${s['mine'] == true ? ' (you)' : ''}'),
                subtitle: Text(ago(s['createdAt'])),
                trailing: Text(money(s['amount'] as num),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
      ),
    ];
  }
}
