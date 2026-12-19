import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'finance_tools.dart';
import 'staff.dart';
import '../../../account/presentation/screens/security.dart';
import '../../data/repositories/admin_repository.dart';
import '../../../funding/data/repositories/campaign_repository.dart';
import '../../../funding/presentation/widgets/documents.dart';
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
        searchHint: 'Search identity checks',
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
        searchHint: 'Search sponsor requests',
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
        searchHint: 'Search campaigns',
        load: () async {
          // Campaigns waiting for a decision, then any other campaign with a document nobody has looked at yet.
          final rows = <dynamic>[];
          final seen = <Object?>{};
          for (final s in const ['UNDER_REVIEW', 'DOCUMENTS']) {
            for (final x
                in await CampaignRepository.getAdminCampaignsByStatus(s)
                    as List) {
              if (seen.add(x['id'])) rows.add(x);
            }
          }
          return rows;
        },
        item: (c, x, reload) => Column(children: [
          ListTile(
            title: Text('${x['title']}  ${money(x['target'] as num)}'),
            subtitle: Text(x['story'].toString()),
            trailing: x['status'] == 'UNDER_REVIEW'
                ? decide(
                    c,
                    (body) => CampaignRepository.postAdminCampaignsDecision(
                        x['id'], body),
                    reload)
                : Text(x['status'].toString()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Align(
                alignment: Alignment.centerLeft,
                child: StaffDocuments(campaignId: x['id'].toString())),
          ),
        ]),
      );

  Widget milestones() => Loader(
        searchHint: 'Search milestones',
        load: () async => await CampaignRepository.getAdminCampaigns2() as List,
        item: (c, x, reload) {
          final ms = x['milestones'] as List;
          return Column(children: [
            for (var i = 0; i < ms.length; i++)
              if (['IN_REVIEW', 'RELEASING'].contains(ms[i]['status']))
                ListTile(
                  title: Text(
                      '${x['title']}: ${ms[i]['title']}  ${money(ms[i]['amount'] as num)}'),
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

  /// Live and funded campaigns that finance can cancel, returning every contribution to its backer.
  Widget refunds() => Loader(
        searchHint: 'Search campaigns',
        empty: 'No campaign can be refunded right now',
        load: () async {
          final rows = <dynamic>[];
          for (final s in const ['LIVE', 'FUNDED', 'REFUNDING']) {
            rows.addAll(
                await CampaignRepository.getAdminCampaignsByStatus(s) as List);
          }
          return rows;
        },
        item: (c, x, reload) => ListTile(
          title: Text('${x['title']}  ${money(x['target'] as num)}'),
          subtitle: Text(
              '${x['status']}. Raised ${money((x['raised'] ?? 0) as num)}'),
          trailing: OutlinedButton(
            child: const Text('Refund backers'),
            onPressed: () async {
              if (!await sure(
                  c, 'Cancel "${x['title']}" and return every contribution?')) {
                return;
              }
              if (!c.mounted) return;
              await attempt(c, () async {
                await CampaignRepository.postAdminCampaignsRefund(x['id']);
                if (c.mounted) toast(c, 'Refund done');
                reload();
              });
            },
          ),
        ),
      );

  Widget stuckPayments() => Loader(
        searchHint: 'Search payments',
        load: () async =>
            await CampaignRepository.getStuckContributions() as List,
        empty: 'No stuck payments',
        item: (c, k, reload) {
          final since = DateTime.tryParse('${k['createdAt']}')?.toLocal();
          final error = k['lastError'];
          return Card(
            child: ListTile(
              title: Text(
                  '${money(k['amount'] as num)} for ${k['campaignTitle'] ?? k['campaignId']}'),
              subtitle: SelectableText([
                'Sponsor: ${k['sponsorId']}',
                if (since != null)
                  'Pending since ${since.toString().split('.').first}',
                if (error != null) 'Failed checks: ${k['attempts']}. $error',
              ].join('\n')),
              trailing: FilledButton(
                child: const Text('Check now'),
                onPressed: () => attempt(c, () async {
                  final res =
                      await CampaignRepository.resolveContribution(k['id']);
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

  /// Deposits, payouts and M-Pesa operations that did not settle by themselves.
  Widget payments() => Loader(
        searchHint: 'Search payments',
        load: () => WalletRepository.getPending(),
        empty: 'Nothing is waiting',
        item: (c, w, reload) {
          final type = w['entityType'].toString();
          final amount = w['amount'] as num?;
          final decidable = w['resolvableViaApi'] == true &&
              (type == 'DEPOSIT' || type == 'DISBURSEMENT');
          return ListTile(
            title: Text(
                '${w['displaySummary']}${amount == null ? '' : '  ${usd(amount)}'}'),
            subtitle: SelectableText([
              'Waiting ${w['minutesPending']} minutes',
              'Reference ${w['reference']}',
              if (w['resolutionMessage'] != null) w['resolutionMessage'],
            ].join('\n')),
            trailing: !decidable
                ? null
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    TextButton(
                        child: const Text('Approve'),
                        onPressed: () => attempt(c, () async {
                              if (type == 'DEPOSIT') {
                                await WalletRepository.postApproveDeposit(
                                    Uri.encodeComponent(w['id'].toString()));
                              } else {
                                await WalletRepository.postApproveWithdrawal(
                                    Uri.encodeComponent(w['id'].toString()));
                              }
                              reload();
                            })),
                    TextButton(
                        child: const Text('Reject'),
                        onPressed: () async {
                          final v = await ask(c, 'Reject', ['Reason']);
                          if (v == null || v[0].isEmpty || !c.mounted) return;
                          await attempt(c, () async {
                            final id = Uri.encodeComponent(w['id'].toString());
                            if (type == 'DEPOSIT') {
                              await WalletRepository.postRejectDeposit(
                                  id, v[0]);
                            } else {
                              await WalletRepository.postRejectWithdrawal(
                                  id, v[0]);
                            }
                            reload();
                          });
                        }),
                  ]),
          );
        },
      );

  /// The wallet's totals, and a way to record a payment made to a debt campaign's creditor.
  Widget finance() => Loader(
        load: () async {
          final s = await WalletRepository.getFinanceSummary();
          return [
            for (final e in s.entries) {'name': e.key, 'value': e.value}
          ];
        },
        empty: 'No figures yet',
        header: (reload) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Builder(
              builder: (c) => OutlinedButton(
                    child: const Text('Record a payment to a creditor'),
                    onPressed: () async {
                      final v = await ask(c, 'Paid to a creditor', [
                        'Campaign id',
                        'Your reference for this payment',
                        'Amount in USD'
                      ]);
                      if (v == null || !c.mounted) return;
                      await attempt(c, () async {
                        final r = await WalletRepository.postCreditorPayout(
                            Uri.encodeComponent(v[0]),
                            {'reference': v[1], 'amount': cents(v[2])});
                        if (c.mounted) {
                          toast(c,
                              '${money(r['remaining'] as num)} is still owed');
                        }
                        reload();
                      });
                    },
                  )),
        ),
        item: (c, r, reload) => ListTile(
          title: Text(r['name'].toString()),
          trailing: Text(r['value'].toString()),
        ),
      );

  Widget reports() => Loader(
        searchHint: 'Search reports',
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
        searchHint: 'Search the audit log',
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
        ('Alerts', const AlertsTab()),
        ('Milestones', milestones()),
        ('Refunds', refunds()),
        ('Stuck payments', stuckPayments()),
        ('Payments', payments()),
        ('Wallets', const WalletsTab()),
        ('Adjustments', const AdjustmentsTab()),
        ('Providers', const ProvidersTab()),
        ('Platform', const PlatformTab()),
        ('Finance', finance()),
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
