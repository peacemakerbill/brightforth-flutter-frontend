import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../account/presentation/screens/protect.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/wallet_repository.dart';

/// Every balance here is in US dollars. M-Pesa deposits are typed in shillings and converted.
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
        length: 2,
        child: Column(children: [
          TabBar(tabs: [Tab(text: 'Wallet'), Tab(text: 'Activity')]),
          Expanded(child: TabBarView(children: [_Balance(), _Activity()])),
        ]),
      );
}

const _depositMethods = {
  'MPESA': 'M-Pesa',
  'STRIPE': 'Card',
  'PAYPAL': 'PayPal',
  'FLUTTERWAVE': 'Mobile money or bank (Flutterwave)',
  'NOWPAYMENTS': 'Crypto',
};

const _withdrawMethods = {
  'MPESA': 'M-Pesa',
  'PAYPAL': 'PayPal',
  'FLUTTERWAVE': 'Bank account (Flutterwave)',
  'NOWPAYMENTS': 'Crypto',
};

Future<String?> _pick(
    BuildContext context, String title, Map<String, String> options) {
  return showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
            padding: const EdgeInsets.all(16),
            child: Text(title, style: Theme.of(c).textTheme.titleMedium)),
        for (final e in options.entries)
          ListTile(title: Text(e.value), onTap: () => Navigator.pop(c, e.key)),
      ]),
    ),
  );
}

double _number(String text) => double.tryParse(text.replaceAll(',', '')) ?? 0;

class _Balance extends StatefulWidget {
  const _Balance();
  @override
  State<_Balance> createState() => _BalanceState();
}

class _BalanceState extends State<_Balance> {
  Map<String, dynamic> me = {};
  String? problem;
  final Map<String, String> keys = {};

  @override
  void initState() {
    super.initState();
    refresh();
  }

  num get balance => (me['balance'] as num?) ?? 0;
  bool get frozen => me['frozen'] == true || me['isFrozen'] == true;

  Future<void> refresh() async {
    try {
      final w = await WalletRepository.getWallet();
      if (mounted) {
        setState(() {
          me = w;
          problem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => problem = Api.message(e));
    }
  }

  Future<void> deposit() async {
    final method = await _pick(context, 'Add money with', _depositMethods);
    if (method == null || !mounted) return;
    final List<String>? v;
    switch (method) {
      case 'MPESA':
        v = await ask(context, 'Add money with M-Pesa',
            ['Phone, e.g. 254712345678', 'Amount in KES']);
      case 'FLUTTERWAVE':
        v = await ask(context, 'Add money with Flutterwave',
            ['Amount in USD', 'Your name', 'Your phone number']);
      case 'NOWPAYMENTS':
        v = await ask(context, 'Add money with crypto',
            ['Amount in USD', 'Coin to pay in, e.g. usdttrc20']);
      default:
        v = await ask(context, 'Add money', ['Amount in USD']);
    }
    if (v == null || !mounted) return;
    final amount = _number(method == 'MPESA' ? v[1] : v[0]);
    if (amount <= 0) {
      toast(context, 'Enter an amount');
      return;
    }
    final body = <String, dynamic>{
      'provider': method,
      'amount': amount,
      'currency': method == 'MPESA'
          ? 'KES'
          : method == 'NOWPAYMENTS'
              ? v[1]
              : 'USD',
      if (method == 'MPESA') 'phoneNumber': v[0],
      if (method == 'FLUTTERWAVE') 'customerName': v[1],
      if (method == 'FLUTTERWAVE') 'customerPhone': v[2],
      if (method == 'NOWPAYMENTS') 'nowPaymentsPriceCurrency': 'usd',
    };
    await attempt(context, () async {
      final r = await WalletRepository.postDeposit(body);
      await _afterDeposit(method, r);
      await refresh();
    });
  }

  Future<void> _afterDeposit(String method, Map<String, dynamic> r) async {
    final id = (r['transactionId'] ?? '').toString();
    final message = (r['message'] ?? '').toString();
    if (r['success'] != true) {
      if (mounted) toast(context, message);
      return;
    }
    if (id.startsWith('http')) {
      await launchUrl(Uri.parse(id), mode: LaunchMode.externalApplication);
      if (mounted) {
        toast(context, 'Finish the payment in your browser, then tap Refresh');
      }
    } else if (method == 'STRIPE' && id.contains('_secret_')) {
      await launchUrl(Uri.parse('$walletUrl/pay/stripe.html#cs=$id'),
          mode: LaunchMode.externalApplication);
      if (mounted) {
        toast(context, 'Enter your card in your browser, then tap Refresh');
      }
    } else if (method == 'NOWPAYMENTS') {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Send the payment'),
          content: SelectableText(message),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(c), child: const Text('Done')),
          ],
        ),
      );
    } else if (mounted) {
      toast(
          context,
          method == 'MPESA'
              ? 'Enter your M-Pesa PIN on your phone, then tap Refresh'
              : message);
    }
  }

  Future<void> withdraw() async {
    final method = await _pick(context, 'Withdraw to', _withdrawMethods);
    if (method == null || !mounted) return;
    final body = <String, dynamic>{'provider': method, 'currency': 'USD'};
    switch (method) {
      case 'MPESA':
        if ((me['mpesaPhoneNumber'] ?? '').toString().isEmpty &&
            !await _setMpesaPhone()) {
          return;
        }
        if (!mounted) return;
        final w1 = await ask(context, 'Withdraw to M-Pesa', ['Amount in USD']);
        if (w1 == null) return;
        body['amount'] = _number(w1[0]);
      case 'PAYPAL':
        if ((me['paypalEmail'] ?? '').toString().isEmpty &&
            !await _setPaypalEmail()) {
          return;
        }
        if (!mounted) return;
        final w2 = await ask(context, 'Withdraw to PayPal', ['Amount in USD']);
        if (w2 == null) return;
        body['amount'] = _number(w2[0]);
      case 'FLUTTERWAVE':
        final w3 = await ask(context, 'Withdraw to a bank account', [
          'Amount',
          'Currency of the amount and payout, e.g. KES',
          'Account number',
          'Bank code',
          'Account holder name',
        ]);
        if (w3 == null) return;
        body['amount'] = _number(w3[0]);
        body['currency'] = w3[1].toUpperCase();
        body['destination'] = w3[2];
        body['flutterwaveAccountNumber'] = w3[2];
        body['flutterwaveAccountBank'] = w3[3];
        body['flutterwaveBeneficiaryName'] = w3[4];
      default:
        final w4 = await ask(context, 'Withdraw to crypto',
            ['Amount in USD', 'Coin, e.g. usdttrc20', 'Wallet address']);
        if (w4 == null) return;
        body['amount'] = _number(w4[0]);
        body['nowPaymentsCurrency'] = w4[1];
        body['destination'] = w4[2];
    }
    if (!mounted) return;
    if ((body['amount'] as double) <= 0) {
      toast(context, 'Enter an amount');
      return;
    }
    final slot = body.values.join(':');
    final key = keys.putIfAbsent(slot, Api.newKey);
    body['reference'] = key;
    await attempt(context, () async {
      late Map<String, dynamic> r;
      await confirmed(context, () async {
        r = await WalletRepository.postWithdrawal(body, key: key);
      });
      keys.remove(slot);
      if (mounted)
        toast(context, (r['message'] ?? 'Withdrawal requested').toString());
      await refresh();
    });
  }

  Future<void> send() async {
    final v = await ask(context, 'Send money to another wallet',
        ['Their email', 'Amount in USD', 'Note (optional)']);
    if (v == null || !mounted) return;
    final amount = _number(v[1]);
    if (v[0].isEmpty || amount <= 0) {
      toast(context, 'Enter their email and an amount');
      return;
    }
    final slot = 'send:${v.join(':')}';
    final key = keys.putIfAbsent(slot, Api.newKey);
    await attempt(context, () async {
      await confirmed(context, () async {
        await WalletRepository.postTransfer({
          'recipientAccountNumber': v[0],
          'amount': amount,
          if (v[2].isNotEmpty) 'description': v[2],
          'reference': key,
        }, key: key);
      });
      keys.remove(slot);
      if (mounted) toast(context, 'Sent');
      await refresh();
    });
  }

  Future<bool> _setMpesaPhone() async {
    final v = await ask(context, 'M-Pesa number', ['Phone, e.g. 254712345678']);
    if (v == null || v[0].isEmpty) return false;
    var done = false;
    if (!mounted) return false;
    await attempt(context, () async {
      final w = await WalletRepository.putMpesaPhone(v[0]);
      if (mounted) setState(() => me = w);
      done = true;
    });
    return done;
  }

  Future<bool> _setPaypalEmail() async {
    final v = await ask(context, 'PayPal email', ['PayPal email address']);
    if (v == null || v[0].isEmpty) return false;
    var done = false;
    if (!mounted) return false;
    await attempt(context, () async {
      final w = await WalletRepository.putPaypalEmail(v[0]);
      if (mounted) setState(() => me = w);
      done = true;
    });
    return done;
  }

  @override
  Widget build(BuildContext context) {
    if (problem != null) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(problem!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                    onPressed: refresh, child: const Text('Try again')),
              ])));
    }
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: ink,
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              const Text('Available balance', style: TextStyle(color: paper)),
              Text(usd(balance),
                  style: const TextStyle(
                      color: coral, fontSize: 34, fontWeight: FontWeight.w700)),
              if (me['accountNumber'] != null)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(me['accountNumber'].toString(),
                        style: const TextStyle(color: paper))),
            ]),
          ),
        ),
        if (frozen)
          const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                  'This wallet is frozen. Money cannot move until staff unfreeze it.')),
        const SizedBox(height: 16),
        FilledButton(onPressed: deposit, child: const Text('Add money')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: withdraw, child: const Text('Withdraw')),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: send, child: const Text('Send to another wallet')),
        const SizedBox(height: 16),
        ListTile(
          title: const Text('M-Pesa number'),
          subtitle: Text((me['mpesaPhoneNumber'] ?? 'Not set').toString()),
          trailing: const Icon(Icons.edit_outlined),
          onTap: _setMpesaPhone,
        ),
        ListTile(
          title: const Text('PayPal email'),
          subtitle: Text((me['paypalEmail'] ?? 'Not set').toString()),
          trailing: const Icon(Icons.edit_outlined),
          onTap: _setPaypalEmail,
        ),
        TextButton(onPressed: refresh, child: const Text('Refresh')),
      ]),
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity();

  Future<List<dynamic>> load() async {
    final rows = <Map<String, dynamic>>[];
    for (final d in await WalletRepository.getDeposits()) {
      rows.add({
        'title': 'Deposit by ${_name(d['provider'])}',
        'amount': d['amount'],
        'status': d['status'],
        'at': d['createdAt'],
        'note': d['failureReason'],
      });
    }
    for (final d in await WalletRepository.getWithdrawals()) {
      rows.add({
        'title': 'Withdrawal to ${_name(d['provider'])}',
        'amount': d['totalDebited'] ?? d['amount'],
        'status': d['status'],
        'at': d['createdAt'],
        'note': d['failureReason'],
      });
    }
    for (final t in await WalletRepository.getTransfers()) {
      final sent = t['direction'] == 'SENT';
      rows.add({
        'title': sent
            ? 'Sent to ${t['recipientEmail']}'
            : 'Received from ${t['senderEmail']}',
        'amount': t['amount'],
        'status': t['status'],
        'at': t['createdAt'],
        'note': t['failureReason'] ?? t['description'],
      });
    }
    rows.sort((a, b) => '${b['at']}'.compareTo('${a['at']}'));
    return rows;
  }

  static String _name(Object? provider) {
    final p = provider.toString();
    return _depositMethods[p] ?? p;
  }

  @override
  Widget build(BuildContext context) => Loader(
        load: load,
        empty: 'No money has moved yet',
        item: (c, r, reload) => ListTile(
          title: Text(r['title'].toString()),
          subtitle: Text([
            r['status'],
            r['at'].toString().split('.').first.replaceFirst('T', ' '),
            if (r['note'] != null && r['note'].toString().isNotEmpty) r['note'],
          ].join('   ')),
          trailing: Text(usd((r['amount'] as num?) ?? 0)),
        ),
      );
}
