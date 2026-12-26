import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';
import '../../data/repositories/finance_repository.dart';
import '../widgets/admin_cards.dart';
import '../widgets/people_cards.dart';
import 'admin.dart';
import 'finance_drill.dart';
import 'finance_parts.dart';
import 'finance_reconcile.dart';
import 'finance_records.dart';
import 'finance_settings.dart';
import 'finance_tools.dart';

/// Everything money related for staff in one place. The wallet service decides what each role may do.
class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key});

  static const names = [
    'Overview',
    'Approvals',
    'Reconciliation',
    'Alerts',
    'Money in',
    'Money out',
    'Transfers',
    'Bill payments',
    'Company ledger',
    'M-Pesa',
    'Wallets',
    'Balance changes',
    'Campaign money',
    'Gateways',
    'Exchange rates',
    'Settings',
  ];

  Widget body(String name) {
    const admin = AdminScreen();
    switch (name) {
      case 'Overview':
        return FinanceOverview(onGo: (context, tab) {
          final i = names.indexOf(tab);
          if (i >= 0) DefaultTabController.of(context).animateTo(i);
        });
      case 'Approvals':
        return admin.payments();
      case 'Reconciliation':
        return const FinanceParts(parts: {
          'Runs': ReconcileTab(),
          'Unmatched': UnmatchedTab(),
          'Name checks': NameChecksTab(),
        });
      case 'Alerts':
        return const AlertsTab();
      case 'Money in':
        return depositsTab();
      case 'Money out':
        return withdrawalsTab();
      case 'Transfers':
        return transfersTab();
      case 'Bill payments':
        return billsTab();
      case 'Company ledger':
        return ledgerTab();
      case 'M-Pesa':
        return mpesaTab();
      case 'Wallets':
        return const WalletsTab();
      case 'Balance changes':
        return const AdjustmentsTab();
      case 'Campaign money':
        return FinanceParts(parts: {
          'Milestones': admin.milestones(),
          'Refunds': admin.refunds(),
          'Stuck payments': admin.stuckPayments(),
          'Totals and creditors': const TotalsTab(),
        });
      case 'Gateways':
        return const FinanceParts(parts: {
          'Balances': ProvidersTab(),
          'Success rates': PlatformTab(),
        });
      case 'Exchange rates':
        return const RatesTab();
      default:
        return const FinanceSettings();
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        inner: 12,
        child: DefaultTabController(
          length: names.length,
          child: Column(children: [
            const ScrollTabs(names),
            Expanded(
                child: TabBarView(children: [for (final n in names) body(n)])),
          ]),
        ),
      );
}

/// Two to four related views behind a row of choices, so one tab does not grow too long.
class FinanceParts extends StatefulWidget {
  const FinanceParts({super.key, required this.parts});
  final Map<String, Widget> parts;

  @override
  State<FinanceParts> createState() => _FinancePartsState();
}

class _FinancePartsState extends State<FinanceParts> {
  late String shown = widget.parts.keys.first;

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: AdminSegments<String>(
            value: shown,
            options: {for (final k in widget.parts.keys) k: k},
            onChanged: (v) => setState(() => shown = v),
          ),
        ),
        Expanded(
            child: KeyedSubtree(
                key: ValueKey(shown), child: widget.parts[shown]!)),
      ]);
}

Future<T> _soft<T>(Future<T> work, T fallback) async {
  try {
    return await work;
  } catch (_) {
    return fallback;
  }
}

const _blank = <String, dynamic>{};

/// How much money there is, where it is, and what came and went over the last week.
class FinanceOverview extends StatefulWidget {
  const FinanceOverview({super.key, required this.onGo});
  final void Function(BuildContext context, String tab) onGo;

  @override
  State<FinanceOverview> createState() => _FinanceOverviewState();
}

class _FinanceOverviewState extends State<FinanceOverview> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() => load(quiet: true);

  Map<String, dynamic>? balances;
  List<Map<String, dynamic>> week = [];
  List<DateTime> days = [];
  List<dynamic> pending = [];
  List<dynamic> alerts = [];
  List<Map<String, dynamic>> owners = [];
  Object? failed;
  bool busy = true;
  DateTime? loadedAt;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        busy = true;
        failed = null;
      });
    }
    try {
      final now = DateTime.now();
      final span = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
      final overview = FinanceRepository.getBalances();
      final reports = [
        for (final d in span)
          _soft<Map<String, dynamic>>(
              FinanceRepository.getDaily(isoDay(d)), _blank)
      ];
      final waiting = _soft<List<dynamic>>(WalletRepository.getPending(), []);
      final warned = _soft<List<dynamic>>(WalletRepository.getAlerts(), []);
      final b = await overview;
      final w = await Future.wait(reports);
      final p = await waiting;
      final a = await warned;
      if (!mounted) return;
      setState(() {
        balances = b;
        week = w;
        days = span;
        pending = p;
        alerts = a;
        loadedAt = DateTime.now();
        busy = false;
      });
      // Faces come after the figures, so a slow lookup never holds the money back.
      final found = await _soft<List<Map<String, dynamic>>>(
          walletsWithPeople(), []);
      if (mounted) setState(() => owners = found);
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        failed = e;
        busy = false;
      });
    }
  }

  void day(BuildContext c, int i) {
    final r = week[i];
    final day = isoDay(days[i]);
    openRecord(c,
        title: 'Report for $day',
        subtitle: 'Everything that happened that day',
        icon: Icons.bar_chart_rounded,
        body: (p) => [
              if (r.isEmpty)
                Text('This day could not be loaded.',
                    style: TextStyle(color: inkMuted))
              else ...[
                Facts(factsOf(r, skip: const {'date'}, format: money2)),
                const AdminSection('Money in, by provider'),
                ShareBars(numbers(r['depositAmountByProvider']),
                    format: (v) => cur(v)),
                const AdminSection('Money out, by provider'),
                ShareBars(numbers(r['disbursementAmountByProvider']),
                    format: (v) => cur(v)),
                const AdminSection('Bill payments, by service'),
                ShareBars(numbers(r['paymentAmountByService']),
                    format: (v) => cur(v)),
                const AdminSection('Deposits, by result'),
                ShareBars(numbers(r['depositCountByStatus'])),
                const AdminSection('Withdrawals, by result'),
                ShareBars(numbers(r['disbursementCountByStatus'])),
              ],
            ]);
  }

  /// The seven days as a list, each opening its report.
  void weekByDay(BuildContext c) {
    openRecord(c,
        title: 'The last 7 days',
        subtitle: 'Choose a day for its full report',
        icon: Icons.date_range,
        body: (p) => [
              for (var i = week.length - 1; i >= 0; i--)
                listGap(AdminCard(
                  title: isoDay(days[i]),
                  subtitle:
                      'In ${cur(week[i]['totalDepositAmount'])}, out ${cur(week[i]['totalDisbursementAmount'])}',
                  lines: [
                    '${plural(fnum(week[i]['depositCount']), 'deposit')}, ${plural(fnum(week[i]['disbursementCount']), 'withdrawal')}, ${plural(fnum(week[i]['transferCount']), 'transfer')}',
                    'Fees ${cur(week[i]['totalCommissionRevenue'])}',
                  ],
                  onTap: () => day(p, i),
                )),
            ]);
  }

  Widget legend(Color color, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 6),
            Text(text, style: TextStyle(fontSize: 12.5, color: inkMuted)),
          ]);

  @override
  Widget build(BuildContext context) {
    final b = balances;
    if (b == null) {
      if (busy) return const Center(child: BrandSpinner());
      return ListView(padding: const EdgeInsets.all(12), children: [
        EmptyState(Api.message(failed ?? 'Could not load the figures'),
            icon: Icons.cloud_off_outlined),
        Center(child: bigAction('Try again', Icons.refresh, load)),
      ]);
    }
    final today = week.isEmpty ? _blank : week.last;
    final ins = [for (final r in week) fnum(r['totalDepositAmount'])];
    final outs = [for (final r in week) fnum(r['totalDisbursementAmount'])];
    final weekIn = ins.fold<num>(0, (a, e) => a + e);
    final weekOut = outs.fold<num>(0, (a, e) => a + e);
    final warnings =
        alerts.where((a) => a is Map && a['severity'] == 'WARNING').length;
    final warned = warnings > 0;
    final frozen = fnum(b['frozenWalletCount']);
    final top = <String, num>{
      for (final e in (b['topWalletsByBalance'] as List?) ?? const [])
        '${(e as Map)['accountNumber']}': fnum(e['balance'])
    };
    void go(String tab) => widget.onGo(context, tab);
    final fees = [
      for (var i = 0; i < week.length; i++)
        (days[i], fnum(week[i]['totalCommissionRevenue']))
    ];
    final weekFees = fees.fold<num>(0, (a, e) => a + e.$2);
    final highest = top.values.fold<num>(0, (a, e) => e > a ? e : a);
    final oldest = pending.fold<num>(0, (a, e) {
      final m = fnum((e as Map)['minutesPending']);
      return m > a ? m : a;
    });
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        AdminGrid(minWidth: 230, children: [
          Kpi('Held in wallets', cur(b['totalPlatformBalance']),
              note: plural(fnum(b['totalWalletCount']), 'wallet'),
              onTap: () => openWallets(context,
                  title: 'Held in wallets',
                  subtitle: 'All customer money on the platform',
                  keep: (w) => true,
                  go: go)),
          Kpi('In active wallets', cur(b['activeBalance']),
              note: plural(fnum(b['activeWalletCount']), 'wallet'),
              onTap: () => openWallets(context,
                  title: 'In active wallets',
                  subtitle: 'Money that can move',
                  keep: (w) => w['frozen'] != true && w['isFrozen'] != true,
                  go: go)),
          Kpi('In frozen wallets', cur(b['frozenBalance']),
              tone: frozen > 0 ? Tone.warn : null,
              note: '${frozen.toInt()} frozen',
              onTap: () => openWallets(context,
                  title: 'In frozen wallets',
                  subtitle: 'Money that cannot move until the wallet is unfrozen',
                  keep: (w) => w['frozen'] == true || w['isFrozen'] == true,
                  go: go)),
          Kpi('Average wallet', cur(b['averageBalance']),
              note: 'Highest ${cur(highest)}',
              onTap: () => openSpread(context, go)),
          Kpi('Fees earned, all time', cur(b['totalCommissionRevenueAllTime']),
              tone: Tone.good,
              note: '${cur(weekFees)} in the last 7 days',
              onTap: () => openFees(
                  context, b['totalCommissionRevenueAllTime'], fees, go)),
          Kpi('Waiting for approval', '${pending.length}',
              tone: pending.isEmpty ? null : Tone.warn,
              note: pending.isEmpty
                  ? 'Nothing is waiting'
                  : 'Oldest has waited ${plural(oldest, 'minute')}',
              onTap: () => openWaiting(context, pending, go)),
          Kpi('Alerts', '${alerts.length}',
              tone: warned ? Tone.warn : null,
              note: alerts.isEmpty
                  ? 'Nothing needs attention'
                  : '${plural(warnings, 'warning')}, ${plural(alerts.length - warnings, 'note')}',
              onTap: () => openAlerts(context, alerts, go)),
          Kpi('Net this week', cur(weekIn - weekOut),
              note: 'In ${cur(weekIn)}, out ${cur(weekOut)}',
              onTap: () => weekByDay(context)),
        ]),
        const SizedBox(height: 12),
        AdminGrid(minWidth: 380, children: [
          FigureBox(
              'Today',
              Lines([
                (
                  'Money in',
                  '${cur(today['totalDepositAmount'])}, ${today['depositCount'] ?? 0} deposits'
                ),
                (
                  'Money out',
                  '${cur(today['totalDisbursementAmount'])}, ${today['disbursementCount'] ?? 0} withdrawals'
                ),
                (
                  'Transfers',
                  '${cur(today['totalTransferAmount'])}, ${today['transferCount'] ?? 0} transfers'
                ),
                (
                  'Bill payments',
                  '${cur(today['totalPaymentAmount'])}, ${today['paymentCount'] ?? 0} payments'
                ),
                ('Fees earned', cur(today['totalCommissionRevenue'])),
              ], onTap: (i) => openToday(context, i, today, go))),
          FigureBox(
              'The last 7 days',
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 16, runSpacing: 6, children: [
                  legend(toneColor(Tone.good), 'Money in ${cur(weekIn)}'),
                  legend(accent, 'Money out ${cur(weekOut)}'),
                ]),
                const SizedBox(height: 8),
                DayBars(days: [
                  for (var i = 0; i < week.length; i++) (days[i], ins[i], outs[i])
                ], onTap: (i) => day(context, i)),
                Text('Tap a day for its full report.',
                    style: TextStyle(fontSize: 12.5, color: inkMuted)),
              ]),
              action: TextButton(
                  onPressed: () => weekByDay(context),
                  child: const Text('Day by day'))),
          FigureBox(
              'Wallets with a linked account',
              ShareBars(numbers({
                'Stripe': b['walletsWithStripeCustomer'],
                'Stripe payouts': b['walletsWithStripeConnectedAccount'],
                'PayPal': b['walletsWithPaypalLinked'],
                'M-Pesa': b['walletsWithMpesaPhoneLinked'],
                'Flutterwave': b['walletsWithFlutterwaveLinked'],
              }),
                  format: (v) => '${v.toInt()}',
                  onTap: (name) => openWallets(context,
                      title: 'Linked to $name',
                      subtitle: 'Wallets that have linked this account',
                      keep: (w) =>
                          ((w['linkedAccounts'] as List?) ?? const [])
                              .contains(name),
                      go: go))),
          FigureBox(
              'The biggest wallets',
              TopWallets(
                  balances: top,
                  wallets: owners,
                  format: (v) => cur(v),
                  onTap: (email) {
                    final found = owners
                        .where((w) => '${w['accountNumber']}' == email)
                        .toList();
                    if (found.isNotEmpty) {
                      openWallet(context, found.first, go);
                      return;
                    }
                    openWallets(context,
                        title: email,
                        subtitle: 'Open the wallet for its details',
                        keep: (w) => '${w['accountNumber']}' == email,
                        go: go);
                  })),
        ]),
        if (loadedAt != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text('Figures as of ${stamp(loadedAt!.toIso8601String())}. Pull down to refresh.',
                style: TextStyle(fontSize: 12.5, color: inkMuted)),
          ),
      ]),
    );
  }
}

/// The wallet's running totals, and a way to record a payment made to a debt campaign's creditor.
class TotalsTab extends StatefulWidget {
  const TotalsTab({super.key});

  @override
  State<TotalsTab> createState() => _TotalsTabState();
}

class _TotalsTabState extends State<TotalsTab> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() => load(quiet: true);

  Map<String, dynamic> totals = {};
  Object? failed;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        busy = true;
        failed = null;
      });
    }
    try {
      final r = await FinanceRepository.getSummary();
      if (!mounted) return;
      setState(() {
        totals = r;
        busy = false;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        failed = e;
        busy = false;
      });
    }
  }

  Future<void> record() async {
    final v = await ask(context, 'Paid to a creditor', [
      'Campaign id',
      'Your reference for this payment',
      'Amount in USD'
    ]);
    if (v == null || !mounted) return;
    final ok = await confirmStep(context,
        title: 'Record this payment?',
        message:
            'It counts ${usd(double.tryParse(v[2]) ?? 0)} as paid to the creditor of campaign ${v[0]}. Do this only after the money has really been sent.',
        confirm: 'Record payment');
    if (!ok || !mounted) return;
    await attempt(context, () async {
      final r = await WalletRepository.postCreditorPayout(
          Uri.encodeComponent(v[0]),
          {'reference': v[1], 'amount': cents(v[2])});
      if (!mounted) return;
      toast(context, '${money(r['remaining'] as num)} is still owed');
      await load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final figures = <Widget>[];
    final groups = <Widget>[];
    for (final e in totals.entries) {
      final v = e.value;
      final isMoney = money2(e.key, 1) != null;
      if (v is Map) {
        groups.add(FigureBox(nice(e.key),
            ShareBars(numbers(v), format: isMoney ? (x) => cur(x) : null)));
      } else if (v is num) {
        figures.add(Kpi(nice(e.key), isMoney ? cur(v) : '$v'));
      }
    }
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Align(
          alignment: Alignment.centerLeft,
          child: bigAction('Record a payment to a creditor',
              Icons.receipt_long_outlined, record,
              primary: true),
        ),
        const SizedBox(height: 14),
        if (busy && totals.isEmpty) const Center(child: BrandSpinner()),
        if (failed != null)
          EmptyState(Api.message(failed!), icon: Icons.cloud_off_outlined),
        if (figures.isNotEmpty) AdminGrid(minWidth: 230, children: figures),
        if (groups.isNotEmpty) ...[
          const SizedBox(height: 12),
          AdminGrid(minWidth: 380, children: groups),
        ],
      ]),
    );
  }
}
