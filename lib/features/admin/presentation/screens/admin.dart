import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'staff.dart';
import '../../../account/presentation/screens/security.dart';
import '../../data/repositories/admin_repository.dart';
import '../../../funding/data/repositories/campaign_repository.dart';
import '../../../social/data/repositories/social_repository.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';

/// Each staff role sees only the tabs it can use. The services enforce the same rules.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  Widget decide(BuildContext c, Future<dynamic> Function(Object? body) send,
          VoidCallback reload) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (final ok in [true, false])
          IconButton(
            icon: Icon(ok ? Icons.check : Icons.close,
                color: ok ? Colors.green : Colors.red),
            onPressed: () => attempt(c, () async {
              await send({'approve': ok});
              reload();
            }),
          ),
      ]);

  Widget kycQueue() => Loader(
        load: () async => await AdminRepository.getAdminKyc() as List,
        item: (c, u, reload) => ListTile(
          title: Text('${u['name']}  (${u['idType']})'),
          subtitle: kycDocuments(c, u),
          trailing: decide(
              c,
              (body) => AdminRepository.postAdminKycDecision(u['id'], body),
              reload),
        ),
      );

  Widget sponsorQueue() => Loader(
        load: () async => await AdminRepository.getAdminSponsors() as List,
        item: (c, u, reload) => ListTile(
          title: Text(u['name'].toString()),
          subtitle: Text(u['email'].toString()),
          trailing: decide(
              c,
              (body) =>
                  AdminRepository.postAdminSponsorsDecision(u['id'], body),
              reload),
        ),
      );

  Widget campaigns() => Loader(
        load: () async => await CampaignRepository.getAdminCampaigns() as List,
        item: (c, x, reload) => ListTile(
          title: Text('${x['title']}  ${kes(x['target'] as num)}'),
          subtitle: Text(x['story'].toString()),
          trailing: decide(
              c,
              (body) =>
                  CampaignRepository.postAdminCampaignsDecision(x['id'], body),
              reload),
        ),
      );

  Widget milestones() => Loader(
        load: () async => await CampaignRepository.getAdminCampaigns2() as List,
        item: (c, x, reload) {
          final ms = x['milestones'] as List;
          return Column(children: [
            for (var i = 0; i < ms.length; i++)
              if (['IN_REVIEW', 'RELEASING'].contains(ms[i]['status']))
                ListTile(
                  title: Text(
                      '${x['title']}: ${ms[i]['title']}  ${kes(ms[i]['amount'] as num)}'),
                  subtitle: SelectableText(ms[i]['evidence'].toString()),
                  trailing: FilledButton(
                    child: const Text('Release'),
                    onPressed: () => attempt(c, () async {
                      await CampaignRepository
                          .postAdminCampaignsMilestonesRelease(x['id'], i, {});
                      reload();
                    }),
                  ),
                ),
          ]);
        },
      );

  Widget stuckPayments() => Loader(
        load: () async =>
            await CampaignRepository.getStuckContributions() as List,
        empty: 'No stuck payments',
        item: (c, k, reload) {
          final since = DateTime.tryParse('${k['createdAt']}')?.toLocal();
          final error = k['lastError'];
          return Card(
            child: ListTile(
              title: Text(
                  '${kes(k['amount'] as num)} for ${k['campaignTitle'] ?? k['campaignId']}'),
              subtitle: SelectableText([
                'Sponsor: ${k['sponsorId']}',
                if (since != null)
                  'Pending since ${since.toString().split('.').first}',
                if (error != null) 'Failed checks: ${k['attempts']}. $error',
              ].join('\n')),
              trailing: FilledButton(
                child: const Text('Check now'),
                onPressed: () => attempt(c, () async {
                  final res = await CampaignRepository.resolveContribution(
                      k['id']);
                  if (c.mounted) {
                    toast(
                        c,
                        res['status'] == 'FAILED'
                            ? 'The sponsor was not charged. Their place has been released.'
                            : 'The sponsor was charged. The contribution is recorded.');
                  }
                  reload();
                }),
              ),
            ),
          );
        },
      );

  Widget withdrawals() => Loader(
        load: () async => await WalletRepository.getAdminWithdrawals() as List,
        item: (c, w, reload) {
          return ListTile(
            title: Text('${kes(w['amount'] as num)} to ${w['phone']}'),
            subtitle: Text(w['status'].toString()),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              TextButton(
                  child: const Text('Paid'),
                  onPressed: () async {
                    final v = await ask(
                        c, 'Record payment', ['M-Pesa receipt number']);
                    if (v == null || !c.mounted) return;
                    await attempt(c, () async {
                      await WalletRepository.postAdminWithdrawalsPaid(
                          Uri.encodeComponent(w['id'].toString()),
                          {'receipt': v[0]});
                      reload();
                    });
                  }),
              TextButton(
                  child: const Text('Return'),
                  onPressed: () => attempt(c, () async {
                        await WalletRepository.postAdminWithdrawalsFailed(
                            Uri.encodeComponent(w['id'].toString()), {});
                        reload();
                      })),
            ]),
          );
        },
      );

  Widget reports() => Loader(
        load: () async => await SocialRepository.getAdminReports() as List,
        item: (c, r, reload) => ListTile(
          title: Text('${r['targetType']}: ${r['reason']}'),
          subtitle: SelectableText(r['targetId'].toString()),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (r['targetType'].toString().toUpperCase() == 'POST')
              TextButton(
                  child: const Text('Take down'),
                  onPressed: () async {
                    if (!await sure(c, 'Take down this post?') || !c.mounted) {
                      return;
                    }
                    await attempt(c, () async {
                      await SocialRepository.deleteAdminPostsById(
                          r['targetId']);
                      await SocialRepository.deleteAdminReportsById(r['id']);
                      reload();
                    });
                  }),
            TextButton(
                child: const Text('Dismiss'),
                onPressed: () => attempt(c, () async {
                      await SocialRepository.deleteAdminReportsById(r['id']);
                      reload();
                    })),
          ]),
        ),
      );

  Widget auditLog() => Loader(
        load: () async => await AdminRepository.getAdminAudit() as List,
        item: (c, a, reload) => ListTile(
          title: Text(a['action'].toString()),
          subtitle: SelectableText(
              '${a['at']}\nBy ${a['actor']}  on ${a['target']}  from ${a['ip']}'),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (Api.user['mfaSetupRequired'] == true) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.shield_outlined, size: 56),
          const SizedBox(height: 12),
          const Text('Staff tools need two-factor authentication.'),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SecurityScreen())),
              child: const Text('Set it up')),
        ]),
      );
    }
    final role = Api.user['role'];
    bool can(List<String> roles) => role == 'ADMIN' || roles.contains(role);
    final tabs = <(String, Widget)>[
      if (can([])) ('Users', const UsersTab()),
      if (can(['COMPLIANCE'])) ...[
        ('KYC', kycQueue()),
        ('Sponsors', sponsorQueue()),
        ('Campaigns', campaigns()),
      ],
      if (can(['FINANCE'])) ...[
        ('Milestones', milestones()),
        ('Stuck payments', stuckPayments()),
        ('Withdrawals', withdrawals()),
      ],
      if (can(['MODERATOR'])) ('Reports', reports()),
      if (can([])) ...[
        ('Settings', const SettingsTab()),
        ('Audit', auditLog()),
      ],
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(children: [
        TabBar(
            isScrollable: true, tabs: [for (final t in tabs) Tab(text: t.$1)]),
        Expanded(child: TabBarView(children: [for (final t in tabs) t.$2])),
      ]),
    );
  }
}
