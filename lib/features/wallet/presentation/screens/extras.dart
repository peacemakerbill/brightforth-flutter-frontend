// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../account/presentation/screens/protect.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/people.dart';
import '../../data/repositories/wallet_repository.dart';
import 'people_picker.dart';

String _two(int n) => n.toString().padLeft(2, '0');

String _stamp(Object? at) {
  final d = DateTime.tryParse('$at')?.toLocal();
  if (d == null) return '';
  return '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
}

double _amount(String text) => double.tryParse(text.replaceAll(',', '')) ?? 0;

String _money(Object? v) => usd((v as num?) ?? 0);

/// The link a person can send to ask for a payment. It opens a page that tells the payer how to pay.
String requestLink(String code) => '$walletUrl/pay/request.html?c=$code';

Future<String?> _choose(
        BuildContext context, String title, Map<String, String> options) =>
    pickOne<String>(context, title, [
      for (final e in options.entries) PickOption<String>(e.key, e.value),
    ]);

Future<bool> _sure(BuildContext context, String title, String text,
        {String yes = 'Confirm'}) =>
    confirmPanel(context,
        title: title,
        message: text,
        confirm: yes,
        danger: yes.startsWith('Remove') || yes.startsWith('Delete'));

/// What the three sheets share: a title, a line of help, a progress bar, the last message and the way to run a change.
abstract class _SheetState<T extends StatefulWidget> extends State<T>
    with LiveRefresh {
  @override
  Future<void> liveReload() async {
    if (!busy) await reload();
  }

  bool loading = true;
  bool busy = false;
  String? problem;
  String? notice;

  /// Reads the list from the server into the sheet's own fields.
  Future<void> load();

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    try {
      await load();
      if (mounted) {
        setState(() {
          problem = null;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          problem = Api.message(e);
          loading = false;
        });
      }
    }
  }

  /// Runs one change, shows what it said inside the sheet, then reloads the list.
  Future<void> run(Future<String> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    String said;
    try {
      said = await action();
    } catch (e) {
      said = Api.message(e);
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      notice = said.isEmpty ? null : said;
    });
    await reload();
  }

  Widget frame(String title, String intro, List<Widget> children) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(title, style: text.titleMedium),
            const SizedBox(height: 4),
            Text(intro, style: text.bodySmall),
            if (busy || loading)
              const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator()),
            if (notice != null)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(notice!)),
            if (problem != null)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(problem!)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- recipients

/// The people a person pays often. A wallet recipient is added here. Bank, mobile money and crypto recipients are
/// offered for saving right after the first withdrawal to them, because those details are easy to mistype.
class RecipientsSheet extends StatefulWidget {
  const RecipientsSheet({super.key});
  @override
  State<RecipientsSheet> createState() => _RecipientsSheetState();
}

class _RecipientsSheetState extends _SheetState<RecipientsSheet> {
  List<Map<String, dynamic>> payees = [];

  @override
  Future<void> load() async {
    final list = await WalletRepository.getPayees();
    payees = [
      for (final p in list)
        if (p is Map) Map<String, dynamic>.from(p),
    ];
  }

  static String _kind(String provider) => switch (provider) {
        'WALLET' => 'Brightforth wallet',
        'FLUTTERWAVE' => 'Bank or mobile money',
        'NOWPAYMENTS' => 'Crypto',
        _ => provider,
      };

  static String _summary(Map<String, dynamic> p) {
    final d = Map<String, dynamic>.from((p['details'] as Map?) ?? const {});
    switch ('${p['provider']}') {
      case 'WALLET':
        return '${d['email'] ?? ''}';
      case 'FLUTTERWAVE':
        final mobile = d['flutterwaveTransferType'] == 'MOBILE_MONEY';
        return '${mobile ? 'Mobile money' : 'Bank'} ${d['destination'] ?? ''}, ${d['currency'] ?? ''}';
      default:
        final address = '${d['destination'] ?? ''}';
        final short = address.length > 14
            ? '${address.substring(0, 6)}...${address.substring(address.length - 6)}'
            : address;
        return '${d['nowPaymentsCurrency'] ?? ''} $short';
    }
  }

  Future<void> add() async {
    final v = await ask(
        context, 'New wallet recipient', ['Name', 'Their wallet email']);
    if (v == null || !mounted) return;
    await run(() async {
      await WalletRepository.postPayee({
        'name': v[0],
        'provider': 'WALLET',
        'details': {'email': v[1]},
      });
      return '${v[0].trim()} saved.';
    });
  }

  Future<void> manage(Map<String, dynamic> p) async {
    final choice = await _choose(context, '${p['name']}', {
      'remove': 'Remove this recipient',
    });
    if (choice == null || !mounted) return;
    if (!await _sure(
            context, 'Remove ${p['name']}?', 'You can save them again later.',
            yes: 'Remove') ||
        !mounted) {
      return;
    }
    await run(() async {
      await WalletRepository.deletePayee('${p['id']}');
      return '${p['name']} removed.';
    });
  }

  @override
  Widget build(BuildContext context) => frame(
        'Recipients',
        'People you pay often. Pick one when you send or withdraw and only the amount is asked.',
        [
          if (!loading && payees.isEmpty && problem == null)
            const ListTile(title: Text('No recipients yet')),
          for (final p in payees)
            ListTile(
              leading: Icon(p['provider'] == 'WALLET'
                  ? Icons.person_outline
                  : Icons.account_balance_outlined),
              title: Text('${p['name']}'),
              subtitle: Text('${_kind('${p['provider']}')}. ${_summary(p)}'),
              trailing: const Icon(Icons.more_horiz),
              enabled: !busy,
              onTap: () => manage(p),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.person_add_alt),
            title: const Text('Add a wallet recipient'),
            subtitle: const Text(
                'Bank, mobile money and crypto recipients are offered for saving after you withdraw to them.'),
            enabled: !busy,
            onTap: add,
          ),
        ],
      );
}

// ------------------------------------------------------------------ requests

/// Money asked for and money asked of you. A request has a short code and a link that explains how to pay it.
class RequestsSheet extends StatefulWidget {
  const RequestsSheet({super.key, required this.onPaid});

  /// Called after a payment so the balance on the wallet screen is refreshed.
  final Future<void> Function() onPaid;

  @override
  State<RequestsSheet> createState() => _RequestsSheetState();
}

class _RequestsSheetState extends _SheetState<RequestsSheet> {
  List<Map<String, dynamic>> sent = [];
  List<Map<String, dynamic>> received = [];

  static List<Map<String, dynamic>> _rows(Object? raw) => [
        for (final r in (raw as List?) ?? const [])
          if (r is Map) Map<String, dynamic>.from(r),
      ];

  @override
  Future<void> load() async {
    final r = await WalletRepository.getRequests();
    sent = _rows(r['sent']);
    received = _rows(r['received']);
  }

  Future<void> create() async {
    final v = await showPanel<_NewRequest>(context,
        title: 'Ask someone to pay',
        subtitle:
            'You get a link to share. If you choose a person, they also get a notice in their wallet.',
        icon: Icons.request_quote_outlined,
        builder: (c) => _RequestForm());
    if (v == null || !mounted) return;
    final amount = v.amount;
    await run(() async {
      final who = v.payer;
      final r = await WalletRepository.postRequest({
        'amount': amount,
        if (v.note.trim().isNotEmpty) 'note': v.note.trim(),
        if (who != null && who.userId != null)
          'payerUserId': who.userId
        else if (who != null && who.email.isNotEmpty)
          'payerEmail': who.email,
      });
      final code = '${r['code']}';
      await Clipboard.setData(ClipboardData(text: requestLink(code)));
      return 'Request for ${usd(amount)} created. Its link is copied. Code: $code. It stays open for 7 days.';
    });
  }

  /// What paying this request will cost, taken from the same price check the app uses before any transfer.
  Future<List<String>> _costLines(double amount) async {
    try {
      final q = await WalletRepository.postQuote({
        'type': 'TRANSFER',
        'provider': 'WALLET',
        'amount': amount,
        'currency': 'USD',
      });
      return [
        if (q['fee'] is num && (q['fee'] as num) > 0)
          'Fee: ${_money(q['fee'])}',
        if (q['totalUsd'] is num) 'Your wallet pays: ${_money(q['totalUsd'])}',
        if (q['enoughBalance'] == false) 'Your balance is not enough.',
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> payCode(String code,
      {String? requester, num? amount, String? note}) async {
    var who = requester;
    var sum = amount;
    var why = note;
    if (who == null || sum == null) {
      try {
        final r = await WalletRepository.getPublicRequest(code);
        if ('${r['status']}' != 'OPEN') {
          if (mounted) {
            final state = '${r['status']}'.toLowerCase();
            setState(() => notice = 'That request is $state.');
          }
          return;
        }
        who = '${r['requester']}';
        sum = r['amount'] as num?;
        why = r['note'] as String?;
      } catch (e) {
        if (mounted) setState(() => notice = Api.message(e));
        return;
      }
    }
    if (!mounted || sum == null) return;
    final lines = await _costLines(sum.toDouble());
    if (!mounted) return;
    final text = [
      '$who asks for ${_money(sum)}.',
      if (why != null && why.isNotEmpty) 'For: $why',
      ...lines,
    ].join('\n');
    if (!await _sure(context, 'Pay this request?', text, yes: 'Pay') ||
        !mounted) {
      return;
    }
    await run(() async {
      await confirmed(context, () async {
        await WalletRepository.postPayRequest(code);
      });
      await widget.onPaid();
      return 'Paid ${_money(sum)} to $who.';
    });
  }

  Future<void> payByCode() async {
    final v = await ask(context, 'Pay with a code', ['Payment code']);
    if (v == null || v[0].trim().isEmpty || !mounted) return;
    var code = v[0].trim();
    final at = code.indexOf('c=');
    if (at >= 0) code = code.substring(at + 2);
    await payCode(code.toUpperCase());
  }

  Future<void> manageReceived(Map<String, dynamic> r) async {
    final choice = await _choose(
        context, '${_money(r['amount'])} from ${r['requester']}', {
      'pay': 'Pay it',
      'decline': 'Decline it',
    });
    if (choice == null || !mounted) return;
    if (choice == 'pay') {
      await payCode('${r['code']}',
          requester: '${r['requester']}',
          amount: r['amount'] as num?,
          note: r['note'] as String?);
    } else {
      await run(() async {
        await WalletRepository.postDeclineRequest('${r['id']}');
        return 'Request declined.';
      });
    }
  }

  Future<void> manageSent(Map<String, dynamic> r) async {
    final open = r['status'] == 'OPEN';
    final choice = await _choose(context, '${_money(r['amount'])} requested', {
      'link': 'Copy the link',
      'code': 'Copy the code',
      if (open) 'cancel': 'Cancel this request',
    });
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'link':
        await Clipboard.setData(
            ClipboardData(text: requestLink('${r['code']}')));
        if (mounted) setState(() => notice = 'Link copied.');
      case 'code':
        await Clipboard.setData(ClipboardData(text: '${r['code']}'));
        if (mounted) setState(() => notice = 'Code copied.');
      default:
        await run(() async {
          await WalletRepository.postCancelRequest('${r['id']}');
          return 'Request cancelled.';
        });
    }
  }

  static String _state(String status) => switch (status) {
        'OPEN' => 'Waiting for payment',
        'PAYING' => 'Being paid',
        'PAID' => 'Paid',
        'DECLINED' => 'Declined',
        'CANCELLED' => 'Cancelled',
        'EXPIRED' => 'Expired',
        _ => status,
      };

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleSmall;
    return frame(
      'Requests',
      'Ask someone to pay you, or pay a request you were sent. Money moves between wallets and each request can be paid once.',
      [
        if (received.isNotEmpty) ...[
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Waiting for you', style: title)),
          for (final r in received)
            ListTile(
              leading: const Icon(Icons.request_quote_outlined),
              title: Text('${_money(r['amount'])} from ${r['requester']}'),
              subtitle: Text([
                if ('${r['note'] ?? ''}'.isNotEmpty) '${r['note']}',
                'Until ${_stamp(r['expiresAt'])}',
              ].join('. ')),
              trailing: const Icon(Icons.more_horiz),
              enabled: !busy,
              onTap: () => manageReceived(r),
            ),
          const Divider(),
        ],
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('Ask someone to pay'),
          enabled: !busy,
          onTap: create,
        ),
        ListTile(
          leading: const Icon(Icons.pin_outlined),
          title: const Text('Pay with a code'),
          subtitle: const Text('For a code or link someone sent you'),
          enabled: !busy,
          onTap: payByCode,
        ),
        if (sent.isNotEmpty) ...[
          const Divider(),
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Your requests', style: title)),
          for (final r in sent)
            ListTile(
              leading: const Icon(Icons.call_made),
              title:
                  Text('${_money(r['amount'])}. ${_state('${r['status']}')}'),
              subtitle: Text([
                if ('${r['note'] ?? ''}'.isNotEmpty) '${r['note']}',
                'Code ${r['code']}',
                _stamp(r['createdAt']),
              ].join('. ')),
              trailing: const Icon(Icons.more_horiz),
              enabled: !busy,
              onTap: () => manageSent(r),
            ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------- top-ups

/// Card top-ups that repeat. Each run charges the default saved card, so it needs one.
class TopupsSheet extends StatefulWidget {
  const TopupsSheet({super.key});
  @override
  State<TopupsSheet> createState() => _TopupsSheetState();
}

class _TopupsSheetState extends _SheetState<TopupsSheet> {
  List<Map<String, dynamic>> topups = [];

  @override
  Future<void> load() async {
    final list = await WalletRepository.getTopups();
    topups = [
      for (final t in list)
        if (t is Map) Map<String, dynamic>.from(t),
    ];
  }

  Future<void> add() async {
    final v = await ask(
        context, 'New scheduled top-up', ['Amount in USD, from 1 to 500']);
    if (v == null || !mounted) return;
    final amount = _amount(v[0]);
    if (amount <= 0) {
      toast(context, 'Enter an amount');
      return;
    }
    final frequency = await _choose(context, 'How often', {
      'WEEKLY': 'Every week',
      'MONTHLY': 'Every month',
    });
    if (frequency == null || !mounted) return;
    await run(() async {
      late Map<String, dynamic> t;
      await confirmed(context, () async {
        t = await WalletRepository.postTopup(
            {'amount': amount, 'frequency': frequency});
      });
      return '${usd(amount)} ${frequency == 'WEEKLY' ? 'every week' : 'every month'} is set. The first charge is on ${_stamp(t['nextRunAt'])}.';
    });
  }

  Future<void> manage(Map<String, dynamic> t) async {
    final active = t['active'] == true;
    final choice = await _choose(context, '${_money(t['amount'])} top-up', {
      if (active) 'pause': 'Pause it' else 'resume': 'Resume it',
      'remove': 'Remove it',
    });
    if (choice == null || !mounted) return;
    final id = '${t['id']}';
    switch (choice) {
      case 'pause':
        await run(() async {
          await WalletRepository.pauseTopup(id);
          return 'Paused.';
        });
      case 'resume':
        await run(() async {
          await WalletRepository.resumeTopup(id);
          return 'Resumed.';
        });
      default:
        if (!await _sure(
                context, 'Remove this top-up?', 'Nothing more will be charged.',
                yes: 'Remove') ||
            !mounted) {
          return;
        }
        await run(() async {
          await WalletRepository.deleteTopup(id);
          return 'Removed.';
        });
    }
  }

  String _line(Map<String, dynamic> t) {
    final parts = <String>[
      t['active'] == true ? 'Next charge ${_stamp(t['nextRunAt'])}' : 'Paused',
    ];
    if (t['lastResult'] == 'OK') {
      parts.add('Last charged ${_stamp(t['lastRunAt'])}');
    } else if (t['lastResult'] == 'FAILED') {
      parts.add(
          'Last try failed: ${t['lastError'] ?? 'the card was not charged'}');
    }
    return parts.join('. ');
  }

  @override
  Widget build(BuildContext context) => frame(
        'Scheduled top-ups',
        'Adds money on a schedule by charging your default card. A card that needs your approval each time cannot be charged '
            'while you are away, and after three failed tries in a row the top-up pauses itself.',
        [
          if (!loading && topups.isEmpty && problem == null)
            const ListTile(title: Text('No scheduled top-ups')),
          for (final t in topups)
            ListTile(
              leading: Icon(t['active'] == true
                  ? Icons.event_repeat
                  : Icons.pause_circle_outline),
              title: Text(
                  '${_money(t['amount'])} ${t['frequency'] == 'WEEKLY' ? 'every week' : 'every month'}'),
              subtitle: Text(_line(t)),
              trailing: const Icon(Icons.more_horiz),
              enabled: !busy,
              onTap: () => manage(t),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('Add a scheduled top-up'),
            enabled: !busy,
            onTap: add,
          ),
        ],
      );
}

// -------------------------------------------------------------------- limits

/// How much can leave the wallet. The platform sets a limit for one payment and one for any 24 hours, and a person may
/// set a lower daily limit of their own.
class LimitsSheet extends StatefulWidget {
  const LimitsSheet({super.key});
  @override
  State<LimitsSheet> createState() => _LimitsSheetState();
}

class _LimitsSheetState extends _SheetState<LimitsSheet> {
  Map<String, dynamic> limits = {};

  @override
  Future<void> load() async {
    limits = await WalletRepository.getLimits();
  }

  Future<void> change() async {
    final v = await ask(context, 'My daily limit',
        ['Most to send or withdraw in 24 hours, in USD']);
    if (v == null || !mounted) return;
    final amount = _amount(v[0]);
    if (amount <= 0) {
      toast(context, 'Enter an amount');
      return;
    }
    await run(() async {
      await confirmed(context, () async {
        await WalletRepository.postLimit(amount);
      });
      return 'Your daily limit is now ${usd(amount)}.';
    });
  }

  Future<void> clear() async {
    if (!await _sure(context, 'Remove your own limit?',
            'The platform limit of ${_money(limits['platformDailyUsd'])} will apply.',
            yes: 'Remove') ||
        !mounted) {
      return;
    }
    await run(() async {
      await confirmed(context, () async {
        await WalletRepository.postLimit(null);
      });
      return 'Your own limit was removed.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final own = limits['myDailyUsd'];
    return frame(
      'Spending limits',
      'These apply to withdrawals, transfers and paid requests, fee included. The 24 hours roll, so there is no midnight reset. '
          'A lower limit of your own protects you if someone else ever gets into your session.',
      [
        if (limits.isNotEmpty) ...[
          ListTile(
            title: const Text('One payment'),
            subtitle: Text('Up to ${_money(limits['perTransactionUsd'])}'),
          ),
          ListTile(
            title: const Text('Any 24 hours'),
            subtitle: Text(
                'Up to ${_money(limits['dailyUsd'])}. Used ${_money(limits['spentUsd'])}, ${_money(limits['leftUsd'])} left'),
          ),
          ListTile(
            title: const Text('My own daily limit'),
            subtitle: Text(own == null
                ? 'None set. The platform limit of ${_money(limits['platformDailyUsd'])} applies'
                : _money(own)),
          ),
        ],
        const Divider(),
        ListTile(
          leading: const Icon(Icons.speed),
          title: const Text('Set my daily limit'),
          subtitle: const Text('Asks for your password'),
          enabled: !busy,
          onTap: change,
        ),
        if (own != null)
          ListTile(
            leading: const Icon(Icons.close),
            title: const Text('Remove my own limit'),
            enabled: !busy,
            onTap: clear,
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ notifications

/// Money received, requests, top-ups and limit changes. Tapping a line marks it as read.
class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({super.key});
  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends _SheetState<NotificationsSheet> {
  List<Map<String, dynamic>> items = [];
  int unread = 0;

  @override
  Future<void> load() async {
    final r = await WalletRepository.getNotifications();
    items = [
      for (final n in (r['items'] as List?) ?? const [])
        if (n is Map) Map<String, dynamic>.from(n),
    ];
    unread = ((r['unread'] as num?) ?? 0).toInt();
  }

  static IconData _icon(String kind) => switch (kind) {
        'MONEY_IN' => Icons.south_west,
        'MONEY_OUT' => Icons.north_east,
        'REQUEST' => Icons.request_quote_outlined,
        'TOPUP' => Icons.event_repeat,
        _ => Icons.shield_outlined,
      };

  Future<void> open(Map<String, dynamic> n) async {
    if (n['read'] == true) return;
    await run(() async {
      await WalletRepository.postNotificationRead('${n['id']}');
      return '';
    });
  }

  Future<void> readAll() => run(() async {
        await WalletRepository.postNotificationsReadAll();
        return '';
      });

  @override
  Widget build(BuildContext context) => frame(
        'Notifications',
        'The last 50, kept for 90 days.',
        [
          if (!loading && items.isEmpty && problem == null)
            const ListTile(title: Text('Nothing yet')),
          for (final n in items)
            ListTile(
              leading: Icon(_icon('${n['kind']}')),
              title: Text('${n['title']}',
                  style: TextStyle(
                      fontWeight: n['read'] == true
                          ? FontWeight.w400
                          : FontWeight.w700)),
              subtitle: Text('${n['text']}\n${_stamp(n['createdAt'])}'),
              isThreeLine: true,
              trailing: n['read'] == true
                  ? null
                  : Icon(Icons.circle, size: 10, color: accent),
              enabled: !busy,
              onTap: () => open(n),
            ),
          if (unread > 0) ...[
            const Divider(),
            ListTile(
              leading: const Icon(Icons.done_all),
              title: Text('Mark all $unread as read'),
              enabled: !busy,
              onTap: readAll,
            ),
          ],
        ],
      );
}

class _NewRequest {
  const _NewRequest(this.amount, this.note, this.payer);
  final double amount;
  final String note;
  final WalletPerson? payer;
}

/// The form for asking someone to pay: the amount, what it is for, and optionally who should pay, found by searching.
class _RequestForm extends StatefulWidget {
  const _RequestForm();
  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  final amount = TextEditingController();
  final note = TextEditingController();
  WalletPerson? payer;

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  bool get ready => _amount(amount.text) > 0;

  Future<void> choose() async {
    final who = await pickWalletPerson(context, title: 'Who should pay?');
    if (who != null && mounted) setState(() => payer = who);
  }

  Widget label(String text) => Padding(
        padding: EdgeInsets.only(left: 4, bottom: 6, top: 14),
        child: Text(text,
            style: TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.w700, color: strong)),
      );

  Widget who() {
    final w = payer;
    return Material(
      color: tint,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: choose,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            if (w == null)
              CircleAvatar(
                  radius: 22,
                  backgroundColor: surface,
                  child: Icon(Icons.link, color: strong))
            else
              avatar(w.name, radius: 22, url: w.avatarUrl),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w == null ? 'Anyone with the link' : w.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: strong)),
                    Text(
                        w == null
                            ? 'Tap to choose one person instead'
                            : (w.line.isEmpty
                                ? 'Only they can pay it'
                                : w.line),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: inkMuted)),
                  ]),
            ),
            if (w != null)
              IconButton(
                  tooltip: 'Let anyone pay',
                  icon: Icon(Icons.close, size: 20, color: inkMuted),
                  onPressed: () => setState(() => payer = null))
            else
              Icon(Icons.chevron_right, color: inkMuted),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        label('Amount in USD'),
        TextField(
          controller: amount,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              hintText: '0.00', prefixIcon: Icon(Icons.attach_money)),
        ),
        label('What it is for'),
        TextField(
          controller: note,
          maxLength: 140,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
              hintText: 'Optional, for example Dinner on Friday',
              counterText: '',
              prefixIcon: Icon(Icons.notes)),
        ),
        label('Who should pay'),
        who(),
        SizedBox(height: 18),
        PanelActions(
            onConfirm: ready
                ? () => Navigator.pop(context,
                    _NewRequest(_amount(amount.text), note.text, payer))
                : null,
            confirm: 'Create request'),
      ]);
}
