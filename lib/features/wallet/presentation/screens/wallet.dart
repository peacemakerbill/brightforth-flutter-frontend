// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../account/presentation/screens/protect.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/wallet_repository.dart';
import 'extras.dart';
import 'history.dart';

/// Every balance here is in US dollars. Amounts are typed in the currency the provider uses and converted.
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
        length: 3,
        child: Column(children: [
          TabBar(tabs: [
            Tab(text: 'Wallet'),
            Tab(text: 'Activity'),
            Tab(text: 'History'),
          ]),
          Expanded(
              child: TabBarView(
                  children: [_Balance(), _Activity(), HistoryTab()])),
        ]),
      );
}

const _depositMethods = {
  'MPESA': 'M-Pesa',
  'STRIPE': 'Card',
  'PAYPAL': 'PayPal',
  'FLUTTERWAVE': 'Mobile money (Flutterwave)',
  'NOWPAYMENTS': 'Crypto',
};

const _withdrawMethods = {
  'MPESA': 'M-Pesa',
  'STRIPE': 'Bank account (Stripe)',
  'PAYPAL': 'PayPal',
  'FLUTTERWAVE': 'Bank account or mobile money (Flutterwave)',
  'NOWPAYMENTS': 'Crypto',
};

/// A mobile money network Flutterwave can charge. It wants the country code and the local currency with it.
class _Network {
  const _Network(this.label, this.dialCode, this.network, this.currency);
  final String label;
  final String dialCode;
  final String network;
  final String currency;
}

const _networks = [
  _Network('Ghana, MTN', '233', 'MTN', 'GHS'),
  _Network('Ghana, Vodafone', '233', 'VODAFONE', 'GHS'),
  _Network('Ghana, AirtelTigo', '233', 'AIRTELTIGO', 'GHS'),
  _Network('Uganda, MTN', '256', 'MTN', 'UGX'),
  _Network('Uganda, Airtel', '256', 'AIRTEL', 'UGX'),
  _Network('Rwanda, MTN', '250', 'MTN', 'RWF'),
  _Network('Rwanda, Airtel', '250', 'AIRTEL', 'RWF'),
  _Network('Zambia, MTN', '260', 'MTN', 'ZMW'),
  _Network('Zambia, Airtel', '260', 'AIRTEL', 'ZMW'),
  _Network('Tanzania, Airtel', '255', 'AIRTEL', 'TZS'),
];

/// The number as Flutterwave wants it for a charge: no country code and no leading zero.
String _national(String phone, String dialCode) {
  var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith(dialCode) && digits.length > dialCode.length + 6) {
    digits = digits.substring(dialCode.length);
  }
  return digits.startsWith('0') ? digits.substring(1) : digits;
}

Future<String?> _pick(
    BuildContext context, String title, Map<String, String> options,
    {Set<String> unavailable = const {}}) {
  return showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
            padding: const EdgeInsets.all(16),
            child: Text(title, style: Theme.of(c).textTheme.titleMedium)),
        for (final e in options.entries)
          ListTile(
            title: Text(e.value),
            subtitle: unavailable.contains(e.key)
                ? const Text('Not set up on this server yet')
                : null,
            enabled: !unavailable.contains(e.key),
            onTap: () => Navigator.pop(c, e.key),
          ),
      ]),
    ),
  );
}

/// A recipient picked from the saved ones. An empty name means the person chose to type a new one.
class _Recipient {
  const _Recipient(this.name, this.details);
  final String name;
  final Map<String, String> details;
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
  Set<String> noDeposit = {};
  Set<String> noWithdraw = {};
  Map<String, dynamic> rates = {};

  @override
  void initState() {
    super.initState();
    refresh();
    _loadProviders();
    _loadRates();
    _loadUnread();
  }

  int unread = 0;

  Future<void> _loadUnread() async {
    try {
      final n = await WalletRepository.getUnread();
      if (mounted) setState(() => unread = n);
    } catch (_) {
      // The count is only a hint, so a failure just leaves it as it was.
    }
  }

  Future<void> _loadRates() async {
    try {
      final r = await WalletRepository.getRates();
      if (mounted) {
        setState(() => rates = Map<String, dynamic>.from(r['rates'] as Map));
      }
    } catch (_) {
      // Without rates the balance simply shows in US dollars only.
    }
  }

  String get _preferred => (me['preferredCurrency'] ?? 'USD').toString();

  /// The balance in the display currency, or null when that is US dollars or the rate is not known.
  String? _equivalent() {
    final rate = rates[_preferred];
    if (_preferred == 'USD' || rate is! num) return null;
    return 'About $_preferred ${(balance * rate).toStringAsFixed(2)}';
  }

  Future<void> _setCurrency() async {
    const common = [
      'USD',
      'KES',
      'EUR',
      'GBP',
      'NGN',
      'GHS',
      'UGX',
      'TZS',
      'ZAR'
    ];
    final options = <String, String>{
      for (final c in common)
        if (c == 'USD' || rates.containsKey(c)) c: c,
      'OTHER': 'Another currency',
    };
    var code = await _pick(context, 'Show my balance in', options);
    if (code == null || !mounted) return;
    if (code == 'OTHER') {
      final v =
          await ask(context, 'Currency code', ['Three letters, e.g. CAD']);
      if (v == null || v[0].length != 3) return;
      code = v[0].toUpperCase();
    }
    if (!mounted) return;
    final chosen = code;
    await attempt(context, () async {
      final w = await WalletRepository.putPreferredCurrency(chosen);
      if (mounted) setState(() => me = w);
    });
  }

  /// Shows what a payment will cost and deliver before it is made. A server that cannot answer never blocks it.
  Future<bool> _confirmQuote(
      String type, String provider, double amount, String currency) async {
    Map<String, dynamic> q;
    try {
      q = await WalletRepository.postQuote({
        'type': type,
        'provider': provider,
        'amount': amount,
        'currency': currency,
      });
    } catch (_) {
      return true;
    }
    if (!mounted) return false;
    String money(Object? v, Object? code) =>
        '$code ${((v as num?) ?? 0).toStringAsFixed(2)}';
    final enough = q['enoughBalance'] != false;
    final lines = <String>[
      if (type == 'DEPOSIT') ...[
        'You pay: ${money(q['amount'], q['currency'])}',
        'Your wallet gets: ${money(q['payoutAmount'], q['payoutCurrency'])}',
      ] else ...[
        'They receive: ${money(q['payoutAmount'], q['payoutCurrency'])}',
        'Fee: ${money(q['fee'], q['feeCurrency'])}',
        'Your wallet pays: ${money(q['totalUsd'], 'USD')}',
      ],
      if (q['rate'] is num && q['currency'] != q['payoutCurrency'])
        'Rate: 1 ${q['currency']} = ${(q['rate'] as num).toStringAsFixed(4)} ${q['payoutCurrency']}',
      'Arrives: ${q['arrival']}',
      if (!enough)
        'Your balance is ${money(q['balanceUsd'], 'USD')}, which is not enough.',
    ];
    final note = (q['note'] ?? '').toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(switch (type) {
          'DEPOSIT' => 'Confirm the deposit',
          'TRANSFER' => 'Confirm the transfer',
          _ => 'Confirm the withdrawal',
        }),
        content: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final l in lines)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(l)),
                if (note.isNotEmpty)
                  Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child:
                          Text(note, style: Theme.of(c).textTheme.bodySmall)),
              ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: enough ? () => Navigator.pop(c, true) : null,
              child: const Text('Confirm')),
        ],
      ),
    );
    return ok == true;
  }

  /// Asks which providers this server can use, so the pickers show the rest as unavailable.
  Future<void> _loadProviders() async {
    try {
      final p = await WalletRepository.getProviders();
      final noD = <String>{};
      final noW = <String>{};
      for (final x in (p['providers'] as List?) ?? const []) {
        if (x is! Map) continue;
        final name = x['provider'].toString();
        if (x['deposit'] != true) noD.add(name);
        if (x['withdraw'] != true) noW.add(name);
      }
      if (mounted) {
        setState(() {
          noDeposit = noD;
          noWithdraw = noW;
        });
      }
    } catch (_) {
      // A server without the list simply offers every provider.
    }
  }

  num get balance => (me['balance'] as num?) ?? 0;
  bool get frozen => me['frozen'] == true || me['isFrozen'] == true;

  Future<void> freezeMine() async {
    final yes = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Freeze your wallet?'),
            content: const Text(
                'Nothing can leave or enter it until support staff unfreeze it. Use this if your phone or account may be in the wrong hands.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Freeze it')),
            ],
          ),
        ) ??
        false;
    if (!yes || !mounted) return;
    await attempt(context, () async {
      await WalletRepository.putFreeze();
      if (mounted) toast(context, 'Your wallet is frozen');
      await refresh();
    });
  }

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
    final method = await _pick(context, 'Add money with', _depositMethods,
        unavailable: noDeposit);
    if (method == null || !mounted) return;
    _Network? network;
    final List<String>? v;
    switch (method) {
      case 'MPESA':
        v = await ask(context, 'Add money with M-Pesa',
            ['Phone, e.g. 254712345678', 'Amount in KES']);
      case 'FLUTTERWAVE':
        network = await _pickNetwork();
        if (network == null || !mounted) return;
        v = await ask(context, 'Add money with ${network.label}', [
          'Amount in ${network.currency}',
          'Your name',
          'Phone number, without ${network.dialCode}',
        ]);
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
    final net = network;
    final body = <String, dynamic>{
      'provider': method,
      'amount': amount,
      'currency': switch (method) {
        'MPESA' => 'KES',
        'NOWPAYMENTS' => v[1],
        'FLUTTERWAVE' => net?.currency ?? 'USD',
        _ => 'USD',
      },
      if (method == 'MPESA') 'phoneNumber': v[0],
      if (method == 'FLUTTERWAVE' && net != null) ...{
        'customerName': v[1],
        'customerPhone': _national(v[2], net.dialCode),
        'flutterwaveCountryCode': net.dialCode,
        'flutterwaveMobileNetwork': net.network,
      },
      if (method == 'NOWPAYMENTS') 'nowPaymentsPriceCurrency': 'usd',
    };
    if (!await _confirmQuote('DEPOSIT', method, amount,
            method == 'NOWPAYMENTS' ? 'USD' : (body['currency'] as String)) ||
        !mounted) {
      return;
    }
    await attempt(context, () async {
      final r = await WalletRepository.postDeposit(body);
      await _afterDeposit(method, r);
      await refresh();
    });
  }

  Future<_Network?> _pickNetwork() async {
    final key = await _pick(context, 'Mobile money network', {
      for (var i = 0; i < _networks.length; i++) '$i': _networks[i].label,
    });
    return key == null ? null : _networks[int.parse(key)];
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
        toast(context,
            'Finish the payment in your browser, then tap it in Activity to check it');
      }
    } else if (method == 'STRIPE' && id.contains('_secret_')) {
      await launchUrl(Uri.parse('$walletUrl/pay/stripe.html#cs=$id'),
          mode: LaunchMode.externalApplication);
      if (mounted) {
        toast(context,
            'Enter your card in your browser, then tap the payment in Activity to check it');
      }
    } else if (method == 'NOWPAYMENTS' || method == 'FLUTTERWAVE') {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(method == 'NOWPAYMENTS'
              ? 'Send the payment'
              : 'Approve the payment'),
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

  /// A bank account through Stripe has to be set up once, on Stripe's own pages, before money can be sent to it.
  Future<bool> _stripeReady() async {
    var ready = false;
    await attempt(context, () async {
      var info = await WalletRepository.getStripeConnectAccount();
      if (info['linked'] == true && info['payoutsEnabled'] != true) {
        info = await WalletRepository.postStripeConnectRefresh();
      }
      if (info['linked'] == true && info['payoutsEnabled'] == true) {
        ready = true;
        return;
      }
      if (!mounted) return;
      final linked = info['linked'] == true;
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Set up your bank account'),
          content: Text(linked
              ? 'Stripe has not finished checking your bank account. Finish the steps with Stripe, then come back and withdraw.'
              : 'To withdraw to a bank account you first set one up with Stripe. It takes a few minutes and is done once.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Not now')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Continue')),
          ],
        ),
      );
      if (go != true) return;
      final link = await WalletRepository.postStripeConnectLink();
      final url = (link['onboardingUrl'] ?? '').toString();
      if (url.isEmpty) return;
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (mounted) {
        toast(context,
            'Finish the steps with Stripe, then start the withdrawal again');
      }
    });
    return ready;
  }

  /// Offers the saved recipients of one kind. Null means the person backed out.
  Future<_Recipient?> _pickRecipient(String provider) async {
    List<dynamic> list = const [];
    try {
      list = await WalletRepository.getPayees();
    } catch (_) {
      // Without the list the details are simply typed in.
    }
    final mine = [
      for (final p in list)
        if (p is Map && p['provider'] == provider) Map<String, dynamic>.from(p),
    ];
    if (mine.isEmpty) return const _Recipient('', {});
    if (!mounted) return null;
    final id = await _pick(context, 'Send to', {
      for (final p in mine) '${p['id']}': '${p['name']}',
      '': 'Someone new',
    });
    if (id == null) return null;
    if (id.isEmpty) return const _Recipient('', {});
    final p = mine.firstWhere((x) => '${x['id']}' == id);
    final d = Map<String, dynamic>.from((p['details'] as Map?) ?? const {});
    return _Recipient('${p['name']}', {
      for (final e in d.entries) e.key: '${e.value}',
    });
  }

  /// After a payment to someone new, asks whether to keep them for next time.
  Future<void> _offerSave(String provider, Map<String, String> details) async {
    final v = await ask(
        context, 'Keep this recipient?', ['Name, or leave empty to skip']);
    if (v == null || v[0].trim().isEmpty || !mounted) return;
    await attempt(context, () async {
      await WalletRepository.postPayee({
        'name': v[0].trim(),
        'provider': provider,
        'details': details,
      });
      if (mounted) {
        toast(context, 'Saved. You will find them under Recipients.');
      }
    });
  }

  Future<void> withdraw() async {
    final method = await _pick(context, 'Withdraw to', _withdrawMethods,
        unavailable: noWithdraw);
    if (method == null || !mounted) return;
    final body = <String, dynamic>{'provider': method, 'currency': 'USD'};
    Map<String, String>? fresh;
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
      case 'STRIPE':
        if (!await _stripeReady() || !mounted) return;
        final w5 = await ask(
            context, 'Withdraw to your bank account', ['Amount in USD']);
        if (w5 == null) return;
        body['amount'] = _number(w5[0]);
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
        final knownBank = await _pickRecipient('FLUTTERWAVE');
        if (knownBank == null || !mounted) return;
        if (knownBank.name.isNotEmpty) {
          final w6 = await ask(context, 'Withdraw to ${knownBank.name}', [
            'Amount in ${knownBank.details['currency'] ?? 'the payout currency'}',
          ]);
          if (w6 == null) return;
          body['amount'] = _number(w6[0]);
          body.addAll(knownBank.details);
          break;
        }
        final type = await _pick(context, 'Send to', {
          'BANK': 'A bank account',
          'MOBILE_MONEY': 'A mobile money number',
        });
        if (type == null || !mounted) return;
        final bank = type == 'BANK';
        final w3 = await ask(context,
            bank ? 'Withdraw to a bank account' : 'Withdraw to mobile money', [
          'Amount',
          'Currency of the amount and payout, e.g. ${bank ? 'NGN' : 'GHS'}',
          bank ? 'Account number' : 'Phone number with country code',
          bank ? 'Bank code' : 'Network, e.g. MTN',
          'Account holder name',
        ]);
        if (w3 == null) return;
        body['amount'] = _number(w3[0]);
        body['currency'] = w3[1].toUpperCase();
        body['destination'] = w3[2];
        body['flutterwaveTransferType'] = type;
        body['flutterwaveAccountNumber'] = w3[2];
        body['flutterwaveAccountBank'] = w3[3];
        body['flutterwaveBeneficiaryName'] = w3[4];
        fresh = {
          'currency': w3[1].toUpperCase(),
          'destination': w3[2],
          'flutterwaveTransferType': type,
          'flutterwaveAccountNumber': w3[2],
          'flutterwaveAccountBank': w3[3],
          'flutterwaveBeneficiaryName': w3[4],
        };
      default:
        final knownCoin = await _pickRecipient('NOWPAYMENTS');
        if (knownCoin == null || !mounted) return;
        if (knownCoin.name.isNotEmpty) {
          final w7 = await ask(
              context, 'Withdraw to ${knownCoin.name}', ['Amount in USD']);
          if (w7 == null) return;
          body['amount'] = _number(w7[0]);
          body.addAll(knownCoin.details);
          break;
        }
        final w4 = await ask(context, 'Withdraw to crypto',
            ['Amount in USD', 'Coin, e.g. usdttrc20', 'Wallet address']);
        if (w4 == null) return;
        body['amount'] = _number(w4[0]);
        body['nowPaymentsCurrency'] = w4[1];
        body['destination'] = w4[2];
        fresh = {'nowPaymentsCurrency': w4[1], 'destination': w4[2]};
    }
    if (!mounted) return;
    if ((body['amount'] as double) <= 0) {
      toast(context, 'Enter an amount');
      return;
    }
    if (!await _confirmQuote('WITHDRAWAL', method, body['amount'] as double,
            body['currency'] as String) ||
        !mounted) {
      return;
    }
    final slot = body.values.join(':');
    final key = keys.putIfAbsent(slot, Api.newKey);
    body['reference'] = key;
    final toKeep = fresh;
    var paid = false;
    await attempt(context, () async {
      late Map<String, dynamic> r;
      await confirmed(context, () async {
        r = await WalletRepository.postWithdrawal(body, key: key);
      });
      keys.remove(slot);
      paid = true;
      if (mounted) {
        toast(context, (r['message'] ?? 'Withdrawal requested').toString());
      }
      await refresh();
    });
    if (paid && toKeep != null && mounted) await _offerSave(method, toKeep);
  }

  Future<void> send() async {
    final known = await _pickRecipient('WALLET');
    if (known == null || !mounted) return;
    final saved = known.name.isNotEmpty;
    final typed = await ask(
        context,
        saved ? 'Send to ${known.name}' : 'Send money to another wallet',
        [if (!saved) 'Their email', 'Amount in USD', 'Note (optional)']);
    if (typed == null || !mounted) return;
    final v = saved ? [known.details['email'] ?? '', ...typed] : typed;
    final amount = _number(v[1]);
    if (v[0].isEmpty || amount <= 0) {
      toast(context, 'Enter their email and an amount');
      return;
    }
    if (!await _confirmQuote('TRANSFER', 'WALLET', amount, 'USD') || !mounted) {
      return;
    }
    final slot = 'send:${v.join(':')}';
    final key = keys.putIfAbsent(slot, Api.newKey);
    var sent = false;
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
      sent = true;
      if (mounted) toast(context, 'Sent');
      await refresh();
    });
    if (sent && !saved && mounted) {
      await _offerSave('WALLET', {'email': v[0].trim()});
    }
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

  Future<void> _cards() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const _CardsSheet(),
    );
  }

  Future<void> _recipients() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => const RecipientsSheet(),
      );

  Future<void> _requests() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => RequestsSheet(onPaid: refresh),
      );

  Future<void> _topups() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => const TopupsSheet(),
      );

  Future<void> _limits() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => const LimitsSheet(),
      );

  Future<void> _notifications() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const NotificationsSheet(),
    );
    await _loadUnread();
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
      onRefresh: () async {
        await refresh();
        await _loadUnread();
      },
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: ink,
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              const Text('Available balance', style: TextStyle(color: paper)),
              Text(usd(balance),
                  style: TextStyle(
                      color: accent,
                      fontSize: 34,
                      fontWeight: FontWeight.w700)),
              if (_equivalent() != null)
                Text(_equivalent()!, style: const TextStyle(color: paper)),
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
        if (!frozen)
          ListTile(
            leading: const Icon(Icons.ac_unit),
            title: const Text('Freeze my wallet'),
            subtitle:
                const Text('Stop all money moving if you fear a break in'),
            onTap: freezeMine,
          ),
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
        ListTile(
          title: const Text('Display currency'),
          subtitle: Text('$_preferred. Your money is always kept in USD'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _setCurrency,
        ),
        ListTile(
          title: const Text('Cards'),
          subtitle: const Text('Saved cards for adding money'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _cards,
        ),
        ListTile(
          title: const Text('Recipients'),
          subtitle: const Text('People you pay often'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _recipients,
        ),
        ListTile(
          title: const Text('Requests'),
          subtitle: const Text('Ask someone to pay, or pay a code'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _requests,
        ),
        ListTile(
          title: const Text('Scheduled top-ups'),
          subtitle: const Text('Add money from your card every week or month'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _topups,
        ),
        ListTile(
          title: const Text('Spending limits'),
          subtitle: const Text('The most that can leave your wallet'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _limits,
        ),
        ListTile(
          title: const Text('Notifications'),
          subtitle: Text(unread > 0
              ? '$unread unread'
              : 'Money received, requests and top-ups'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _notifications,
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
        'kind': 'deposit',
        'id': d['id'],
        'title': 'Deposit by ${_name(d['provider'], _depositMethods)}',
        'amount': d['amount'],
        'status': d['status'],
        'at': d['createdAt'],
        'note': d['failureReason'],
      });
    }
    for (final d in await WalletRepository.getWithdrawals()) {
      rows.add({
        'kind': 'withdrawal',
        'id': d['id'],
        'title': 'Withdrawal to ${_name(d['provider'], _withdrawMethods)}',
        'amount': d['totalDebited'] ?? d['amount'],
        'status': d['status'],
        'at': d['createdAt'],
        'note': d['failureReason'],
      });
    }
    for (final t in await WalletRepository.getTransfers()) {
      final sent = t['direction'] == 'SENT';
      rows.add({
        'kind': 'transfer',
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

  static String _name(Object? provider, Map<String, String> names) {
    final p = provider.toString();
    return names[p] ?? p;
  }

  /// A payment that is still waiting can be checked with its provider, and a deposit nobody paid can be cancelled.
  Future<void> _manage(
      BuildContext context, Map<String, dynamic> r, VoidCallback reload) async {
    final deposit = r['kind'] == 'deposit';
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Check with the provider'),
            subtitle: const Text('Asks what happened to this payment'),
            onTap: () => Navigator.pop(c, 'check'),
          ),
          if (deposit)
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel this deposit'),
              subtitle: const Text('Only if you did not pay it'),
              onTap: () => Navigator.pop(c, 'cancel'),
            ),
        ]),
      ),
    );
    if (choice == null || !context.mounted) return;
    await attempt(context, () async {
      final id = r['id'];
      final Map<String, dynamic> o;
      if (choice == 'cancel') {
        o = await WalletRepository.postCancelDeposit(id);
      } else if (deposit) {
        o = await WalletRepository.postReconcileDeposit(id);
      } else {
        o = await WalletRepository.postReconcileWithdrawal(id);
      }
      final url = (o['actionUrl'] ?? '').toString();
      if (url.startsWith('http')) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
      if (context.mounted) {
        toast(context, (o['message'] ?? 'Checked').toString());
      }
      reload();
    });
  }

  @override
  Widget build(BuildContext context) => Loader(
        load: load,
        empty: 'No money has moved yet',
        searchHint: 'Search activity',
        item: (c, r, reload) {
          final waiting = r['status'].toString() == 'PENDING' &&
              r['id'] != null &&
              r['kind'] != 'transfer';
          return ListTile(
            title: Text(r['title'].toString()),
            subtitle: Text([
              r['status'],
              r['at'].toString().split('.').first.replaceFirst('T', ' '),
              if (r['note'] != null && r['note'].toString().isNotEmpty)
                r['note'],
              if (waiting) 'Tap to check',
            ].join('   ')),
            trailing: Text(usd((r['amount'] as num?) ?? 0)),
            onTap: waiting ? () => _manage(c, r, reload) : null,
          );
        },
      );
}

String _brandName(Object? brand) {
  final b = (brand ?? '').toString().toLowerCase();
  return switch (b) {
    'visa' => 'Visa',
    'mastercard' => 'Mastercard',
    'amex' => 'American Express',
    'discover' => 'Discover',
    'diners' => 'Diners Club',
    'jcb' => 'JCB',
    'unionpay' => 'UnionPay',
    '' => 'Card',
    _ => b[0].toUpperCase() + b.substring(1),
  };
}

/// The cards saved for adding money. On a sandbox server it also lists Stripe's test cards, one tap each.
class _CardsSheet extends StatefulWidget {
  const _CardsSheet();
  @override
  State<_CardsSheet> createState() => _CardsSheetState();
}

class _CardsSheetState extends State<_CardsSheet> {
  List<Map<String, dynamic>> cards = [];
  List<Map<String, dynamic>> testCards = [];
  bool loading = true;
  bool busy = false;
  String? problem;
  String? notice;
  String? waitingFor;

  @override
  void initState() {
    super.initState();
    load();
  }

  static bool _isDefault(Map<String, dynamic> c) =>
      c['default'] == true || c['isDefault'] == true;

  Future<void> load() async {
    try {
      final list = await WalletRepository.getCards();
      final mode = await WalletRepository.getCardMode();
      if (!mounted) return;
      setState(() {
        cards = [
          for (final c in list)
            if (c is Map) Map<String, dynamic>.from(c),
        ];
        testCards = [
          for (final c in (mode['testCards'] as List?) ?? const [])
            if (c is Map) Map<String, dynamic>.from(c),
        ];
        problem = null;
        loading = false;
      });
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
    await load();
  }

  Future<void> addTest(Map<String, dynamic> c) => run(() async {
        final r = await WalletRepository.postTestCard(c['key'].toString());
        return '${c['label']} saved, ending ${r['last4'] ?? ''}. It is now the card used for deposits.';
      });

  Future<void> openStripe() => run(() async {
        final r = await WalletRepository.postCardCheckout();
        waitingFor = r['sessionId']?.toString();
        await launchUrl(Uri.parse(r['url'].toString()),
            mode: LaunchMode.externalApplication);
        return 'Enter your card on Stripe, then come back and tap "I have added it".';
      });

  Future<void> checkStripe() => run(() async {
        final id = waitingFor;
        if (id == null) return '';
        final r = await WalletRepository.getCardCheckout(id);
        switch ((r['status'] ?? '').toString()) {
          case 'saved':
            waitingFor = null;
            return 'Card saved, ending ${r['last4'] ?? ''}.';
          case 'expired':
            waitingFor = null;
            return 'That card page expired. Add the card again.';
          default:
            return 'Stripe does not have the card yet. Finish the form there, then tap again.';
        }
      });

  Future<void> manage(Map<String, dynamic> c) async {
    final id = c['paymentMethodId'].toString();
    final choice =
        await _pick(context, '${_brandName(c['brand'])} ending ${c['last4']}', {
      if (!_isDefault(c)) 'default': 'Use this card for adding money',
      'remove': 'Remove this card',
    });
    if (choice == null || !mounted) return;
    if (choice == 'default') {
      await run(() async {
        await WalletRepository.putDefaultCard(id);
        return 'That card is now used for adding money.';
      });
    } else {
      await run(() async {
        await WalletRepository.deleteCard(id);
        return 'Card removed.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text('Cards', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
                'The default card is charged straight away when you add money with a card.',
                style: text.bodySmall),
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
            if (!loading && cards.isEmpty && problem == null)
              const ListTile(title: Text('No card saved yet')),
            for (final c in cards)
              ListTile(
                leading: const Icon(Icons.credit_card),
                title: Text('${_brandName(c['brand'])} ending ${c['last4']}'),
                subtitle:
                    _isDefault(c) ? const Text('Used for adding money') : null,
                trailing: const Icon(Icons.more_horiz),
                enabled: !busy,
                onTap: () => manage(c),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.add_card),
              title: const Text('Add a card on Stripe'),
              subtitle: const Text(
                  'Opens Stripe\'s own page in your browser. Card numbers never reach this app.'),
              enabled: !busy,
              onTap: openStripe,
            ),
            if (waitingFor != null)
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FilledButton(
                      onPressed: busy ? null : checkStripe,
                      child: const Text('I have added it'))),
            if (testCards.isNotEmpty) ...[
              const Divider(),
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child:
                      Text('Test cards, sandbox only', style: text.titleSmall)),
              const SizedBox(height: 4),
              Text(
                  'These are Stripe\'s test cards. No money moves. Tap one to save it. '
                  'On Stripe\'s own page you can also type 4242 4242 4242 4242 with any future date and any security code.',
                  style: text.bodySmall),
              for (final t in testCards)
                ListTile(
                  leading: const Icon(Icons.science_outlined),
                  title: Text((t['label'] ?? '').toString()),
                  subtitle: Text((t['note'] ?? '').toString()),
                  trailing: const Icon(Icons.add),
                  enabled: !busy,
                  onTap: () => addTest(t),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
