import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/pay_logo.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/my_picture.dart';
import '../../../messenger/presentation/widgets/people.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../../social/data/repositories/social_repository.dart';
import '../../../social/presentation/widgets/person_panel.dart';
import '../../data/repositories/wallet_repository.dart';

const _green = Color(0xFF1B8F5A);
const _red = Color(0xFFC53030);
const _amber = Color(0xFFB7791F);

/// Everything about one deposit, withdrawal or transfer in a floating panel: who paid whom, both wallets,
/// the references and what can still be done. `onChanged` runs after an action changes the payment.
Future<void> showActivityDetail(BuildContext context, Map<String, dynamic> row,
        {required Future<void> Function() onChanged}) =>
    showPanel<void>(context,
        title: row['title'].toString(),
        icon: Icons.receipt_long_outlined,
        maxWidth: 520,
        builder: (c) => _Detail(row: row, onChanged: onChanged));

String _text(Object? v) => (v ?? '').toString().trim();

String _money(Object? v, [Object? currency]) {
  final n = v is num ? v : num.tryParse(_text(v)) ?? 0;
  final code = _text(currency);
  return '${code.isEmpty ? 'USD' : code} ${n.abs().toStringAsFixed(2)}';
}

String _date(Object? v) {
  final t = when(v);
  if (t == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} at ${two(t.hour)}:${two(t.minute)}';
}

/// One side of a payment: a person or a provider.
class _Side {
  const _Side(this.label, this.name, this.line, {this.picture, this.onTap});
  final String label;
  final String name;
  final String line;
  final Widget? picture;
  final VoidCallback? onTap;
}

class _Detail extends StatefulWidget {
  const _Detail({required this.row, required this.onChanged});
  final Map<String, dynamic> row;
  final Future<void> Function() onChanged;
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  Map<String, dynamic> wallet = const {};
  String otherName = '';
  String otherHandle = '';
  Object? otherPicture;
  Map<String, dynamic> otherWallet = const {};
  bool busy = false;

  Map<String, dynamic> get raw =>
      Map<String, dynamic>.from((widget.row['raw'] as Map?) ?? const {});
  String get kind => _text(widget.row['kind']);
  bool get sent => _text(raw['direction']) == 'SENT';
  bool get incoming => kind == 'deposit' || (kind == 'transfer' && !sent);
  String get status => _text(widget.row['status']).toUpperCase();
  bool get done =>
      const ['COMPLETED', 'SUCCESS', 'SUCCEEDED', 'DONE'].contains(status);
  bool get failed =>
      const ['FAILED', 'CANCELLED', 'REJECTED', 'EXPIRED'].contains(status);
  bool get pending => status == 'PENDING';
  String get otherId => kind == 'transfer'
      ? _text(sent ? raw['recipientId'] : raw['senderId'])
      : '';
  String get otherEmail => kind == 'transfer'
      ? _text(sent ? raw['recipientEmail'] : raw['senderEmail'])
      : '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Each part is extra: the panel is complete enough without any one of them.
  Future<void> _load() async {
    Future<void> part(Future<void> Function() read) async {
      try {
        await read();
      } catch (_) {
        // Left out of the panel.
      }
    }

    await Future.wait([
      part(() async {
        final w = await WalletRepository.getWallet();
        if (mounted) setState(() => wallet = w);
      }),
      if (otherId.isNotEmpty) ...[
        part(() async {
          final d = await SocialRepository.getProfilesById(otherId) as Map;
          if (!mounted) return;
          setState(() {
            otherName = _text(d['name']);
            otherHandle = _text(d['username']);
            otherPicture = (d['profile'] as Map?)?['avatarUrl'];
          });
        }),
        part(() async {
          final list = await WalletRepository.postPeopleResolve([otherId]);
          if (mounted && list.isNotEmpty) {
            setState(() =>
                otherWallet = Map<String, dynamic>.from(list.first as Map));
          }
        }),
      ],
    ]);
  }

  _Side get mine {
    final email = _text(wallet['accountNumber']).isNotEmpty
        ? _text(wallet['accountNumber'])
        : _text(Api.user['email']);
    return _Side(incoming ? 'To' : 'From', myDisplayName(),
        email.isEmpty ? 'Your wallet' : 'Your wallet, $email',
        picture: const MyAvatar(radius: 22));
  }

  _Side get other {
    final label = incoming ? 'From' : 'To';
    if (kind == 'transfer') {
      final name = otherName.isEmpty ? otherEmail : otherName;
      final parts = [
        if (otherHandle.isNotEmpty) '@$otherHandle',
        if (otherEmail.isNotEmpty && otherName.isNotEmpty) otherEmail,
        if (otherWallet['hasWallet'] == true)
          otherWallet['frozen'] == true ? 'wallet frozen' : 'wallet active',
      ];
      return _Side(label, name, parts.join(', '),
          picture: avatar(name, url: otherPicture),
          onTap: otherId.isEmpty
              ? null
              : () => showPerson(context, otherId, name: name));
    }
    final provider = _text(widget.row['provider']);
    if (kind == 'deposit') {
      return _Side(label, provider, _text(raw['source']),
          picture: PayLogo(provider, width: 56, fallback: Icons.account_balance_outlined));
    }
    final holder = _text(raw['receiverName']).isNotEmpty
        ? _text(raw['receiverName'])
        : _text(raw['verifiedRecipientName']);
    final destination = _text(raw['destination']);
    return _Side(
        label,
        holder.isEmpty
            ? (destination.isEmpty ? provider : destination)
            : holder,
        [
          provider,
          if (holder.isNotEmpty && destination.isNotEmpty) destination,
        ].join(', '),
        picture: _badge(Icons.account_balance_outlined));
  }

  static Widget _badge(IconData icon) => CircleAvatar(
      radius: 22,
      backgroundColor: tint,
      child: Icon(icon, size: 22, color: strong));

  /// The label, the value and whether it is worth a copy button.
  List<(String, String, bool)> get facts {
    final r = raw;
    final out = <(String, String, bool)>[];
    void add(String label, Object? value, {bool copy = false}) {
      final s = _text(value);
      if (s.isNotEmpty) out.add((label, s, copy));
    }

    add('Date', _date(widget.row['at']));
    if (kind == 'deposit') {
      add('Method', widget.row['provider']);
      final priced = _text(r['priceCurrency']).toUpperCase();
      if (priced.isNotEmpty && priced != 'USD') {
        add('Priced at', _money(r['priceAmount'], priced));
      }
      if (_text(r['payAmount']).isNotEmpty) {
        add('Paid in',
            '${_text(r['payAmount'])} ${_text(r['payCurrency']).toUpperCase()}');
      }
      if (pending) add('Pay to', r['payAddress'], copy: true);
    } else if (kind == 'withdrawal') {
      add('Method', widget.row['provider']);
      final code = r['currency'];
      add('Amount sent', _money(r['amount'], code));
      final amount = r['amount'] as num?;
      final total = r['totalDebited'] as num?;
      if (amount != null && total != null && total > amount) {
        add('Fee', _money(total - amount, code));
      }
      final native = _text(r['nativeCurrency']).toUpperCase();
      if (r['nativeAmount'] != null && native != _text(code).toUpperCase()) {
        add('Received as', _money(r['nativeAmount'], native));
      }
      add(failed ? 'Would have left your wallet' : 'From your wallet',
          _money(widget.row['amount']));
      add('M-Pesa receipt', r['mpesaReceipt'], copy: true);
    } else {
      final amount = r['amount'] as num?;
      final total = r['totalDebited'] as num?;
      if (sent && amount != null && total != null && total > amount) {
        add('Fee', _money(total - amount));
        add('From your wallet', _money(total));
      }
      add('Note', r['description']);
    }
    add('Reference', r['reference'], copy: true);
    add('Provider reference', r['providerReference'], copy: true);
    add('Transaction id', r['id'], copy: true);
    if (wallet['balance'] is num) {
      add('Your balance now', _money(wallet['balance']));
    }
    return out;
  }

  String get receipt => [
        'Brightforth receipt',
        widget.row['title'].toString(),
        'Status: $status',
        'Amount: ${_money(widget.row['amount'])}',
        '${other.label}: ${other.name}',
        for (final f in facts)
          if (f.$1 != 'Your balance now') '${f.$1}: ${f.$2}',
        if (failed && _text(widget.row['note']).isNotEmpty)
          'Reason: ${_text(widget.row['note'])}',
      ].join('\n');

  Future<void> _copy(String value, String message) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) toast(context, message);
  }

  /// Asks the provider what happened, or cancels a deposit nobody paid.
  Future<void> _act({required bool cancel}) async {
    if (cancel) {
      final yes = await confirmPanel(context,
          title: 'Cancel this deposit?',
          message: 'Only cancel it if you did not pay.',
          confirm: 'Cancel deposit',
          cancel: 'Keep it',
          icon: Icons.close,
          danger: true);
      if (!yes || !mounted) return;
    }
    setState(() => busy = true);
    var finished = false;
    await attempt(context, () async {
      final id = raw['id'];
      final Map<String, dynamic> o;
      if (cancel) {
        o = await WalletRepository.postCancelDeposit(id);
      } else if (kind == 'deposit') {
        o = await WalletRepository.postReconcileDeposit(id);
      } else {
        o = await WalletRepository.postReconcileWithdrawal(id);
      }
      final url = _text(o['actionUrl']);
      if (url.startsWith('http')) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
      if (mounted) toast(context, _text(o['message'] ?? 'Checked'));
      finished = true;
    });
    if (finished) await widget.onChanged();
    if (!mounted) return;
    setState(() => busy = false);
    if (finished) Navigator.pop(context);
  }

  Widget _side(_Side s) => Material(
        color: tint,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: s.onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              s.picture ?? _badge(Icons.person_outline),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.label,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: inkMuted)),
                      Text(s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: strong)),
                      if (s.line.isNotEmpty)
                        Text(s.line,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: inkMuted)),
                    ]),
              ),
              if (s.onTap != null) Icon(Icons.chevron_right, color: inkMuted),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tone = done ? _green : (failed ? _red : _amber);
    final state = done ? 'Completed' : (failed ? 'Failed' : 'Pending');
    final note = _text(widget.row['note']);
    final them = other;
    final me = mine;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${incoming ? '+' : '-'} ${_money(widget.row['amount'])}',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: failed ? inkMuted : (incoming ? _green : strong),
              decoration: failed ? TextDecoration.lineThrough : null)),
      const SizedBox(height: 8),
      Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(30)),
          child: Text(state,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: tone)),
        ),
      ),
      if (failed && note.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(note,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, color: _red)),
        ),
      const SizedBox(height: 16),
      _side(incoming ? them : me),
      const SizedBox(height: 8),
      _side(incoming ? me : them),
      const SizedBox(height: 12),
      for (final f in facts)
        Container(
          constraints: const BoxConstraints(minHeight: 40),
          decoration:
              BoxDecoration(border: Border(bottom: BorderSide(color: inkLine))),
          child: Row(children: [
            Text(f.$1, style: TextStyle(fontSize: 13.5, color: inkMuted)),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SelectableText(f.$2,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: strong)),
              ),
            ),
            if (f.$3)
              IconButton(
                  tooltip: 'Copy ${f.$1.toLowerCase()}',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy, size: 17),
                  onPressed: () => _copy(f.$2, '${f.$1} copied')),
          ]),
        ),
      const SizedBox(height: 18),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            if (pending && kind != 'transfer')
              PillButton('Check with the provider',
                  icon: Icons.refresh,
                  onTap: busy ? null : () => _act(cancel: false)),
            if (pending && kind == 'deposit')
              PillButton('Cancel deposit',
                  filled: false,
                  icon: Icons.close,
                  onTap: busy ? null : () => _act(cancel: true)),
            if (them.onTap != null)
              PillButton('View profile',
                  filled: false,
                  icon: Icons.person_outline, onTap: them.onTap),
            PillButton('Copy receipt',
                filled: false,
                  icon: Icons.copy, onTap: () => _copy(receipt, 'Receipt copied')),
          ]),
    ]);
  }
}
