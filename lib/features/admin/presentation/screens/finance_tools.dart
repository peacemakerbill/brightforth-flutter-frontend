import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../account/presentation/screens/protect.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';
import 'staff.dart';

String _when(dynamic at) {
  final t = DateTime.tryParse('$at')?.toLocal();
  return t == null ? '' : t.toString().split('.').first;
}

/// What finance staff should look at first.
class AlertsTab extends StatelessWidget {
  const AlertsTab({super.key});

  @override
  Widget build(BuildContext context) => Loader(
        load: () => WalletRepository.getAlerts(),
        empty: 'Nothing needs attention',
        item: (c, a, reload) => Card(
          child: ListTile(
            leading: Icon(
                a['severity'] == 'WARNING'
                    ? Icons.warning_amber_outlined
                    : Icons.info_outline,
                color: a['severity'] == 'WARNING' ? accent : inkMuted),
            title: Text('${a['title']}'),
            subtitle: Text('${a['detail']}'),
          ),
        ),
      );
}

/// Find a wallet, freeze it, or ask for its balance to be changed.
class WalletsTab extends StatefulWidget {
  const WalletsTab({super.key});

  @override
  State<WalletsTab> createState() => _WalletsTabState();
}

class _WalletsTabState extends State<WalletsTab> {
  final search = TextEditingController();
  String query = '';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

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
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: search,
            decoration: const InputDecoration(
                labelText: 'Find a wallet by email or user id',
                suffixIcon: Icon(Icons.search)),
            onSubmitted: (v) => setState(() => query = v.trim()),
          ),
        ),
        Expanded(
          child: query.length < 3
              ? const EmptyState(
                  'Type at least 3 letters of an email, then press enter',
                  icon: Icons.search)
              : Loader(
                  key: ValueKey(query),
                  load: () => WalletRepository.searchWallets(query),
                  empty: 'No wallet matches',
                  item: (c, w, reload) {
                    final frozen = w['frozen'] == true || w['isFrozen'] == true;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ListTile(
                                title: Text('${w['accountNumber']}'),
                                subtitle: SelectableText([
                                  'Balance ${usd((w['balance'] as num?) ?? 0)}',
                                  'User id ${w['userId']}',
                                  if (frozen) 'Frozen',
                                ].join('\n')),
                              ),
                              Wrap(spacing: 8, children: [
                                TextButton(
                                    onPressed: () => _adjust(w, 'CREDIT'),
                                    child: const Text('Add money')),
                                TextButton(
                                    onPressed: () => _adjust(w, 'DEBIT'),
                                    child: const Text('Take money')),
                                TextButton(
                                  child: Text(frozen ? 'Unfreeze' : 'Freeze'),
                                  onPressed: () async {
                                    if (!await sure(
                                            c,
                                            frozen
                                                ? 'Unfreeze this wallet?'
                                                : 'Freeze this wallet? Money cannot move in or out.') ||
                                        !c.mounted) {
                                      return;
                                    }
                                    await attempt(c, () async {
                                      await WalletRepository.putWalletFrozen(
                                          w['userId'], !frozen);
                                      reload();
                                    });
                                  },
                                ),
                              ]),
                            ]),
                      ),
                    );
                  },
                ),
        ),
      ]);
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
          child: Wrap(spacing: 8, children: [
            for (final s in const [('PENDING', 'Waiting'), ('ALL', 'Recent')])
              ChoiceChip(
                label: Text(s.$2),
                selected: status == s.$1,
                onSelected: (_) => setState(() => status = s.$1),
              ),
          ]),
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
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          title: Text(
                              '${add ? 'Add' : 'Take'} ${usd((r['amount'] as num?) ?? 0)} ${add ? 'to' : 'from'} ${r['accountNumber']}'),
                          subtitle: SelectableText([
                            '${r['reason']}',
                            'Asked by ${r['requestedBy']}, ${_when(r['createdAt'])}',
                            if (!waiting)
                              '${r['status']}${r['decidedBy'] == null ? '' : ' by ${r['decidedBy']}'}',
                            if (r['decisionNote'] != null)
                              '${r['decisionNote']}',
                          ].join('\n')),
                        ),
                        if (waiting)
                          Wrap(spacing: 8, children: [
                            FilledButton(
                              child: const Text('Approve'),
                              onPressed: () async {
                                if (!await sure(c,
                                        'Apply this change to the balance?') ||
                                    !c.mounted) {
                                  return;
                                }
                                await attempt(c, () async {
                                  await confirmed(c, () async {
                                    await WalletRepository
                                        .postAdjustmentApproval(r['id']);
                                  });
                                  if (c.mounted) {
                                    toast(c, 'The balance was changed');
                                  }
                                  reload();
                                });
                              },
                            ),
                            TextButton(
                              child: const Text('Reject'),
                              onPressed: () async {
                                final v = await ask(c, 'Reject', ['Reason']);
                                if (v == null || v[0].isEmpty || !c.mounted) {
                                  return;
                                }
                                await attempt(c, () async {
                                  await WalletRepository
                                      .postAdjustmentRejection(r['id'], v[0]);
                                  reload();
                                });
                              },
                            ),
                          ]),
                      ]),
                ),
              );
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
          return Card(
            child: ListTile(
              title: Text('${s['provider']}'),
              subtitle: SelectableText([
                if (!checked) 'Never checked',
                if (checked && _balances(s['balances']).isNotEmpty)
                  _balances(s['balances']),
                if (s['message'] != null) '${s['message']}',
                if (s['lastUpdated'] != null)
                  'Checked ${_when(s['lastUpdated'])}',
              ].join('\n')),
              trailing: TextButton(
                child: const Text('Check now'),
                onPressed: () => attempt(c, () async {
                  final r = await WalletRepository.getGatewayBalance(
                      '${s['provider']}');
                  if (c.mounted) {
                    toast(c, '${r['message'] ?? 'Checked'}');
                  }
                  reload();
                }),
              ),
            ),
          );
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
          child: Wrap(spacing: 8, children: [
            for (final d in const [
              (1, '24 hours'),
              (7, '7 days'),
              (30, '30 days')
            ])
              ChoiceChip(
                label: Text(d.$2),
                selected: days == d.$1,
                onSelected: (_) => setState(() => days = d.$1),
              ),
          ]),
        ),
        Expanded(
          child: Loader(
            key: ValueKey(days),
            load: () => WalletRepository.getProviderStats(days),
            empty: 'Nothing started in this period',
            header: (reload) => const LedgerCheckCard(),
            item: (c, r, reload) => Card(
              child: ListTile(
                title: Text(
                    '${r['provider']} ${r['kind'] == 'DEPOSIT' ? 'deposits' : 'withdrawals'}'),
                subtitle: SelectableText([
                  '${r['total']} started. ${r['success']} succeeded, ${r['failed']} failed, ${r['pending']} still pending.',
                  if (r['successRate'] != null)
                    'Success rate ${r['successRate']}% of those that finished',
                  if (r['oldestPendingMinutes'] != null)
                    'Oldest pending: ${r['oldestPendingMinutes']} minutes',
                  if (r['commonFailure'] != null)
                    'Most common failure: ${r['commonFailure']}',
                ].join('\n')),
              ),
            ),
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
