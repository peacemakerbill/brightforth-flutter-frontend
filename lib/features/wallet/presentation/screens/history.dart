// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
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
        for (final e in rows)
          ListTile(
            title: Text(
                '${e['description'] ?? ''}'.isEmpty
                    ? _kindName(e['type'])
                    : '${e['description']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            subtitle: Text(
                '${_when(e['createdAt'])}  ${_kindName(e['type'])}  ${e['status']}'
                '${e['balanceAfter'] == null ? '' : '\nBalance after ${usd(e['balanceAfter'] as num)}'}'),
            isThreeLine: e['balanceAfter'] != null,
            trailing: Text(_signed(e['amount']),
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: ((e['amount'] as num?) ?? 0) < 0 ? strong : accent)),
            onTap: () => _show(e),
          ),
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
