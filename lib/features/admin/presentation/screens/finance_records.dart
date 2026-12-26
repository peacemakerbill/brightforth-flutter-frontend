import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/live_refresh.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/finance_repository.dart';
import '../widgets/admin_cards.dart';
import 'finance_parts.dart';

typedef RecordCard = Widget Function(
    BuildContext context, Map<String, dynamic> row, VoidCallback reload);

/// A long list of records from the wallet, a page at a time, newest first, with the filters the wallet understands.
class RecordsTab extends StatefulWidget {
  const RecordsTab(
      {super.key,
      required this.load,
      required this.card,
      required this.empty,
      this.statuses = const {},
      this.providers = const {},
      this.types = const {},
      this.dates = true,
      this.person = false});
  final Future<Map<String, dynamic>> Function(
      Map<String, String?> filters, int page) load;
  final RecordCard card;
  final String empty;
  final Map<String, String> statuses;
  final Map<String, String> providers;
  final Map<String, String> types;
  final bool dates;
  final bool person;

  @override
  State<RecordsTab> createState() => _RecordsTabState();
}

class _RecordsTabState extends State<RecordsTab> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() async {
    // Only the first page: reading again must not throw away pages already loaded.
    if (busy || page > 0) return;
    final r = await widget.load(filters, 0);
    if (!mounted || busy || page > 0) return;
    setState(() {
      rows
        ..clear()
        ..addAll([
          for (final e in (r['content'] as List?) ?? const [])
            Map<String, dynamic>.from(e as Map)
        ]);
      final meta = (r['page'] as Map?) ?? const {};
      total = meta['totalElements'] == null
          ? rows.length
          : fnum(meta['totalElements']).toInt();
      failed = null;
    });
  }

  final List<Map<String, dynamic>> rows = [];
  int total = 0;
  int page = 0;
  int pages = 1;
  bool busy = true;
  Object? failed;
  String status = '';
  String provider = '';
  String type = '';
  String person = '';
  String find = '';
  DateTime? from;
  DateTime? to;

  @override
  void initState() {
    super.initState();
    fetch(true);
  }

  Map<String, String?> get filters => {
        'status': status,
        'provider': provider,
        'type': type,
        'userId': person,
        'fromDate': from == null ? null : isoDay(from!),
        'toDate': to == null ? null : isoDay(to!),
      };

  Future<void> fetch(bool fresh) async {
    if (fresh) page = 0;
    setState(() {
      busy = true;
      failed = null;
      if (fresh) rows.clear();
    });
    try {
      final r = await widget.load(filters, page);
      final got = [
        for (final e in (r['content'] as List?) ?? const [])
          Map<String, dynamic>.from(e as Map)
      ];
      final meta = (r['page'] as Map?) ?? const {};
      if (!mounted) return;
      setState(() {
        rows.addAll(got);
        total = meta['totalElements'] == null
            ? rows.length
            : fnum(meta['totalElements']).toInt();
        pages = meta['totalPages'] == null
            ? 1
            : fnum(meta['totalPages']).toInt();
        busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        failed = e;
        busy = false;
      });
    }
  }

  Widget _person() => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () async {
          final v = await ask(context, 'Records for one person', ['Person id']);
          if (v == null || !mounted) return;
          setState(() => person = v[0].trim());
          fetch(true);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: inkLine),
              borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Person: ',
                style: TextStyle(fontSize: 13.5, color: inkMuted)),
            Text(person.isEmpty ? 'Anyone' : person,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: strong)),
            const SizedBox(width: 8),
            person.isEmpty
                ? Icon(Icons.person_search_outlined,
                    size: 16, color: inkMuted)
                : InkWell(
                    onTap: () {
                      setState(() => person = '');
                      fetch(true);
                    },
                    child: Icon(Icons.close, size: 16, color: inkMuted)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final shown = find.isEmpty
        ? rows
        : [
            for (final r in rows)
              if (matchesSearch(r, find)) r
          ];
    return RefreshIndicator(
      onRefresh: () => fetch(true),
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (widget.statuses.isNotEmpty)
                AdminFilter<String>(
                    label: 'Status',
                    value: status,
                    options: {'': 'Any', ...widget.statuses},
                    onChanged: (v) {
                      setState(() => status = v);
                      fetch(true);
                    }),
              if (widget.providers.isNotEmpty)
                AdminFilter<String>(
                    label: 'Provider',
                    value: provider,
                    options: {'': 'Any', ...widget.providers},
                    onChanged: (v) {
                      setState(() => provider = v);
                      fetch(true);
                    }),
              if (widget.types.isNotEmpty)
                AdminFilter<String>(
                    label: 'Kind',
                    value: type,
                    options: {'': 'Any', ...widget.types},
                    onChanged: (v) {
                      setState(() => type = v);
                      fetch(true);
                    }),
              if (widget.dates) ...[
                DateBox(
                    label: 'From',
                    value: from,
                    onPick: (d) {
                      setState(() => from = d);
                      fetch(true);
                    },
                    onClear: () {
                      setState(() => from = null);
                      fetch(true);
                    }),
                DateBox(
                    label: 'To',
                    value: to,
                    onPick: (d) {
                      setState(() => to = d);
                      fetch(true);
                    },
                    onClear: () {
                      setState(() => to = null);
                      fetch(true);
                    }),
              ],
              if (widget.person) _person(),
            ]),
        const SizedBox(height: 12),
        if (rows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LiveSearch(
                hint: 'Search the records shown below',
                initial: find,
                delay: const Duration(milliseconds: 150),
                onQuery: (v) => setState(() => find = v)),
          ),
        if (failed != null)
          EmptyState(Api.message(failed!), icon: Icons.cloud_off_outlined),
        if (failed == null && !busy && rows.isEmpty) EmptyState(widget.empty),
        if (rows.isNotEmpty && shown.isEmpty)
          EmptyState('Nothing matches "$find"', icon: Icons.search_off),
        for (final r in shown) widget.card(context, r, () => fetch(true)),
        if (busy)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: BrandSpinner())),
        if (!busy && rows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(children: [
              Text('Showing ${rows.length} of $total',
                  style: TextStyle(fontSize: 13, color: inkMuted)),
              if (page + 1 < pages) ...[
                const SizedBox(height: 10),
                bigAction('Show more', Icons.expand_more, () {
                  page += 1;
                  fetch(false);
                }),
              ],
            ]),
          ),
      ]),
    );
  }
}

const _status = {'PENDING': 'Waiting', 'SUCCESS': 'Done', 'FAILED': 'Failed'};

const _providers = {
  'MPESA': 'M-Pesa',
  'STRIPE': 'Stripe',
  'PAYPAL': 'PayPal',
  'WALLET': 'Wallet',
  'FLUTTERWAVE': 'Flutterwave',
  'NOWPAYMENTS': 'NOWPayments',
};

Widget _tag(Object? status) =>
    AdminTag(nice(status), tone: toneOf(status));

String _byProvider(Map<String, dynamic> r) {
  final p = r['provider'];
  final c = r['channel'];
  final out = [
    if (p != null) providerName(p),
    if (c != null && '$c'.isNotEmpty) nice(c),
  ];
  return out.join(', ');
}

List<Widget> _facts(Map<String, dynamic> r, {Set<String> skip = const {}}) => [
      Facts(factsOf(r, skip: skip, format: money2)),
    ];

/// Everything that came into wallets.
Widget depositsTab() => RecordsTab(
      load: (f, p) =>
          FinanceRepository.getRecords('deposits', filters: f, page: p),
      empty: 'No money has come in yet',
      statuses: _status,
      providers: _providers,
      person: true,
      card: (c, r, reload) => listGap(AdminCard(
        leading: IconBadge(Icons.south_west,
            tone: r['status'] == 'FAILED' ? Tone.bad : null),
        title: cur(r['amount'], r['currency']),
        subtitle: _byProvider(r),
        lines: [stamp(r['createdAt'])],
        tags: [_tag(r['status'])],
        onTap: () => openRecord(c,
            title: 'Money in',
            subtitle: cur(r['amount'], r['currency']),
            icon: Icons.south_west,
            body: (p) => [
                  if ((r['failureReason'] ?? '').toString().isNotEmpty) ...[
                    const AdminSection('Why it failed'),
                    SelectableText('${r['failureReason']}',
                        style: const TextStyle(height: 1.5)),
                  ],
                  const AdminSection('Details'),
                  ..._facts(r, skip: const {'failureReason'}),
                ]),
      )),
    );

/// Everything that left wallets for a provider.
Widget withdrawalsTab() => RecordsTab(
      load: (f, p) =>
          FinanceRepository.getRecords('disbursements', filters: f, page: p),
      empty: 'No money has gone out yet',
      statuses: _status,
      providers: _providers,
      person: true,
      card: (c, r, reload) => listGap(AdminCard(
        leading: IconBadge(Icons.north_east,
            tone: r['status'] == 'FAILED' ? Tone.bad : null),
        title: cur(r['amount'], r['currency']),
        subtitle: [_byProvider(r), if (r['destination'] != null) 'to ${r['destination']}']
            .where((e) => e.isNotEmpty)
            .join(' '),
        lines: [stamp(r['createdAt'])],
        tags: [_tag(r['status'])],
        onTap: () => openRecord(c,
            title: 'Money out',
            subtitle: cur(r['amount'], r['currency']),
            icon: Icons.north_east,
            body: (p) => [
                  if ((r['failureReason'] ?? '').toString().isNotEmpty) ...[
                    const AdminSection('Why it failed'),
                    SelectableText('${r['failureReason']}',
                        style: const TextStyle(height: 1.5)),
                  ],
                  const AdminSection('Details'),
                  ..._facts(r, skip: const {'failureReason'}),
                ]),
      )),
    );

/// Wallet to wallet transfers.
Widget transfersTab() => RecordsTab(
      load: (f, p) =>
          FinanceRepository.getRecords('transfers', filters: f, page: p),
      empty: 'No transfers yet',
      dates: false,
      card: (c, r, reload) => listGap(AdminCard(
        leading: const IconBadge(Icons.swap_horiz),
        title: cur(r['amount'], r['currency']),
        subtitle:
            '${r['senderEmail'] ?? r['senderId'] ?? ''} to ${r['recipientEmail'] ?? r['recipientId'] ?? ''}',
        lines: [stamp(r['createdAt'])],
        tags: [_tag(r['status'])],
        onTap: () => openRecord(c,
            title: 'Transfer',
            subtitle: cur(r['amount'], r['currency']),
            icon: Icons.swap_horiz,
            body: (p) => [
                  if ((r['failureReason'] ?? '').toString().isNotEmpty) ...[
                    const AdminSection('Why it failed'),
                    SelectableText('${r['failureReason']}',
                        style: const TextStyle(height: 1.5)),
                  ],
                  const AdminSection('Details'),
                  ..._facts(r, skip: const {'failureReason'}),
                ]),
      )),
    );

/// Bills and services paid from wallets.
Widget billsTab() => RecordsTab(
      load: (f, p) =>
          FinanceRepository.getRecords('payments', filters: f, page: p),
      empty: 'No bill payments yet',
      dates: false,
      card: (c, r, reload) => listGap(AdminCard(
        leading: const IconBadge(Icons.receipt_long_outlined),
        title: cur(r['amount'], r['currency']),
        subtitle: [
          if (r['service'] != null) nice(r['service']),
          if ((r['description'] ?? '').toString().isNotEmpty)
            '${r['description']}'
        ].join('. '),
        lines: [stamp(r['createdAt'])],
        tags: [_tag(r['status'])],
        onTap: () => openRecord(c,
            title: 'Bill payment',
            subtitle: cur(r['amount'], r['currency']),
            icon: Icons.receipt_long_outlined,
            body: (p) => [
                  if ((r['failureReason'] ?? '').toString().isNotEmpty) ...[
                    const AdminSection('Why it failed'),
                    SelectableText('${r['failureReason']}',
                        style: const TextStyle(height: 1.5)),
                  ],
                  const AdminSection('Details'),
                  ..._facts(r, skip: const {'failureReason'}),
                ]),
      )),
    );

/// What the company earned in fees and what it paid out of its own balance.
Widget ledgerTab() => RecordsTab(
      load: (f, p) =>
          FinanceRepository.getRecords('ledger', filters: f, page: p),
      empty: 'The company ledger is empty',
      person: true,
      types: const {
        'COMMISSION_TRANSFER': 'Fee on transfers',
        'COMMISSION_DISBURSEMENT': 'Fee on withdrawals',
        'COMPANY_DISBURSEMENT': 'Paid by the company',
      },
      card: (c, r, reload) {
        final out = '${r['type']}' == 'COMPANY_DISBURSEMENT';
        return listGap(AdminCard(
          leading: IconBadge(out ? Icons.north_east : Icons.savings_outlined,
              tone: out ? Tone.warn : Tone.good),
          title: cur(r['amount'], r['currency']),
          subtitle: nice(r['type']),
          lines: [
            if ((r['description'] ?? '').toString().isNotEmpty)
              '${r['description']}',
            stamp(r['createdAt']),
          ],
          onTap: () => openRecord(c,
              title: nice(r['type']),
              subtitle: cur(r['amount'], r['currency']),
              icon: out ? Icons.north_east : Icons.savings_outlined,
              body: (p) => [Facts(factsOf(r, format: money2))]),
        ));
      },
    );

/// What was asked of M-Pesa, and a way to settle one that is still waiting.
Widget mpesaTab() => RecordsTab(
      load: (f, p) => FinanceRepository.getMpesaOperations(filters: f, page: p),
      empty: 'No M-Pesa operations yet',
      statuses: _status,
      types: const {
        'ACCOUNT_BALANCE': 'Balance check',
        'TRANSACTION_STATUS': 'Status check',
        'REVERSAL': 'Reversal',
        'B2C_POCHI': 'Pochi payout',
      },
      card: (c, r, reload) {
        final waiting = '${r['status']}' == 'PENDING';
        final reversal = '${r['type']}' == 'REVERSAL';
        return listGap(AdminCard(
          leading: IconBadge(Icons.phone_android_outlined,
              tone: waiting ? Tone.warn : null),
          title: nice(r['type']),
          subtitle: '${r['requestSummary'] ?? ''}',
          lines: [
            if ((r['resultDesc'] ?? '').toString().isNotEmpty)
              '${r['resultDesc']}',
            stamp(r['createdAt']),
          ],
          tags: [_tag(r['status'])],
          onTap: () => openRecord(c,
              title: nice(r['type']),
              subtitle: stamp(r['createdAt']),
              icon: Icons.phone_android_outlined,
              body: (p) => [
                    if (waiting) ...[
                      const AdminSection('This one is still waiting'),
                      Text(
                          reversal
                              ? 'Settle it by hand once you have checked with M-Pesa what happened to the money.'
                              : 'Close it once you have looked into it. Nothing moves in any wallet.',
                          style: TextStyle(height: 1.5, color: inkMuted)),
                      const SizedBox(height: 12),
                      Wrap(spacing: 10, runSpacing: 10, children: [
                        if (reversal) ...[
                          bigAction('Mark as completed', Icons.check, () async {
                            if (!await confirmStep(p,
                                    title: 'Mark this reversal as completed?',
                                    message:
                                        'The wallet is credited as if M-Pesa had answered. Do this only when M-Pesa confirms the money came back.',
                                    confirm: 'Mark as completed') ||
                                !p.mounted ||
                                !c.mounted) {
                              return;
                            }
                            await finish(p, c, () async {
                              await FinanceRepository.postCompleteReversal(
                                  r['id']);
                            }, reload, 'Reversal marked as completed');
                          }, primary: true),
                          bigAction('Reject it', Icons.close, () async {
                            final v = await ask(p, 'Reject this reversal',
                                ['Reason']);
                            if (v == null || !p.mounted || !c.mounted) return;
                            await finish(p, c, () async {
                              await FinanceRepository.postRejectReversal(
                                  r['id'], v[0]);
                            }, reload, 'Reversal rejected');
                          }, danger: true),
                        ] else
                          bigAction('Close it', Icons.done_all, () async {
                            final v = await ask(
                                p, 'Close this operation', ['Note']);
                            if (v == null || !p.mounted || !c.mounted) return;
                            await finish(p, c, () async {
                              await FinanceRepository.postCloseOperation(
                                  r['id'], v[0]);
                            }, reload, 'Operation closed');
                          }, primary: true),
                      ]),
                    ],
                    const AdminSection('Details'),
                    Facts(factsOf(r, skip: const {'resultData'})),
                  ]),
        ));
      },
    );

/// The rates used to turn other currencies into dollars, and a button to fetch them again.
class RatesTab extends StatefulWidget {
  const RatesTab({super.key});

  @override
  State<RatesTab> createState() => _RatesTabState();
}

class _RatesTabState extends State<RatesTab> {
  int stamped = 0;

  @override
  Widget build(BuildContext context) => Loader(
        key: ValueKey(stamped),
        load: () => FinanceRepository.getRates(),
        empty: 'No exchange rates are saved yet',
        searchHint: 'Search currencies',
        header: (reload) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: bigAction('Fetch the latest rates', Icons.sync, () async {
              if (!await confirmStep(context,
                  title: 'Fetch the latest rates?',
                  message:
                      'New rates are saved now and used for every conversion from here on.',
                  confirm: 'Fetch rates')) {
                return;
              }
              if (!context.mounted) return;
              await attempt(context, () async {
                final got = await FinanceRepository.postFetchRates('USD');
                if (!mounted) return;
                toast(context, '${got.length} rates saved');
                setState(() => stamped += 1);
              });
            }, primary: true),
          ),
        ),
        item: (c, r, reload) => listGap(AdminCard(
          leading: currencyFlag('${r['quoteCurrency']}'),
          title: '${r['baseCurrency']} to ${r['quoteCurrency']}',
          subtitle: '1 ${r['baseCurrency']} is ${r['rate']} ${r['quoteCurrency']}',
          lines: [
            currencyName('${r['quoteCurrency']}'),
            if (r['updatedAt'] != null) 'Updated ${stamp(r['updatedAt'])}'
          ],
        )),
      );
}
