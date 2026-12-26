import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../account/presentation/screens/protect.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';
import '../../data/repositories/finance_repository.dart';
import '../widgets/admin_cards.dart';
import '../widgets/people_cards.dart';
import 'finance_parts.dart';

String _when(dynamic at) {
  final t = DateTime.tryParse('$at')?.toLocal();
  return t == null ? '' : t.toString().split('.').first;
}

String? _dollars(String key, Object? v) =>
    const {'balance', 'amount'}.contains(key) && v is num ? usd(v) : null;

/// What finance staff should look at first.
class AlertsTab extends StatelessWidget {
  const AlertsTab({super.key});

  @override
  Widget build(BuildContext context) => Loader(
        load: () => WalletRepository.getAlerts(),
        empty: 'Nothing needs attention',
        item: (c, a, reload) {
          final warning = a['severity'] == 'WARNING';
          return listGap(AdminCard(
            leading: IconBadge(
                warning ? Icons.warning_amber_outlined : Icons.info_outline,
                tone: warning ? Tone.warn : null),
            title: '${a['title']}',
            subtitle: '${a['detail']}',
            tags: [if (a['severity'] != null) AdminTag('${a['severity']}')],
            onTap: () => openRecord(c,
                title: '${a['title']}',
                subtitle: 'Alert',
                icon: warning ? Icons.warning_amber_outlined : Icons.info_outline,
                body: (p) => [
                      SelectableText('${a['detail']}',
                          style: const TextStyle(height: 1.5)),
                      const AdminSection('Details'),
                      Facts(factsOf(a,
                          skip: const {'title', 'detail'},
                          format: _dollars)),
                    ]),
          ));
        },
      );
}

/// Find a wallet, freeze it, or ask for its balance to be changed.
class WalletsTab extends StatefulWidget {
  const WalletsTab({super.key});

  @override
  State<WalletsTab> createState() => _WalletsTabState();
}

class _WalletsTabState extends State<WalletsTab> {
  Future<void> _adjust(Map<String, dynamic> w, String kind) async {
    final add = kind == 'CREDIT';
    final v = await ask(
        context,
        add
            ? 'Add to ${w['accountNumber']}'
            : 'Take from ${w['accountNumber']}',
        ['Amount in USD', 'Reason, read by the person who approves it']);
    if (v == null || !mounted) {
      return;
    }
    await attempt(context, () async {
      await WalletRepository.postAdjustmentRequest({
        'email': w['accountNumber'],
        'type': kind,
        'amount': v[0],
        'reason': v[1],
      });
      if (mounted) {
        toast(context, 'Requested. A different staff member has to approve it');
      }
    });
  }

  @override
  Widget build(BuildContext context) => Loader(
                  load: walletsWithPeople,
                  searchHint: 'Find a wallet by name, username, email or user id',
                  empty: 'There are no wallets yet',
                  item: (c, w, reload) {
                    final frozen = w['frozen'] == true || w['isFrozen'] == true;
                    return listGap(AdminCard(
                      leading: ownerFace(w, radius: 27),
                      title: ownerName(w),
                      subtitle: 'Balance ${usd((w['balance'] as num?) ?? 0)}',
                      lines: ownerLines(w),
                      tags: [if (frozen) const AdminTag('Frozen')],
                      onTap: () => openRecord(c,
                          title: '${w['accountNumber']}',
                          subtitle: 'Wallet',
                          icon: Icons.account_balance_wallet_outlined,
                          body: (p) => [
                                PersonHeader(
                                    userId: w['userId'],
                                    email: '${w['accountNumber']}'),
                                Facts(factsOf(w,
                                    skip: profileKeys, format: _dollars)),
                                const AdminSection('What you can do'),
                                Wrap(spacing: 10, runSpacing: 10, children: [
                                  bigAction('Add money', Icons.add, () async {
                                    Navigator.pop(p);
                                    await _adjust(w, 'CREDIT');
                                  }, primary: true),
                                  bigAction('Take money', Icons.remove,
                                      () async {
                                    Navigator.pop(p);
                                    await _adjust(w, 'DEBIT');
                                  }),
                                  bigAction('Check pending payments',
                                      Icons.sync, () async {
                                    await finish(
                                        p,
                                        c,
                                        () => FinanceRepository
                                            .postRunReconciliation(
                                                userId: '${w['userId']}'),
                                        reload,
                                        'Pending payments of this wallet were checked');
                                  }),
                                  bigAction(
                                      frozen ? 'Unfreeze' : 'Freeze',
                                      frozen ? Icons.lock_open : Icons.lock,
                                      () async {
                                    if (!await confirmStep(p,
                                            title: frozen
                                                ? 'Unfreeze this wallet?'
                                                : 'Freeze this wallet?',
                                            message: frozen
                                                ? 'Money can move in and out again.'
                                                : 'Money cannot move in or out until it is unfrozen.',
                                            confirm: frozen ? 'Unfreeze' : 'Freeze',
                                            danger: !frozen) ||
                                        !p.mounted ||
                                        !c.mounted) {
                                      return;
                                    }
                                    await finish(
                                        p,
                                        c,
                                        () => WalletRepository.putWalletFrozen(
                                            w['userId'], !frozen),
                                        reload,
                                        frozen ? 'Unfrozen' : 'Frozen');
                                  }, danger: !frozen),
                                ]),
                                const SizedBox(height: 10),
                                Text(
                                    'Adding or taking money is a request. A different staff member has to approve it.',
                                    style: TextStyle(
                                        fontSize: 13, color: inkMuted)),
                              ]),
                    ));
                  },
                );
}

/// Balance changes that a second person has to approve.
class AdjustmentsTab extends StatefulWidget {
  const AdjustmentsTab({super.key});

  @override
  State<AdjustmentsTab> createState() => _AdjustmentsTabState();
}

class _AdjustmentsTabState extends State<AdjustmentsTab> {
  String status = 'PENDING';

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: AdminSegments<String>(
            value: status,
            options: const {'PENDING': 'Waiting', 'ALL': 'Recent'},
            onChanged: (v) => setState(() => status = v),
          ),
        ),
        Expanded(
          child: Loader(
            key: ValueKey(status),
            load: () => WalletRepository.getAdjustmentRequests(status),
            empty: status == 'PENDING'
                ? 'No adjustment is waiting for approval'
                : 'No adjustments yet',
            item: (c, r, reload) {
              final add = r['type'] == 'CREDIT';
              final waiting = r['status'] == 'PENDING';
              final title =
                  '${add ? 'Add' : 'Take'} ${usd((r['amount'] as num?) ?? 0)} ${add ? 'to' : 'from'} ${r['accountNumber']}';
              return listGap(AdminCard(
                leading: IconBadge(add ? Icons.add : Icons.remove,
                    tone: toneOf(r['status'])),
                title: title,
                subtitle: '${r['reason'] ?? ''}',
                lines: ['Asked by ${r['requestedBy']}, ${_when(r['createdAt'])}'],
                tags: [AdminTag('${r['status']}')],
                onTap: () => openRecord(c,
                    title: title,
                    subtitle: 'Balance change',
                    icon: add ? Icons.add : Icons.remove,
                    body: (p) => [
                          Facts(factsOf(r, skip: const {'id'}, format: _dollars)),
                          if (waiting) ...[
                            const AdminSection('Decision'),
                            Wrap(spacing: 10, runSpacing: 10, children: [
                              bigAction('Approve', Icons.check, () async {
                                if (!await confirmStep(p,
                                        title: 'Apply this change to the balance?',
                                        message:
                                            'The wallet balance changes as soon as you confirm.',
                                        confirm: 'Apply change') ||
                                    !p.mounted ||
                                    !c.mounted) {
                                  return;
                                }
                                await finish(
                                    p,
                                    c,
                                    () => confirmed(c, () async {
                                          await WalletRepository
                                              .postAdjustmentApproval(r['id']);
                                        }),
                                    reload,
                                    'The balance was changed');
                              }, primary: true),
                              bigAction('Reject', Icons.close, () async {
                                final v = await askForm(
                                    p,
                                    'Reject this change',
                                    [
                                      PanelField('Reason',
                                          hint: 'Kept with the request', lines: 3)
                                    ],
                                    confirm: 'Reject change',
                                    icon: Icons.close);
                                if (v == null ||
                                    v[0].isEmpty ||
                                    !p.mounted ||
                                    !c.mounted) {
                                  return;
                                }
                                await finish(
                                    p,
                                    c,
                                    () => WalletRepository
                                        .postAdjustmentRejection(r['id'], v[0]),
                                    reload,
                                    'Rejected');
                              }, danger: true),
                            ]),
                          ],
                        ]),
              ));
            },
          ),
        ),
      ]);
}

/// What each payment provider holds for the company.
class ProvidersTab extends StatelessWidget {
  const ProvidersTab({super.key});

  static const providers = [
    'MPESA',
    'STRIPE',
    'PAYPAL',
    'FLUTTERWAVE',
    'NOWPAYMENTS'
  ];

  static String _balances(dynamic list) {
    final rows = <String>[];
    for (final b in (list as List?) ?? []) {
      final amounts = Map<String, dynamic>.from((b['amounts'] as Map?) ?? {});
      rows.add(
          '${b['currency']}: ${amounts.entries.map((e) => '${e.key} ${e.value}').join(', ')}');
    }
    return rows.join('\n');
  }

  @override
  Widget build(BuildContext context) => Loader(
        header: (reload) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: inkLine),
                borderRadius: BorderRadius.circular(10)),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Our own balance with each payment provider is checked automatically every hour and saved here. M-Pesa answers a minute or so after it is asked.',
                      style: TextStyle(
                          fontSize: 14, height: 1.45, color: inkMuted)),
                  const SizedBox(height: 12),
                  bigAction('Check all now', Icons.refresh, () async {
                    await attempt(context, () async {
                      await WalletRepository.getAllGatewayBalances();
                      if (context.mounted) {
                        toast(context,
                            'Asked every provider. M-Pesa answers shortly');
                      }
                      reload();
                    });
                  }, primary: true),
                ]),
          ),
        ),
        load: () async {
          final saved = {
            for (final s in await WalletRepository.getGatewayBalances())
              '${s['provider']}': s
          };
          return [
            for (final p in providers)
              saved[p] ?? {'provider': p, 'status': 'NOT_CHECKED'}
          ];
        },
        item: (c, s, reload) {
          final checked = s['status'] != 'NOT_CHECKED';
          final balances = checked ? _balances(s['balances']) : '';
          return listGap(AdminCard(
            leading: IconBadge(Icons.account_balance_outlined,
                tone: toneOf(s['status'])),
            title: providerName(s['provider']),
            subtitle: checked
                ? (balances.isEmpty ? '${s['message'] ?? 'Checked'}' : balances)
                : 'Never checked',
            lines: [
              if (s['lastUpdated'] != null)
                'Checked ${_when(s['lastUpdated'])}',
            ],
            tags: [AdminTag('${s['status']}')],
            onTap: () => openRecord(c,
                title: providerName(s['provider']),
                subtitle: 'Payment provider',
                icon: Icons.account_balance_outlined,
                body: (p) => [
                      if (!checked)
                        const PanelNote(
                            'This provider has never been checked. Check it to see what it holds for the company.'),
                      if (balances.isNotEmpty) ...[
                        const AdminSection('Balances'),
                        SelectableText(balances,
                            style: const TextStyle(height: 1.6)),
                      ],
                      if (s['message'] != null) ...[
                        const AdminSection('Last message'),
                        SelectableText('${s['message']}'),
                      ],
                      if (s['lastUpdated'] != null) ...[
                        const AdminSection('Checked'),
                        Text(_when(s['lastUpdated'])),
                      ],
                      const SizedBox(height: 16),
                      bigAction('Check now', Icons.refresh, () async {
                        try {
                          final r = await WalletRepository.getGatewayBalance(
                              '${s['provider']}');
                          if (p.mounted) Navigator.pop(p);
                          if (c.mounted) toast(c, '${r['message'] ?? 'Checked'}');
                          reload();
                        } catch (e) {
                          if (p.mounted) toast(p, Api.message(e));
                        }
                      }, primary: true),
                    ]),
          ));
        },
      );
}

/// How the providers have been doing, and whether every balance is explained by its transactions.
class PlatformTab extends StatefulWidget {
  const PlatformTab({super.key});

  @override
  State<PlatformTab> createState() => _PlatformTabState();
}

class _PlatformTabState extends State<PlatformTab> {
  int days = 7;

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: AdminSegments<int>(
            value: days,
            options: const {1: '24 hours', 7: '7 days', 30: '30 days'},
            onChanged: (v) => setState(() => days = v),
          ),
        ),
        Expanded(
          child: Loader(
            key: ValueKey(days),
            load: () => WalletRepository.getProviderStats(days),
            empty: 'Nothing started in this period',
            header: (reload) => const LedgerCheckCard(),
            item: (c, r, reload) {
              final title =
                  '${providerName(r['provider'])} ${r['kind'] == 'DEPOSIT' ? 'deposits' : 'withdrawals'}';
              final rate = r['successRate'];
              return listGap(AdminCard(
                leading: IconBadge(
                    r['kind'] == 'DEPOSIT' ? Icons.south_west : Icons.north_east),
                title: title,
                subtitle:
                    '${r['total']} started. ${r['success']} succeeded, ${r['failed']} failed, ${r['pending']} pending.',
                tags: [
                  if (rate != null)
                    AdminTag('$rate% success',
                        tone: (rate is num && rate >= 90)
                            ? Tone.good
                            : Tone.warn),
                ],
                onTap: () => openRecord(c,
                    title: title,
                    subtitle: 'Last $days ${days == 1 ? 'day' : 'days'}',
                    icon: Icons.insights_outlined,
                    body: (p) => [
                          Facts(factsOf(r)),
                        ]),
              ));
            },
          ),
        ),
      ]);
}

/// The result of the ledger check, with a button to run it again.
class LedgerCheckCard extends StatefulWidget {
  const LedgerCheckCard({super.key});

  @override
  State<LedgerCheckCard> createState() => _LedgerCheckCardState();
}

class _LedgerCheckCardState extends State<LedgerCheckCard> {
  Map<String, dynamic>? result;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  Future<void> _loadLast() async {
    try {
      final r = await WalletRepository.getLedgerCheck();
      if (mounted) {
        setState(() => result = r);
      }
    } catch (_) {
      // The last result is only shown when there is one.
    }
  }

  Future<void> _run() async {
    setState(() => busy = true);
    try {
      final r = await WalletRepository.postLedgerCheckRun();
      if (mounted) {
        setState(() => result = r);
      }
    } catch (e) {
      if (mounted) {
        toast(context, Api.message(e));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = result;
    final items = (r?['items'] as List?) ?? [];
    final String summary;
    if (r == null) {
      summary = 'Not run since the service started. It also runs every night.';
    } else {
      final bad = ((r['mismatches'] as num?) ?? 0).toInt();
      final negative = ((r['negative'] as num?) ?? 0).toInt();
      summary = [
        '${r['wallets']} wallets and ${r['transactions']} transactions checked ${_when(r['checkedAt'])}.',
        bad == 0
            ? 'Every balance matches its transactions.'
            : '$bad do not match.',
        if (negative > 0) '$negative negative.',
      ].join(' ');
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Ledger check',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(summary),
          for (final i in items)
            Text(
                '${i['accountNumber']}: balance ${usd(i['balance'] as num)}, transactions ${usd(i['transactions'] as num)}, difference ${usd(i['difference'] as num)}'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: busy ? null : _run,
            child: Text(busy ? 'Checking' : 'Run the check now'),
          ),
        ]),
      ),
    );
  }
}
