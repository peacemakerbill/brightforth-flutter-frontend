import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/campaign_repository.dart';

class CampaignsScreen extends StatefulWidget {
  const CampaignsScreen({super.key});
  @override
  State<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends State<CampaignsScreen> {
  bool mine = false;
  // One key per intended contribution, kept until it succeeds, so a retry after a timeout cannot pay twice.
  final Map<String, String> keys = {};

  Future<void> create(VoidCallback reload) async {
    final type = await showDialog<String>(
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
    if (type == null || !mounted) return;
    final debt = type == 'DEBT';
    final v = await ask(context, debt ? 'Debt campaign' : 'Project campaign', [
      'Title',
      'Your story',
      if (debt) 'Who do you owe?',
      if (debt)
        'Amount in USD'
      else
        'Milestones, e.g. Materials:40000, Prototype:25000',
    ]);
    if (v == null || !mounted) return;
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
        'type': type,
        'title': v[0],
        'story': v[1],
        'country': 'KE',
        if (debt) 'creditor': v[2],
        'milestones': milestones,
      });
      if (mounted) toast(context, 'Submitted for review');
      reload();
    });
  }

  Future<void> contribute(String id, VoidCallback reload) async {
    final v = await ask(context, 'Support this campaign', ['Amount in USD']);
    if (v == null || !mounted) return;
    final amount = cents(v[0]);
    final slot = '$id:$amount';
    final key = keys.putIfAbsent(slot, Api.newKey);
    await attempt(context, () async {
      final res = await CampaignRepository.postCampaignsContributions(
          id, {'amount': amount},
          key: key);
      keys.remove(slot);
      if (mounted) {
        toast(
            context,
            res is Map && res['status'] == 'FAILED'
                ? 'That payment did not go through and you have not been charged. Please try again.'
                : 'Thank you. Your support is held in escrow.');
      }
      reload();
    });
  }

  @override
  Widget build(BuildContext context) => Loader(
        key: ValueKey(mine),
        load: () async =>
            await CampaignRepository.getCampaigns(mine ? '/mine' : '') as List,
        empty: 'No campaigns yet',
        header: (reload) => Row(children: [
          FilterChip(
              label: const Text('My campaigns'),
              selected: mine,
              onSelected: (v) => setState(() => mine = v)),
          const Spacer(),
          FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Start'),
              onPressed: () => create(reload)),
        ]),
        item: (c, x, reload) {
          final target = (x['target'] as num), raised = (x['raised'] as num);
          final milestones = (x['milestones'] as List?) ?? [];
          return Card(
            child: ExpansionTile(
              title: Text(x['title'].toString()),
              subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${x['status']}   ${money(raised)} of ${money(target)}'),
                    LinearProgressIndicator(
                        value: target == 0 ? 0 : raised / target, color: coral),
                  ]),
              childrenPadding: const EdgeInsets.all(12),
              children: [
                Text(x['story'].toString()),
                for (var i = 0; i < milestones.length; i++)
                  ListTile(
                    title: Text(milestones[i]['title'].toString()),
                    subtitle: Text(
                        '${money(milestones[i]['amount'] as num)}   ${milestones[i]['status']}'),
                    trailing: mine &&
                            x['status'] == 'FUNDED' &&
                            milestones[i]['status'] == 'LOCKED'
                        ? TextButton(
                            child: const Text('Submit proof'),
                            onPressed: () async {
                              final v = await ask(c, 'Proof of work', [
                                'Describe it and paste links to photos or receipts'
                              ]);
                              if (v == null || !c.mounted) return;
                              await attempt(c, () async {
                                await CampaignRepository
                                    .postCampaignsMilestonesEvidence(
                                        x['id'], i, {'evidence': v[0]});
                                reload();
                              });
                            })
                        : null,
                  ),
                if (x['status'] == 'LIVE' && x['ownerId'] != Api.user['id'])
                  FilledButton(
                      onPressed: () => contribute(x['id'].toString(), reload),
                      child: const Text('Sponsor')),
              ],
            ),
          );
        },
      );
}
