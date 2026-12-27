// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/pay_logo.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/wallet_repository.dart';

const _kinds = {
  'All': '',
  'Deposits': 'DEPOSIT',
  'Withdrawals': 'DISBURSEMENT,WITHDRAWAL',
  'Transfers': 'TRANSFER',
  'Payments': 'PAYMENT',
  'Refunds': 'REFUND',
};

const _statuses = {
  'Any status': '',
  'Completed': 'COMPLETED',
  'Pending': 'PENDING',
  'Failed': 'FAILED',
};

const _periods = {
  'Any time': 0,
  '7 days': 7,
  '30 days': 30,
  '90 days': 90,
};

String _two(int n) => n.toString().padLeft(2, '0');

String _day(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String _when(Object? at) {
  final d = DateTime.tryParse('$at')?.toLocal();
  if (d == null) return '';
  return '${_day(d)} ${_two(d.hour)}:${_two(d.minute)}';
}

String _signed(Object? amount) {
  final a = (amount as num?) ?? 0;
  return '${a < 0 ? '-' : '+'}${usd(a.abs())}';
}

String _kindName(Object? type) => switch ('$type') {
      'DEPOSIT' => 'Deposit',
      'DISBURSEMENT' => 'Withdrawal',
      'WITHDRAWAL' => 'Withdrawal',
      'TRANSFER' => 'Transfer',
      'PAYMENT' => 'Payment',
      'REFUND' => 'Refund',
      final other => other,
    };

/// Rows kept in their order and split where the day changes.
List<(String, List<Map<String, dynamic>>)> _byDay(List<Map<String, dynamic>> rows) {
  final out = <(String, List<Map<String, dynamic>>)>[];
  final today = _day(DateTime.now());
  final yesterday = _day(DateTime.now().subtract(const Duration(days: 1)));
  for (final e in rows) {
    final at = DateTime.tryParse('${e['createdAt']}')?.toLocal();
    final d = at == null ? '' : _day(at);
    final label = d == today ? 'Today' : (d == yesterday ? 'Yesterday' : (d.isEmpty ? 'Earlier' : d));
    if (out.isEmpty || out.last.$1 != label) out.add((label, []));
    out.last.$2.add(e);
  }
  return out;
}

/// The receipt of one row, as plain text that can be pasted anywhere.
String _receipt(Map<String, dynamic> e) {
  final lines = <String>[
    'Brightforth receipt',
    'Transaction: ${e['id']}',
    'Type: ${_kindName(e['type'])}',
    'Status: ${e['status']}',
    'Amount: ${_signed(e['amount'])}',
    'Date: ${_when(e['createdAt'])}',
    if ('${e['description'] ?? ''}'.isNotEmpty) 'Details: ${e['description']}',
    if ('${e['reference'] ?? ''}'.isNotEmpty) 'Reference: ${e['reference']}',
    if ('${e['providerReference'] ?? ''}'.isNotEmpty)
      'Provider reference: ${e['providerReference']}',
    if (e['balanceAfter'] != null)
      'Balance after: ${usd(e['balanceAfter'] as num)}',
  ];
  return lines.join('\n');
}

/// What a row was, told from its description: "Deposit via STRIPE" reads "Deposit with Stripe".
({String title, String? provider, String? to}) _described(Map<String, dynamic> e) {
  final text = '${e['description'] ?? ''}'.trim();
  final m = RegExp(r'^(Deposit|Disbursement|Withdrawal) via ([A-Za-z_]+)(?: to (.+))?$').firstMatch(text);
  if (m == null) return (title: text.isEmpty ? _kindName(e['type']) : text, provider: null, to: null);
  final code = m.group(2)!.toUpperCase();
  final name = switch (code) {
    'MPESA' => 'M-Pesa',
    'STRIPE' => 'Stripe',
    'PAYPAL' => 'PayPal',
    'FLUTTERWAVE' => 'Flutterwave',
    'NOWPAYMENTS' => 'NOWPayments',
    _ => m.group(2)!,
  };
  final deposit = m.group(1) == 'Deposit';
  var to = m.group(3);
  // Stripe's account ids mean nothing to the person who owns the account.
  if (to != null && to.startsWith('acct_')) to = 'your bank account';
  if (to != null && to.startsWith('MPS-')) to = to.substring(4);
  return (title: deposit ? 'Deposit with $name' : 'Withdrawal to $name', provider: code, to: to);
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.e, {required this.onTap});
  final Map<String, dynamic> e;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final said = _described(e);
    final amount = (e['amount'] as num?) ?? 0;
    final incoming = amount >= 0;
    final status = '${e['status'] ?? ''}'.toUpperCase();
    final done = status == 'COMPLETED';
    final failed = status == 'FAILED';
    final at = DateTime.tryParse('${e['createdAt']}')?.toLocal();
    final line = [
      if (at != null) '${_two(at.hour)}:${_two(at.minute)}',
      if (said.to != null) 'to ${said.to}',
    ].join(', ');
    final tone = failed ? const Color(0xFFC53030) : const Color(0xFFB7791F);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          if (said.provider != null)
            PayBadge(said.provider, incoming: incoming)
          else
            SizedBox(
              width: 52,
              child: CircleAvatar(
                  radius: 20,
                  backgroundColor: tint,
                  child: Icon(incoming ? Icons.south_west : Icons.north_east, size: 18, color: strong)),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(said.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: strong)),
              const SizedBox(height: 2),
              Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: inkMuted)),
              if (!done && status.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                  child: Text('${status[0]}${status.substring(1).toLowerCase()}',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: tone)),
                ),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_signed(e['amount']),
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    decoration: failed ? TextDecoration.lineThrough : null,
                    color: failed ? inkMuted : (incoming ? const Color(0xFF1B8F5A) : strong))),
            if (e['balanceAfter'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('Balance ${usd(e['balanceAfter'] as num)}',
                    style: TextStyle(fontSize: 12, color: inkMuted)),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// Every movement on the wallet, newest first, with filters, a search box, a receipt for each row and statements.
class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});
  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 15);

  @override
  Future<void> liveReload() async {
    if (loading || page > 0) return;
    final mine = _req;
    final text = search.text.trim();
    final r = await WalletRepository.getHistoryPage({
      'page': '0',
      'size': '30',
      if (kind.isNotEmpty) 'type': kind,
      if (status.isNotEmpty) 'status': status,
      if (text.isNotEmpty) 'q': text,
      if (days > 0) 'from': _day(DateTime.now().subtract(Duration(days: days))),
    });
    if (!mounted || mine != _req) return;
    setState(() {
      rows
        ..clear()
        ..addAll([
          for (final x in (r['items'] as List?) ?? const [])
            if (x is Map) Map<String, dynamic>.from(x),
        ]);
      more = r['hasMore'] == true;
      problem = null;
    });
  }

  final search = TextEditingController();
  final List<Map<String, dynamic>> rows = [];
  String kind = '';
  String status = '';
  int days = 0;
  int page = 0;
  bool more = false;
  bool loading = true;
  int _req = 0;
  String? problem;

  @override
  void initState() {
    super.initState();
    load(reset: true);
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load({bool reset = false}) async {
    final mine = ++_req;
    setState(() {
      if (reset) {
        page = 0;
        rows.clear();
      }
      loading = true;
      problem = null;
    });
    try {
      final text = search.text.trim();
      final r = await WalletRepository.getHistoryPage({
        'page': '$page',
        'size': '30',
        if (kind.isNotEmpty) 'type': kind,
        if (status.isNotEmpty) 'status': status,
        if (text.isNotEmpty) 'q': text,
        if (days > 0)
          'from': _day(DateTime.now().subtract(Duration(days: days))),
      });
      if (!mounted || mine != _req) return;
      setState(() {
        rows.addAll([
          for (final x in (r['items'] as List?) ?? const [])
            if (x is Map) Map<String, dynamic>.from(x),
        ]);
        more = r['hasMore'] == true;
        loading = false;
      });
    } catch (e) {
      if (mounted && mine == _req) {
        setState(() {
          problem = Api.message(e);
          loading = false;
        });
      }
    }
  }

  Future<void> _show(Map<String, dynamic> e) async {
    final text = _receipt(e);
    await showPanel<void>(context,
        title: 'Receipt',
        icon: Icons.receipt_long_outlined,
        builder: (c) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: tint, borderRadius: BorderRadius.circular(16)),
                child: SelectableText(text,
                    style:
                        TextStyle(fontSize: 14.5, height: 1.5, color: strong)),
              ),
              SizedBox(height: 16),
              PanelActions(
                  onConfirm: () async {
                    await Clipboard.setData(ClipboardData(text: text));
                    if (c.mounted) Navigator.pop(c);
                    if (mounted) toast(context, 'Receipt copied');
                  },
                  confirm: 'Copy receipt',
                  cancel: 'Close'),
            ]));
  }

  /// A statement for a month or a year: what came in, what went out, the exact balances, and the rows as a CSV.
  Future<void> _statement() async {
    final now = DateTime.now();
    final choice = await pickOne<String>(
        context,
        'Statement for',
        const [
          PickOption<String>('month', 'This month'),
          PickOption<String>('last', 'Last month'),
          PickOption<String>('quarter', 'The last 3 months'),
          PickOption<String>('year', 'This year'),
        ],
        subtitle:
            'The statement lists what came in and went out, and can be copied as a CSV.',
        icon: Icons.summarize_outlined);
    if (choice == null || !mounted) return;
    final (from, to) = switch (choice) {
      'last' => (
          DateTime(now.year, now.month - 1, 1),
          DateTime(now.year, now.month, 0)
        ),
      'quarter' => (now.subtract(const Duration(days: 90)), now),
      'year' => (DateTime(now.year, 1, 1), now),
      _ => (DateTime(now.year, now.month, 1), now),
    };
    await attempt(context, () async {
      final s = await WalletRepository.getStatementExport(_day(from), _day(to));
      final st = Map<String, dynamic>.from(s['statement'] as Map);
      final csv = '${s['csv']}';
      if (!mounted) return;
      await showPanel<void>(context,
          title: '${_day(from)} to ${_day(to)}',
          icon: Icons.summarize_outlined,
          builder: (c) =>
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _line('Opening balance', usd(st['openingBalance'] as num)),
                _line('Money in', usd(st['totalCredits'] as num)),
                _line('Money out', usd(st['totalDebits'] as num)),
                _line('Closing balance', usd(st['closingBalance'] as num)),
                _line('Rows', '${st['count']}'),
                SizedBox(height: 16),
                PanelActions(
                    onConfirm: () async {
                      await Clipboard.setData(ClipboardData(text: csv));
                      if (c.mounted) Navigator.pop(c);
                      if (mounted) {
                        toast(context,
                            'Copied. Paste it into a spreadsheet or a file named ${s['filename']}');
                      }
                    },
                    confirm: 'Copy as CSV',
                    cancel: 'Close'),
              ]));
    });
  }

  static Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(label), Text(value)]),
      );

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => load(reset: true),
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          Expanded(
            child: LiveSearch(
                controller: search,
                hint: 'Search by note, reference or amount',
                onQuery: (_) => load(reset: true)),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
              onPressed: _statement,
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Statement')),
        ]),
        const SizedBox(height: 10),
        FilterBar(
          onClear: kind.isEmpty && status.isEmpty && days == 0
              ? null
              : () {
                  kind = '';
                  status = '';
                  days = 0;
                  load(reset: true);
                },
          children: [
            FilterPill<String>(
              label: 'Type',
              icon: Icons.swap_vert,
              value: kind,
              options: {for (final e in _kinds.entries) e.value: e.key},
              onChanged: (v) {
                kind = v;
                load(reset: true);
              },
            ),
            FilterPill<String>(
              label: 'Status',
              value: status,
              options: {for (final e in _statuses.entries) e.value: e.key},
              onChanged: (v) {
                status = v;
                load(reset: true);
              },
            ),
            FilterPill<int>(
              label: 'Period',
              icon: Icons.event_outlined,
              value: days,
              options: {for (final e in _periods.entries) e.value: e.key},
              onChanged: (v) {
                days = v;
                load(reset: true);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (problem != null)
          EmptyState(problem!, icon: Icons.cloud_off_outlined),
        if (!loading && problem == null && rows.isEmpty)
          const EmptyState('Nothing matches these filters'),
        for (final group in _byDay(rows)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text(group.$1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: inkMuted)),
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: inkLine)),
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: [
                for (var i = 0; i < group.$2.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, indent: 78, color: inkLine),
                  _HistoryRow(group.$2[i], onTap: () => _show(group.$2[i])),
                ],
              ]),
            ),
          ),
        ],
        if (loading)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: BrandSpinner())),
        if (!loading && more)
          TextButton(
              onPressed: () {
                page++;
                load();
              },
              child: const Text('Show older')),
      ]),
    );
  }
}
