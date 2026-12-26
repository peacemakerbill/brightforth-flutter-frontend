import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/people.dart' show avatar;
import '../../data/repositories/finance_repository.dart';
import '../widgets/admin_cards.dart';
import '../widgets/people_cards.dart';
import 'finance_parts.dart';

/// The panels that open from the figures on the finance overview.

typedef Go = void Function(String tab);

const _shownAtMost = 50;

String plural(num n, String one, [String? many]) =>
    '${n.toInt()} ${n == 1 ? one : many ?? '${one}s'}';

Widget _note(String text) =>
    Text(text, style: TextStyle(fontSize: 13, height: 1.45, color: inkMuted));

/// A button that closes the panel and moves to another finance tab.
Widget _open(BuildContext panel, String tab, Go go) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Align(
        alignment: Alignment.centerLeft,
        child: bigAction('Open $tab', Icons.arrow_forward, () {
          Navigator.pop(panel);
          go(tab);
        }, primary: true),
      ),
    );

/// Waits for something inside a panel, showing the spinner or what went wrong.
class _Wait<T> extends StatefulWidget {
  const _Wait({required this.load, required this.show, this.small = false});

  /// Takes the room of a picture while waiting, not of a whole panel.
  final bool small;
  final Future<T> Function() load;
  final Widget Function(T value) show;

  @override
  State<_Wait<T>> createState() => _WaitState<T>();
}

class _WaitState<T> extends State<_Wait<T>> {
  late final Future<T> work = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: work,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            if (widget.small) return const SizedBox(width: 44, height: 44);
            return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: BrandSpinner()));
          }
          if (s.hasError) return _note(Api.message(s.error!));
          return widget.show(s.data as T);
        },
      );
}

bool _frozen(Map w) => w['frozen'] == true || w['isFrozen'] == true;

num _balance(Map w) => fnum(w['balance']);

/// One wallet and what is linked to it.
void openWallet(BuildContext context, Map<String, dynamic> w, Go go) {
  final linked = [for (final l in (w['linkedAccounts'] as List?) ?? const []) '$l'];
  openRecord(context,
      title: '${w['accountNumber']}',
      subtitle: 'Wallet',
      icon: Icons.account_balance_wallet_outlined,
      body: (p) => [
            PersonHeader(userId: w['userId'], email: '${w['accountNumber']}'),
            Facts([
              ('Balance', cur(w['balance'])),
              ('State', _frozen(w) ? 'Frozen' : 'Active'),
              ('Shows amounts in', '${w['preferredCurrency'] ?? 'USD'}'),
              ('Linked', linked.isEmpty ? 'Nothing yet' : linked.join(', ')),
              if (w['mpesaPhoneNumber'] != null)
                ('M-Pesa number', '+${w['mpesaPhoneNumber']}'),
              if (w['paypalEmail'] != null) ('PayPal email', '${w['paypalEmail']}'),
              ('User id', '${w['userId']}'),
            ]),
            const SizedBox(height: 10),
            _note('Freezing and balance changes are done in Wallets.'),
            _open(p, 'Wallets', go),
          ]);
}

class _WalletRows extends StatelessWidget {
  const _WalletRows(this.wallets, this.go);
  final List<Map<String, dynamic>> wallets;
  final Go go;

  @override
  Widget build(BuildContext context) {
    if (wallets.isEmpty) return _note('No wallet fits here.');
    final rows = [...wallets]..sort((a, b) => _balance(b).compareTo(_balance(a)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final w in rows.take(_shownAtMost))
        listGap(AdminCard(
          leading: ownerFace(w),
          title: ownerName(w),
          subtitle: 'Balance ${cur(w['balance'])}',
          lines: ownerLines(w),
          tags: [
            if (_frozen(w)) const AdminTag('Frozen', tone: Tone.bad),
            for (final l in (w['linkedAccounts'] as List?) ?? const [])
              AdminTag('$l', tone: Tone.quiet),
          ],
          onTap: () => openWallet(context, w, go),
        )),
      if (rows.length > _shownAtMost)
        _note('Showing the $_shownAtMost biggest of ${rows.length}.'),
    ]);
  }
}

/// The wallets that [keep] lets through, with their total.
void openWallets(BuildContext context,
    {required String title,
    required String subtitle,
    required bool Function(Map<String, dynamic> wallet) keep,
    required Go go}) {
  openRecord(context,
      title: title,
      subtitle: subtitle,
      icon: Icons.account_balance_wallet_outlined,
      body: (p) => [
            _Wait<List<Map<String, dynamic>>>(
                load: walletsWithPeople,
                show: (all) {
                  final some = all.where(keep).toList();
                  final total = some.fold<num>(0, (a, w) => a + _balance(w));
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Facts([
                          ('Wallets', '${some.length} of ${all.length}'),
                          ('Together they hold', cur(total)),
                        ]),
                        const AdminSection('Wallets'),
                        _WalletRows(some, go),
                      ]);
                }),
            _open(p, 'Wallets', go),
          ]);
}

/// The middle, the ends and the spread of the balances.
void openSpread(BuildContext context, Go go) {
  openRecord(context,
      title: 'How balances are spread',
      subtitle: 'Every wallet, by what it holds',
      icon: Icons.stacked_bar_chart,
      body: (p) => [
            _Wait<List<Map<String, dynamic>>>(
                load: walletsWithPeople,
                show: (all) {
                  if (all.isEmpty) return _note('There are no wallets yet.');
                  final v = [for (final w in all) _balance(w)]..sort();
                  final total = v.fold<num>(0, (a, e) => a + e);
                  final half = v.length ~/ 2;
                  final median =
                      v.length.isOdd ? v[half] : (v[half - 1] + v[half]) / 2;
                  int count(bool Function(num b) f) => v.where(f).length;
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Facts([
                          ('Average', cur(total / v.length)),
                          ('Middle balance', cur(median)),
                          ('Highest', cur(v.last)),
                          ('Lowest', cur(v.first)),
                          ('With money', '${count((b) => b > 0)}'),
                          ('Empty', '${count((b) => b <= 0)}'),
                        ]),
                        const AdminSection('Wallets by balance'),
                        ShareBars({
                          'Empty': count((b) => b <= 0),
                          'Under USD 10': count((b) => b > 0 && b < 10),
                          'USD 10 to 100': count((b) => b >= 10 && b < 100),
                          'USD 100 to 1000': count((b) => b >= 100 && b < 1000),
                          'From USD 1000': count((b) => b >= 1000),
                        }, format: (n) => '${n.toInt()}', keepOrder: true),
                      ]);
                }),
            _open(p, 'Wallets', go),
          ]);
}

/// What the company has earned: this week by day, and every total kept since the start.
void openFees(BuildContext context, Object? allTime,
    List<(DateTime, num)> week, Go go) {
  openRecord(context,
      title: 'Fees earned',
      subtitle: 'Commission the company has kept',
      icon: Icons.savings_outlined,
      body: (p) => [
            Facts([
              ('All time', cur(allTime)),
              ('Last 7 days', cur(week.fold<num>(0, (a, e) => a + e.$2))),
              ('Today', cur(week.isEmpty ? 0 : week.last.$2)),
            ]),
            const AdminSection('By day'),
            ShareBars({for (final d in week) isoDay(d.$1): d.$2},
                format: (v) => cur(v), keepOrder: true),
            const AdminSection('All time totals'),
            _Wait<Map<String, dynamic>>(
                load: FinanceRepository.getSummary,
                show: (totals) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Facts(factsOf(totals, format: money2)),
                          for (final e in totals.entries)
                            if (e.value is Map) ...[
                              AdminSection(nice(e.key)),
                              ShareBars(numbers(e.value),
                                  format: money2(e.key, 1) == null
                                      ? null
                                      : (v) => cur(v)),
                            ],
                        ])),
            _open(p, 'Company ledger', go),
          ]);
}

/// The payments waiting for a person to decide.
void openWaiting(BuildContext context, List<dynamic> pending, Go go) {
  openRecord(context,
      title: 'Waiting for approval',
      subtitle: plural(pending.length, 'payment'),
      icon: Icons.hourglass_top,
      body: (p) => [
            if (pending.isEmpty)
              _note('Nothing is waiting. Payments that cannot settle on their own show up here.')
            else
              for (final r in pending.whereType<Map>().take(_shownAtMost))
                listGap(AdminCard(
                  onTap: () => _openPayment(context, r),
                  leading: _Face(r['userId']),
                  title: '${r['displaySummary'] ?? r['entityType']}',
                  subtitle:
                      '${providerName(r['provider'] ?? 'WALLET')}, waiting ${plural(fnum(r['minutesPending']), 'minute')}',
                  lines: [
                    stamp(r['createdAt']),
                    '${r['resolutionMessage'] ?? ''}',
                  ],
                )),
            _open(p, 'Approvals', go),
          ]);
}

/// A waiting payment with the person it belongs to.
void _openPayment(BuildContext context, Map r) {
  openRecord(context,
      title: '${r['displaySummary'] ?? r['entityType']}',
      subtitle: 'Waiting payment',
      icon: Icons.hourglass_top,
      body: (p) => [
            PersonHeader(userId: r['userId']),
            Facts(factsOf(Map<String, dynamic>.from(r),
                skip: const {'displaySummary', 'actionCode', 'resolvableViaApi'},
                format: money2)),
            const SizedBox(height: 10),
            _note('Decide it in Approvals.'),
          ]);
}

/// The picture of one person, looked up by id.
class _Face extends StatelessWidget {
  const _Face(this.userId);
  final Object? userId;

  @override
  Widget build(BuildContext context) => _Wait<Map<String, Map<String, dynamic>>>(
      load: () => peopleFor([userId]),
      small: true,
      show: (found) {
        final p = found['$userId'] ?? const {};
        return avatar('${p['name'] ?? ''}', url: p['avatarUrl']);
      });
}

/// What needs attention, spelled out.
void openAlerts(BuildContext context, List<dynamic> alerts, Go go) {
  openRecord(context,
      title: 'Alerts',
      subtitle: plural(alerts.length, 'alert'),
      icon: Icons.notifications_outlined,
      body: (p) => [
            if (alerts.isEmpty) _note('Nothing needs attention.'),
            for (final a in alerts.take(_shownAtMost))
              listGap(AdminCard(
                leading: IconBadge(
                    (a as Map)['severity'] == 'WARNING'
                        ? Icons.warning_amber_outlined
                        : Icons.info_outline,
                    tone: a['severity'] == 'WARNING' ? Tone.warn : null),
                title: '${a['title']}',
                subtitle: '${a['detail']}',
              )),
            _open(p, 'Alerts', go),
          ]);
}

/// One line of today's figures, broken down.
void openToday(BuildContext context, int line, Map<String, dynamic> today,
    Go go) {
  const titles = [
    'Money in today',
    'Money out today',
    'Transfers today',
    'Bill payments today',
    'Fees earned today',
  ];
  const tabs = [
    'Money in',
    'Money out',
    'Transfers',
    'Bill payments',
    'Company ledger',
  ];
  const keys = [
    ('totalDepositAmount', 'depositCount'),
    ('totalDisbursementAmount', 'disbursementCount'),
    ('totalTransferAmount', 'transferCount'),
    ('totalPaymentAmount', 'paymentCount'),
    ('totalCommissionRevenue', ''),
  ];
  final amount = fnum(today[keys[line].$1]);
  final count = fnum(today[keys[line].$2]);
  List<Widget> split(String title, String key, {bool money = true}) => [
        AdminSection(title),
        ShareBars(numbers(today[key]),
            format: money ? (v) => cur(v) : (v) => '${v.toInt()}'),
      ];
  openRecord(context,
      title: titles[line],
      subtitle: isoDay(DateTime.now()),
      icon: Icons.today,
      body: (p) => [
            Facts([
              ('Amount', cur(amount)),
              if (keys[line].$2.isNotEmpty) ('How many', '${count.toInt()}'),
              if (keys[line].$2.isNotEmpty && count > 0)
                ('Average', cur(amount / count)),
            ]),
            if (line == 0) ...[
              ...split('By provider', 'depositAmountByProvider'),
              ...split('By result', 'depositCountByStatus', money: false),
            ],
            if (line == 1) ...[
              ...split('By provider', 'disbursementAmountByProvider'),
              ...split('By result', 'disbursementCountByStatus', money: false),
            ],
            if (line == 3) ...split('By service', 'paymentAmountByService'),
            _open(p, tabs[line], go),
          ]);
}
