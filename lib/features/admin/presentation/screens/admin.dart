import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart' show ago;
import '../../../../core/ui/ui.dart';
import 'finance_tools.dart';
import 'staff.dart';
import '../../data/repositories/admin_repository.dart';
import '../../../funding/data/repositories/campaign_repository.dart';
import '../../../funding/presentation/widgets/documents.dart';
import '../../../social/data/repositories/social_repository.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';
import '../widgets/admin_cards.dart';

String _action(Object? a) => nice('$a'.replaceAll(RegExp(r'[.:_]'), ' '));

/// Each staff role sees only the tabs it can use. The services enforce the same rules.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  /// Approve and reject as two clear buttons in a detail panel.
  Widget decision(BuildContext panel, BuildContext list,
          Future<dynamic> Function(Object? body) send, VoidCallback reload,
          {required String what,
          String approve = 'Approve',
          String reject = 'Reject'}) =>
      Wrap(spacing: 10, runSpacing: 10, children: [
        bigAction(approve, Icons.check, () async {
          if (!await confirmStep(panel,
                  title: 'Approve $what?',
                  message: 'Go ahead only when you have checked the details.',
                  confirm: approve) ||
              !panel.mounted ||
              !list.mounted) {
            return;
          }
          await finish(
              panel, list, () => send({'approve': true}), reload, 'Approved');
        }, primary: true),
        bigAction(reject, Icons.close, () async {
          if (!await confirmStep(panel,
                  title: 'Reject $what?',
                  message: 'It will be marked as rejected.',
                  confirm: reject,
                  danger: true) ||
              !panel.mounted ||
              !list.mounted) {
            return;
          }
          await finish(
              panel, list, () => send({'approve': false}), reload, 'Rejected');
        }, danger: true),
      ]);

  Widget milestoneRows(List ms) => Column(children: [
        for (var i = 0; i < ms.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration:
                BoxDecoration(border: Border(bottom: BorderSide(color: inkLine))),
            child: Row(children: [
              Expanded(
                  child: Text('${i + 1}. ${ms[i]['title']}',
                      style: TextStyle(color: strong))),
              Text(money((ms[i]['amount'] as num?) ?? 0),
                  style: TextStyle(color: inkMuted)),
              const SizedBox(width: 10),
              AdminTag('${ms[i]['status'] ?? ''}'),
            ]),
          ),
      ]);

  Widget kycQueue() => Loader(
        searchHint: 'Search identity checks',
        empty: 'No identity checks are waiting',
        load: () async => await AdminRepository.getAdminKyc() as List,
        item: (c, u, reload) => listGap(AdminCard(
          leading: const IconBadge(Icons.badge_outlined, tone: Tone.warn),
          title: '${u['name']}',
          subtitle: nice(u['idType']),
          lines: ['${u['email'] ?? ''}'],
          tags: const [AdminTag('Waiting', tone: Tone.warn)],
          onTap: () => openRecord(c,
              title: '${u['name']}',
              subtitle: 'Identity check',
              icon: Icons.badge_outlined,
              body: (p) => [
                    Facts(factsOf(u, skip: const {'id'})),
                    const AdminSection('Documents'),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: kycDocuments(p, u)),
                    const AdminSection('Decision'),
                    decision(
                        p,
                        c,
                        (body) =>
                            AdminRepository.postAdminKycDecision(u['id'], body),
                        reload,
                        what: 'this identity check'),
                  ]),
        )),
      );

  Widget sponsorQueue() => Loader(
        searchHint: 'Search sponsor requests',
        empty: 'No sponsor requests are waiting',
        load: () async => await AdminRepository.getAdminSponsors() as List,
        item: (c, u, reload) => listGap(AdminCard(
          leading:
              const IconBadge(Icons.volunteer_activism_outlined, tone: Tone.warn),
          title: '${u['name']}',
          subtitle: '${u['email'] ?? ''}',
          tags: const [AdminTag('Waiting', tone: Tone.warn)],
          onTap: () => openRecord(c,
              title: '${u['name']}',
              subtitle: 'Sponsor request',
              icon: Icons.volunteer_activism_outlined,
              body: (p) => [
                    Facts(factsOf(u, skip: const {'id'})),
                    const AdminSection('Decision'),
                    decision(
                        p,
                        c,
                        (body) => AdminRepository.postAdminSponsorsDecision(
                            u['id'], body),
                        reload,
                        what: 'this sponsor request'),
                  ]),
        )),
      );

  Widget campaigns() => Loader(
        searchHint: 'Search campaigns',
        empty: 'No campaign is waiting for a decision',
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
        item: (c, x, reload) => listGap(AdminCard(
          leading: IconBadge(Icons.campaign_outlined,
              tone: toneOf(x['status'])),
          title: '${x['title']}',
          subtitle: '${x['story'] ?? ''}',
          lines: ['Goal ${money((x['target'] as num?) ?? 0)}'],
          tags: [
            AdminTag('${x['type'] ?? ''}', tone: Tone.quiet),
            AdminTag('${x['status'] ?? ''}'),
          ],
          onTap: () => openRecord(c,
              title: '${x['title']}',
              subtitle: 'Campaign for review',
              icon: Icons.campaign_outlined,
              maxWidth: 720,
              body: (p) => [
                    Facts(factsOf(x,
                        skip: const {'id', 'story', 'media', 'reservations'},
                        format: centsFormat)),
                    const AdminSection('Story'),
                    SelectableText('${x['story'] ?? ''}',
                        style: const TextStyle(height: 1.5)),
                    if (((x['milestones'] as List?) ?? const []).isNotEmpty) ...[
                      const AdminSection('Milestones'),
                      milestoneRows(x['milestones'] as List),
                    ],
                    const AdminSection('Documents'),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: StaffDocuments(campaignId: x['id'].toString())),
                    if (x['status'] == 'UNDER_REVIEW') ...[
                      const AdminSection('Decision'),
                      decision(
                          p,
                          c,
                          (body) => CampaignRepository
                              .postAdminCampaignsDecision(x['id'], body),
                          reload,
                          what: 'this campaign'),
                    ],
                  ]),
        )),
      );

  Widget milestones() => Loader(
        searchHint: 'Search milestones',
        empty: 'No milestone is waiting for release',
        load: () async {
          final rows = <dynamic>[];
          for (final x
              in await CampaignRepository.getAdminCampaigns2() as List) {
            final ms = (x['milestones'] as List?) ?? const [];
            for (var i = 0; i < ms.length; i++) {
              if (['IN_REVIEW', 'RELEASING'].contains(ms[i]['status'])) {
                rows.add({
                  'campaignId': x['id'],
                  'campaign': x['title'],
                  'index': i,
                  'milestone': ms[i],
                });
              }
            }
          }
          return rows;
        },
        item: (c, r, reload) {
          final m = Map<String, dynamic>.from(r['milestone'] as Map);
          return listGap(AdminCard(
            leading: IconBadge(Icons.flag_outlined, tone: toneOf(m['status'])),
            title: '${m['title']}',
            subtitle: '${r['campaign']}',
            lines: [money((m['amount'] as num?) ?? 0)],
            tags: [AdminTag('${m['status']}')],
            onTap: () => openRecord(c,
                title: '${m['title']}',
                subtitle: '${r['campaign']}',
                icon: Icons.flag_outlined,
                body: (p) => [
                      Facts([
                        ('Campaign', '${r['campaign']}'),
                        ('Milestone', '${(r['index'] as int) + 1}'),
                        ('Amount', money((m['amount'] as num?) ?? 0)),
                        ('Status', nice(m['status'])),
                      ]),
                      const AdminSection('Proof sent by the organiser'),
                      SelectableText('${m['evidence'] ?? 'Nothing was written.'}',
                          style: const TextStyle(height: 1.5)),
                      const AdminSection('Decision'),
                      bigAction('Release the money', Icons.lock_open, () async {
                        if (!await confirmStep(p,
                                title:
                                    'Release ${money((m['amount'] as num?) ?? 0)} to the organiser?',
                                message:
                                    'Milestone ${(r['index'] as int) + 1} of "${r['campaign']}" is paid out of escrow.',
                                confirm: 'Release money') ||
                            !p.mounted ||
                            !c.mounted) {
                          return;
                        }
                        await finish(
                            p,
                            c,
                            () => CampaignRepository
                                .postAdminCampaignsMilestonesRelease(
                                    r['campaignId'], r['index'], {}),
                            reload,
                            'Released');
                      }, primary: true),
                    ]),
          ));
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
        item: (c, x, reload) => listGap(AdminCard(
          leading:
              IconBadge(Icons.currency_exchange, tone: toneOf(x['status'])),
          title: '${x['title']}',
          subtitle:
              'Raised ${money((x['raised'] ?? 0) as num)} of ${money((x['target'] as num?) ?? 0)}',
          tags: [AdminTag('${x['status']}')],
          onTap: () => openRecord(c,
              title: '${x['title']}',
              subtitle: 'Campaign',
              icon: Icons.currency_exchange,
              body: (p) => [
                    Facts(factsOf(x,
                        skip: const {'id', 'story', 'media', 'reservations'},
                        format: centsFormat)),
                    const AdminSection('Refund'),
                    const PanelNote(
                        'Cancels the campaign and returns every contribution to the person who made it. This cannot be undone.',
                        icon: Icons.warning_amber_outlined),
                    const SizedBox(height: 12),
                    bigAction('Refund backers', Icons.undo, () async {
                      if (!await confirmStep(p,
                              title:
                                  'Cancel "${x['title']}" and refund every backer?',
                              message:
                                  'Every contribution goes back to the person who made it. This cannot be undone.',
                              confirm: 'Refund backers',
                              danger: true) ||
                          !p.mounted) {
                        return;
                      }
                      if (!p.mounted || !c.mounted) return;
                      await finish(
                          p,
                          c,
                          () => CampaignRepository.postAdminCampaignsRefund(
                              x['id']),
                          reload,
                          'Refund done');
                    }, primary: true, danger: true),
                  ]),
        )),
      );

  Widget stuckPayments() => Loader(
        searchHint: 'Search payments',
        load: () async =>
            await CampaignRepository.getStuckContributions() as List,
        empty: 'No stuck payments',
        item: (c, k, reload) {
          final since = DateTime.tryParse('${k['createdAt']}')?.toLocal();
          final error = k['lastError'];
          return listGap(AdminCard(
            leading: const IconBadge(Icons.hourglass_top, tone: Tone.warn),
            title: money((k['amount'] as num?) ?? 0),
            subtitle: 'For ${k['campaignTitle'] ?? k['campaignId']}',
            lines: [
              if (since != null)
                'Pending since ${since.toString().split('.').first}',
              if (error != null) '$error',
            ],
            tags: [
              if (k['attempts'] != null)
                AdminTag('${k['attempts']} failed checks', tone: Tone.warn),
            ],
            onTap: () => openRecord(c,
                title: money((k['amount'] as num?) ?? 0),
                subtitle: 'A contribution that has not settled',
                icon: Icons.hourglass_top,
                body: (p) => [
                      Facts(factsOf(k, format: centsFormat)),
                      const AdminSection('What to do'),
                      const PanelNote(
                          'Asks the payment provider what happened. If the sponsor was charged the contribution is recorded. If not, their place is released.'),
                      const SizedBox(height: 12),
                      bigAction('Check now', Icons.refresh, () async {
                        try {
                          final res = await CampaignRepository
                              .resolveContribution(k['id']);
                          if (p.mounted) Navigator.pop(p);
                          if (c.mounted) {
                            toast(
                                c,
                                res['status'] == 'FAILED'
                                    ? 'The sponsor was not charged. Their place has been released.'
                                    : 'The sponsor was charged. The contribution is recorded.');
                          }
                          reload();
                        } catch (e) {
                          if (p.mounted) toast(p, Api.message(e));
                        }
                      }, primary: true),
                    ]),
          ));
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
          return listGap(AdminCard(
            leading: IconBadge(
                type == 'DEPOSIT'
                    ? Icons.south_west
                    : Icons.north_east,
                tone: Tone.warn),
            title: '${w['displaySummary']}',
            subtitle: amount == null ? null : usd(amount),
            lines: [
              'Waiting ${w['minutesPending']} minutes',
              'Reference ${w['reference']}',
            ],
            tags: [AdminTag(type, tone: Tone.quiet)],
            onTap: () => openRecord(c,
                title: '${w['displaySummary']}',
                subtitle: amount == null ? 'Waiting' : usd(amount),
                icon: Icons.payments_outlined,
                body: (p) => [
                      Facts(factsOf(w, skip: const {'id'})),
                      if (w['resolutionMessage'] != null) ...[
                        const SizedBox(height: 12),
                        PanelNote('${w['resolutionMessage']}'),
                      ],
                      if (decidable) ...[
                        const AdminSection('Decision'),
                        Wrap(spacing: 10, runSpacing: 10, children: [
                          bigAction('Approve', Icons.check, () async {
                            if (!await confirmStep(p,
                                    title:
                                        'Approve this ${type == 'DEPOSIT' ? 'deposit' : 'withdrawal'}${amount == null ? '' : ' of ${usd(amount)}'}?',
                                    message: type == 'DEPOSIT'
                                        ? 'The money is added to the wallet.'
                                        : 'The money is paid out of the wallet.',
                                    confirm: 'Approve') ||
                                !p.mounted ||
                                !c.mounted) {
                              return;
                            }
                            await finish(p, c, () async {
                              final id =
                                  Uri.encodeComponent(w['id'].toString());
                              if (type == 'DEPOSIT') {
                                await WalletRepository.postApproveDeposit(id);
                              } else {
                                await WalletRepository.postApproveWithdrawal(
                                    id);
                              }
                            }, reload, 'Approved');
                          }, primary: true),
                          bigAction('Reject', Icons.close, () async {
                            final v = await askForm(
                                p,
                                'Reject this ${type == 'DEPOSIT' ? 'deposit' : 'withdrawal'}',
                                [
                                  PanelField('Reason',
                                      hint: 'Shown to the person', lines: 3)
                                ],
                                confirm: 'Reject payment',
                                icon: Icons.close);
                            if (v == null || v[0].isEmpty || !p.mounted) return;
                            if (!c.mounted) return;
                            await finish(p, c, () async {
                              final id =
                                  Uri.encodeComponent(w['id'].toString());
                              if (type == 'DEPOSIT') {
                                await WalletRepository.postRejectDeposit(
                                    id, v[0]);
                              } else {
                                await WalletRepository.postRejectWithdrawal(
                                    id, v[0]);
                              }
                            }, reload, 'Rejected');
                          }, danger: true),
                        ]),
                      ],
                    ]),
          ));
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
              builder: (c) => bigAction(
                    'Record a payment to a creditor',
                    Icons.receipt_long_outlined,
                    () async {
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
                    primary: true,
                  )),
        ),
        item: (c, r, reload) => listGap(AdminCard(
          leading: const IconBadge(Icons.bar_chart_rounded),
          title: nice(r['name']),
          trailing: Text('${r['value']}',
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800, color: strong)),
        )),
      );

  Widget reports() => Loader(
        searchHint: 'Search reports',
        empty: 'No reports to look at',
        load: () async => await SocialRepository.getAdminReports() as List,
        item: (c, r, reload) {
          final isPost = r['targetType'].toString().toUpperCase() == 'POST';
          return listGap(AdminCard(
            leading: const IconBadge(Icons.flag_outlined, tone: Tone.warn),
            title: '${r['reason']}',
            subtitle: 'About a ${nice(r['targetType']).toLowerCase()}',
            lines: [if (r['createdAt'] != null) ago(r['createdAt'])],
            tags: [AdminTag('${r['targetType']}', tone: Tone.quiet)],
            onTap: () => openRecord(c,
                title: 'Report',
                subtitle: '${r['reason']}',
                icon: Icons.flag_outlined,
                body: (p) => [
                      Facts(factsOf(r)),
                      const AdminSection('What to do'),
                      Wrap(spacing: 10, runSpacing: 10, children: [
                        if (isPost)
                          bigAction('Take down the post', Icons.delete_outline,
                              () async {
                            if (!await confirmStep(p,
                                    title: 'Take down this post?',
                                    message:
                                        'The post is removed and the report is closed.',
                                    confirm: 'Take down post',
                                    danger: true) ||
                                !p.mounted ||
                                !c.mounted) {
                              return;
                            }
                            await finish(p, c, () async {
                              await SocialRepository.deleteAdminPostsById(
                                  r['targetId']);
                              await SocialRepository.deleteAdminReportsById(
                                  r['id']);
                            }, reload, 'Post taken down');
                          }, primary: true, danger: true),
                        bigAction('Dismiss the report', Icons.done_all, () async {
                          if (!await confirmStep(p,
                                  title: 'Dismiss this report?',
                                  message:
                                      'The report is closed and the content stays as it is.',
                                  confirm: 'Dismiss report') ||
                              !p.mounted ||
                              !c.mounted) {
                            return;
                          }
                          await finish(
                              p,
                              c,
                              () => SocialRepository.deleteAdminReportsById(
                                  r['id']),
                              reload,
                              'Dismissed');
                        }),
                      ]),
                    ]),
          ));
        },
      );

  Widget auditLog() => Loader(
        searchHint: 'Search the audit log',
        load: () async => await AdminRepository.getAdminAudit() as List,
        item: (c, a, reload) => listGap(AdminCard(
          leading: const IconBadge(Icons.history),
          title: _action(a['action']),
          subtitle: 'By ${a['actor']}',
          lines: ['On ${a['target']}', '${a['at']}'],
          onTap: () => openRecord(c,
              title: _action(a['action']),
              subtitle: 'Audit entry',
              icon: Icons.history,
              body: (p) => [Facts(factsOf(a))]),
        )),
      );

  @override
  Widget build(BuildContext context) {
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
    return PageFrame(
      inner: 12,
      child: DefaultTabController(
        length: tabs.length,
        child: Column(children: [
          ScrollTabs([for (final t in tabs) t.$1]),
          Expanded(child: TabBarView(children: [for (final t in tabs) t.$2])),
        ]),
      ),
    );
  }
}
