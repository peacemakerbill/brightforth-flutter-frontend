// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:flutter/foundation.dart';
import '../../../../core/ui/live_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../account/presentation/screens/protect.dart';
import '../../../../core/constants/dial_codes.dart';
import '../../../../core/intents.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/pay_logo.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../data/repositories/wallet_repository.dart';
import 'activity_detail.dart';
import 'business_form.dart';
import 'extras.dart';
import 'gateways.dart';
import 'history.dart';
import 'people_picker.dart';
import '../widgets/crypto_picker.dart';
import 'wallet_missing.dart';

/// Every balance here is in US dollars. Amounts are typed in the currency the provider uses and converted.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  int tab = 0;
  int version = 0;
  final Set<int> opened = {0};

  void pick(int i) => setState(() {
        tab = i;
        opened.add(i);
      });

  Future<void> _openCards() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => const _CardsSheet(),
      );

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedPills(
                  value: tab,
                  options: const ['Wallet', 'Gateways', 'Activity', 'History'],
                  onChanged: pick),
            ),
            Expanded(
              child: IndexedStack(index: tab, children: [
                TickerMode(enabled: tab == 0, child: _Balance(
                    key: ValueKey(version),
                    onSeeAll: () => pick(2),
                    onGateways: () => pick(1))),
                TickerMode(enabled: tab == 1, child: opened.contains(1)
                    ? GatewaysTab(
                        active: tab == 1,
                        onChanged: () => setState(() => version++),
                        onCards: _openCards)
                    : const SizedBox.shrink()),
                TickerMode(enabled: tab == 2, child: opened.contains(2)
                    ? const _Activity()
                    : const SizedBox.shrink()),
                TickerMode(enabled: tab == 3, child: opened.contains(3) ? HistoryTab() : const SizedBox.shrink()),
              ]),
            ),
          ]),
        ),
      );
}

const _depositMethods = {
  'MPESA': 'M-Pesa',
  'STRIPE': 'Stripe (card)',
  'PAYPAL': 'PayPal',
  'FLUTTERWAVE': 'Flutterwave (mobile money)',
  'NOWPAYMENTS': 'NOWPayments (crypto)',
};

const _withdrawMethods = {
  'MPESA': 'M-Pesa',
  'POCHI': 'M-Pesa Pochi la Biashara',
  'TILL': 'M-Pesa till number',
  'PAYBILL': 'M-Pesa paybill',
  'STRIPE': 'Stripe (bank account)',
  'PAYPAL': 'PayPal',
  'FLUTTERWAVE': 'Flutterwave (bank or mobile money)',
  'NOWPAYMENTS': 'NOWPayments (crypto)',
};

const _gatewayIcons = {
  'MPESA': Icons.phone_android,
  'POCHI': Icons.storefront_outlined,
  'TILL': Icons.point_of_sale,
  'PAYBILL': Icons.receipt_long_outlined,
  'STRIPE': Icons.credit_card,
  'PAYPAL': Icons.alternate_email,
  'FLUTTERWAVE': Icons.swap_horiz,
  'NOWPAYMENTS': Icons.currency_bitcoin,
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
  return pickOne<String>(context, title, [
    for (final e in options.entries)
      PickOption<String>(e.key, e.value,
          icon: _gatewayIcons[e.key],
          leading: payKey(e.key) == null ? null : PayLogo(e.key, width: 52),
          enabled: !unavailable.contains(e.key),
          note: unavailable.contains(e.key) ? 'Not set up yet' : null),
  ]);
}

/// A recipient picked from the saved ones. An empty name means the person chose to type a new one.
class _Recipient {
  const _Recipient(this.name, this.details);
  final String name;
  final Map<String, String> details;
}

double _number(String text) => double.tryParse(text.replaceAll(',', '')) ?? 0;

class _Balance extends StatefulWidget {
  const _Balance({super.key, required this.onSeeAll, required this.onGateways});
  final VoidCallback onSeeAll;
  final VoidCallback onGateways;
  @override
  State<_Balance> createState() => _BalanceState();
}

class _BalanceState extends State<_Balance> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 10);

  @override
  Future<void> liveReload() async {
    await refresh();
    await _loadUnread();
  }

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _asked());
  }

  /// Opens what a button in the assistant asked for. The person still completes and confirms it here.
  Future<void> _asked() async {
    final wanted = walletIntent.value;
    if (wanted == null || !mounted) return;
    walletIntent.value = null;
    // The wallet's details are needed by these screens.
    await refresh();
    if (!mounted) return;
    switch (wanted['action']) {
      case 'send_money':
        await send(
            startAmount: wanted['amount'] ?? '',
            note: wanted['note'] ?? '',
            recipient: wanted['recipient'] ?? '');
      case 'add_money':
        await deposit();
      case 'withdraw':
        await withdraw();
      case 'request_money':
        await _requests();
      case 'payees':
        await _recipients();
      case 'top_ups':
        await _topups();
      case 'limits':
        await _limits();
    }
  }

  int unread = 0;
  bool hide = false;
  int tick = 0;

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
    final code = await pickCurrency(context,
        available: ['USD', ...rates.keys],
        current: _preferred,
        title: 'Show my balance in');
    if (code == null || !mounted || code == _preferred) return;
    await attempt(context, () async {
      final w = await WalletRepository.putPreferredCurrency(code);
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
    final ok = await showPanel<bool>(context,
        title: switch (type) {
          'DEPOSIT' => 'Confirm the deposit',
          'TRANSFER' => 'Confirm the transfer',
          _ => 'Confirm the withdrawal',
        },
        icon: Icons.receipt_long_outlined,
        builder: (c) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final l in lines) _QuoteRow(l),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 10),
                PanelNote(note, icon: Icons.info_outline),
              ],
              const SizedBox(height: 18),
              PanelActions(
                  onConfirm: enough ? () => Navigator.pop(c, true) : null,
                  confirm: 'Confirm'),
            ]));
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

  bool get frozenByStaff => me['frozenByStaff'] == true;

  Future<void> freezeMine() async {
    final yes = await confirmPanel(context,
        title: 'Freeze your wallet?',
        message:
            'Nothing can leave or enter it until you unfreeze it. Use this if your phone or account may be in the wrong hands.',
        confirm: 'Freeze it',
        danger: true,
        icon: Icons.ac_unit);
    if (!yes || !mounted) return;
    await attempt(context, () async {
      await WalletRepository.putFreeze();
      if (mounted) toast(context, 'Your wallet is frozen');
      await refresh();
    });
  }

  Future<void> unfreezeMine() async {
    final yes = await confirmPanel(context,
        title: 'Unfreeze your wallet?',
        message:
            'Money will be able to move again. Only do this when your phone and account are safe.',
        confirm: 'Unfreeze',
        icon: Icons.lock_open_outlined);
    if (!yes || !mounted) return;
    await attempt(context, () async {
      await confirmed(context, () async {
        await WalletRepository.putUnfreeze();
      });
      if (mounted) toast(context, 'Your wallet is unfrozen');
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
        v = await askForm(
            context,
            'Add money with crypto',
            const [
              PanelField('Amount in USD', keyboard: TextInputType.numberWithOptions(decimal: true)),
              PanelField('Coin to pay in', hint: 'Choose a coin', pick: pickCoin, preview: CoinLine.new),
            ],
            icon: Icons.currency_bitcoin);
        if (v != null && v[1].isEmpty) {
          if (mounted) toast(context, 'Choose a coin');
          return;
        }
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

  Future<_Network?> _pickNetwork() =>
      pickOne<_Network>(context, 'Mobile money network', [
        for (final n in _networks)
          PickOption<_Network>(n, n.label,
              subtitle: '+${n.dialCode}, ${n.currency}',
              leading: flagFor(countryOfNumber('${n.dialCode}0000000'),
                  code: n.currency, size: 38)),
      ]);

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
      await showPanel<void>(context,
          title: method == 'NOWPAYMENTS'
              ? 'Send the payment'
              : 'Approve the payment',
          icon: method == 'NOWPAYMENTS'
              ? Icons.currency_bitcoin
              : Icons.phone_android,
          builder: (c) =>
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SelectableText(message,
                    style:
                        TextStyle(fontSize: 15.5, height: 1.5, color: strong)),
                const SizedBox(height: 18),
                PanelActions(
                    onConfirm: () => Navigator.pop(c),
                    confirm: 'Done',
                    cancel: null),
              ]));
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
      final go = await confirmPanel(context,
          title: 'Set up your bank account',
          message: linked
              ? 'Stripe has not finished checking your bank account. Finish the steps with Stripe, then come back and withdraw.'
              : 'To withdraw to a bank account you first set one up with Stripe. It takes a few minutes and is done once.',
          confirm: 'Continue',
          cancel: 'Not now',
          icon: Icons.account_balance_outlined);
      if (!go) return;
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
    final method =
        await _pick(context, 'Withdraw to', _withdrawMethods, unavailable: {
      ...noWithdraw,
      if (noWithdraw.contains('MPESA')) ...['POCHI', 'TILL', 'PAYBILL'],
    });
    if (method == null || !mounted) return;
    final body = <String, dynamic>{'provider': method, 'currency': 'USD'};
    Map<String, String>? fresh;
    BusinessDetails? keepBusiness;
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
      case 'POCHI':
        if ((me['pochiPhoneNumber'] ?? '').toString().isEmpty) {
          if (!await editPhoneNumber(context, pochi: true) || !mounted) return;
          await refresh();
        }
        if (!mounted) return;
        final w8 = await ask(
            context, 'Withdraw to Pochi la Biashara', ['Amount in USD']);
        if (w8 == null) return;
        body['amount'] = _number(w8[0]);
      case 'TILL':
      case 'PAYBILL':
        final chosen = await _pickBusiness(method);
        if (chosen == null || !mounted) return;
        final biz = chosen.$1;
        if (chosen.$2) keepBusiness = biz;
        final needAccount = !biz.till && biz.account.isEmpty;
        final w9 = await askForm(
            context,
            'Pay ${biz.organization}',
            [
              PanelField('Amount in USD',
                  keyboard: TextInputType.numberWithOptions(decimal: true)),
              if (needAccount) PanelField('Account number to pay into'),
            ],
            subtitle: biz.label,
            confirm: 'Continue',
            icon: Icons.storefront_outlined);
        if (w9 == null || !mounted) return;
        final account =
            biz.till ? '' : (biz.account.isNotEmpty ? biz.account : w9[1]);
        if (!biz.till && account.isEmpty) {
          toast(context, 'Enter the account number to pay into');
          return;
        }
        body['amount'] = _number(w9[0]);
        body['kind'] = method;
        body['number'] = biz.number;
        if (account.isNotEmpty) body['accountReference'] = account;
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
        final w4 = await askForm(
            context,
            'Withdraw to crypto',
            const [
              PanelField('Amount in USD', keyboard: TextInputType.numberWithOptions(decimal: true)),
              PanelField('Coin', hint: 'Choose a coin', pick: pickCoin, preview: CoinLine.new),
              PanelField('Wallet address'),
            ],
            subtitle: 'Check the address twice. Crypto sent to a wrong address cannot be brought back.',
            icon: Icons.currency_bitcoin);
        if (w4 == null || !mounted) return;
        if (w4[1].isEmpty || w4[2].isEmpty) {
          toast(context, 'Choose a coin and enter the wallet address');
          return;
        }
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
    if (!await _confirmQuote(
            'WITHDRAWAL',
            (method == 'POCHI' || method == 'TILL' || method == 'PAYBILL')
                ? 'MPESA'
                : method,
            body['amount'] as double,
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
        if (method == 'POCHI') {
          body.remove('provider');
          r = await WalletRepository.postPochiWithdrawal(body, key: key);
        } else if (method == 'TILL' || method == 'PAYBILL') {
          body.remove('provider');
          r = await WalletRepository.postBusinessWithdrawal(body, key: key);
        } else {
          r = await WalletRepository.postWithdrawal(body, key: key);
        }
      });
      keys.remove(slot);
      paid = true;
      if (mounted) {
        toast(context, (r['message'] ?? 'Withdrawal requested').toString());
      }
      await refresh();
    });
    if (paid && toKeep != null && mounted) await _offerSave(method, toKeep);
    final toKeepBusiness = keepBusiness;
    if (paid && toKeepBusiness != null && mounted) {
      await _offerKeepBusiness(toKeepBusiness);
    }
  }

  /// The saved till or paybill to pay, or the form for a new one. The second value is true for a new one.
  Future<(BusinessDetails, bool)?> _pickBusiness(String method) async {
    final provider = method == 'TILL' ? 'MPESA_TILL' : 'MPESA_PAYBILL';
    List<dynamic> list = const [];
    try {
      list = await WalletRepository.getPayees();
    } catch (_) {
      // Without the list the number is simply typed in.
    }
    final saved = <BusinessDetails>[];
    for (final p in list) {
      if (p is! Map || p['provider'] != provider) continue;
      final b = BusinessDetails.fromPayee(Map<String, dynamic>.from(p));
      if (b != null) saved.add(b);
    }
    if (saved.isNotEmpty) {
      if (!mounted) return null;
      final index = await pickOne<int>(context,
          method == 'TILL' ? 'Pay which till?' : 'Pay which paybill?', [
        for (var i = 0; i < saved.length; i++)
          PickOption<int>(
              i, saved[i].name.isEmpty ? saved[i].organization : saved[i].name,
              subtitle: '${saved[i].organization}, ${saved[i].label}',
              icon: Icons.storefront_outlined),
        PickOption<int>(
            -1, method == 'TILL' ? 'A different till' : 'A different paybill',
            icon: Icons.add),
      ]);
      if (index == null || !mounted) return null;
      if (index >= 0) return (saved[index], false);
    }
    if (!mounted) return null;
    final b = await showBusinessForm(context,
        kind: method, lockKind: true, confirm: 'Continue');
    return b == null ? null : (b, true);
  }

  /// After a payment to a new till or paybill, offers to keep it for next time.
  Future<void> _offerKeepBusiness(BusinessDetails b) async {
    final yes = await confirmPanel(context,
        title: 'Keep ${b.organization}?',
        message:
            'Save this ${b.till ? 'till' : 'paybill'} so you can pay it again in two taps.',
        confirm: 'Save',
        cancel: 'Not now',
        icon: Icons.bookmark_add_outlined);
    if (!yes || !mounted) return;
    final name = b.organization.length > 40
        ? b.organization.substring(0, 40)
        : b.organization;
    await attempt(context, () async {
      await WalletRepository.postPayee(
          {'name': name, 'provider': b.provider, 'details': b.details});
      if (mounted) toast(context, 'Saved under Payment gateways');
    });
  }

  Future<void> send(
      {String startAmount = '', String note = '', String recipient = ''}) async {
    final who = await pickWalletPerson(context,
        title: recipient.isEmpty
            ? 'Send money to'
            : 'Send money to (you asked for $recipient)');
    if (who == null || !mounted) return;
    final typed = await askForm(
        context,
        'Send to ${who.name}',
        [
          PanelField('Amount in USD',
              initial: startAmount,
              keyboard: TextInputType.numberWithOptions(decimal: true)),
          PanelField('Note',
              hint: 'Optional, they will see it', initial: note),
        ],
        subtitle: who.line,
        confirm: 'Continue',
        icon: Icons.north_east);
    if (typed == null || !mounted) return;
    final amount = _number(typed[0]);
    if (amount <= 0) {
      toast(context, 'Enter an amount');
      return;
    }
    if (!await _confirmQuote('TRANSFER', 'WALLET', amount, 'USD') || !mounted) {
      return;
    }
    final slot = 'send:${who.key}:${typed.join(':')}';
    final key = keys.putIfAbsent(slot, Api.newKey);
    var sent = false;
    await attempt(context, () async {
      await confirmed(context, () async {
        await WalletRepository.postTransfer({
          if (who.userId != null)
            'recipientUserId': who.userId
          else
            'recipientAccountNumber': who.email,
          'amount': amount,
          if (typed[1].isNotEmpty) 'description': typed[1],
          'reference': key,
        }, key: key);
      });
      keys.remove(slot);
      sent = true;
      if (mounted) toast(context, 'Sent to ${who.name}');
      await refresh();
    });
    if (sent && who.typed && who.name == who.email && mounted) {
      await _offerSave('WALLET', {'email': who.email.trim()});
    }
  }

  Future<bool> _setMpesaPhone() async {
    final saved = await editPhoneNumber(context,
        pochi: false, initial: (me['mpesaPhoneNumber'] ?? '').toString());
    if (saved && mounted) await refresh();
    return saved;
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

  /// Which gateways already have something saved, or what can be connected.
  String get _gatewaySummary {
    bool has(String k) => (me[k] ?? '').toString().isNotEmpty;
    final names = <String>[
      if (has('mpesaPhoneNumber')) 'M-Pesa',
      if (has('pochiPhoneNumber')) 'Pochi la Biashara',
      if (me['hasPaypalConnected'] == true || has('paypalEmail')) 'PayPal',
      if (me['hasSavedCard'] == true) 'Stripe',
    ];
    return names.isEmpty
        ? 'M-Pesa, PayPal, Stripe, Flutterwave and NOWPayments'
        : names.join(', ');
  }

  Widget balanceCard() {
    final amount = hide ? '****' : _grouped(balance);
    final equivalent = hide ? null : _equivalent();
    final account = me['accountNumber']?.toString();
    final soft = paper.withValues(alpha: 0.72);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: const Color(0xFF1C1C26),
      ),
      child: Stack(children: [
        Positioned(
          right: -50,
          top: -60,
          child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: coral.withValues(alpha: 0.18))),
        ),
        Positioned(
          right: 50,
          bottom: -80,
          child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05))),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 18, 18, 22),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('Available balance',
                    style: TextStyle(
                        color: soft,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: hide ? 'Show balance' : 'Hide balance',
                icon: Icon(
                    hide
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: soft,
                    size: 20),
                onPressed: () => setState(() => hide = !hide),
              ),
            ]),
            const SizedBox(height: 2),
            Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('USD',
                      style: TextStyle(
                          color: soft,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(amount,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 46,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1)),
                    ),
                  ),
                ]),
            if (equivalent != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(equivalent, style: TextStyle(color: soft)),
              ),
            const SizedBox(height: 22),
            Row(children: [
              if (account != null && account.isNotEmpty)
                Flexible(
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.1),
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () async {
                        await Clipboard.setData(ClipboardData(text: account));
                        if (mounted) toast(context, 'Account copied');
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                            child: Text(account,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 13)),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.copy, size: 14, color: soft),
                        ]),
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              if (frozen)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: Colors.lightBlueAccent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20)),
                  child: const Text('Frozen',
                      style: TextStyle(
                          color: Colors.lightBlueAccent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700)),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (problem != null) {
      final said = problem!.toLowerCase();
      final staff = const ['ADMIN', 'FINANCE'].contains(Api.user['role']);
      if (me.isEmpty &&
          (staff ||
              (said.contains('wallet') &&
                  (said.contains('not found') ||
                      said.contains('no wallet') ||
                      said.contains('not exist'))))) {
        return WalletMissing(onCreated: refresh);
      }
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(problem!, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                PillButton('Try again', onTap: refresh),
              ])));
    }
    return RefreshIndicator(
      onRefresh: () async {
        setState(() => tick++);
        await refresh();
        await _loadUnread();
      },
      child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            balanceCard(),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child:
                      _Action(Icons.add, 'Add money', deposit, primary: true)),
              Expanded(child: _Action(Icons.south_west, 'Withdraw', withdraw)),
              Expanded(child: _Action(Icons.north_east, 'Send', send)),
              Expanded(
                  child: _Action(
                      Icons.request_quote_outlined, 'Request', _requests)),
            ]),
            if (frozen)
              _FrozenBanner(byStaff: frozenByStaff, onUnfreeze: unfreezeMine),
            _heading('Recent activity',
                trailing: TextButton(
                    onPressed: widget.onSeeAll, child: const Text('See all'))),
            _Recent(key: ValueKey('$tick-$balance'), onChanged: refresh),
            _heading('Payment gateways'),
            _Group([
              InkWell(
                onTap: widget.onGateways,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Wrap(spacing: 8, runSpacing: 8, children: [
                          PayLogo('mpesa', width: 60),
                          PayLogo('paypal', width: 60),
                          PayLogo('stripe', width: 60),
                          PayLogo('flutterwave', width: 60),
                          PayLogo('nowpayments', width: 60),
                        ]),
                        const SizedBox(height: 12),
                        Text('Connect your accounts',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: strong)),
                        const SizedBox(height: 2),
                        Text(_gatewaySummary, style: TextStyle(fontSize: 13, color: inkMuted)),
                      ]),
                    ),
                    Icon(Icons.chevron_right, color: inkMuted),
                  ]),
                ),
              ),
            ]),
            _heading('Manage'),
            _Group([
              _Row(Icons.people_outline, 'Recipients', 'People you pay often',
                  onTap: _recipients),
              _Row(Icons.request_page_outlined, 'Requests',
                  'Ask someone to pay, or pay a code',
                  onTap: _requests),
              _Row(Icons.autorenew, 'Scheduled top-ups',
                  'Add money from your card every week or month',
                  onTap: _topups),
            ]),
            _heading('Preferences and safety'),
            _Group([
              _Row(Icons.currency_exchange, 'Display currency',
                  '$_preferred. Your money is always kept in USD',
                  onTap: _setCurrency),
              _Row(Icons.speed, 'Spending limits',
                  'The most that can leave your wallet',
                  onTap: _limits),
              _Row(
                  Icons.notifications_none,
                  'Notifications',
                  unread > 0
                      ? '$unread unread'
                      : 'Money received, requests and top-ups',
                  onTap: _notifications,
                  trailing: unread > 0
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(12)),
                          child: Text('$unread',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700)))
                      : null),
              if (!frozen)
                _Row(Icons.ac_unit, 'Freeze my wallet',
                    'Stop all money moving if you fear a break in',
                    onTap: freezeMine, danger: true)
              else if (!frozenByStaff)
                _Row(Icons.lock_open_outlined, 'Unfreeze my wallet',
                    'Let money move again',
                    onTap: unfreezeMine),
            ]),
          ]),
    );
  }
}

String _providerName(Object? provider, Map<String, String> names) {
  final p = provider.toString();
  return names[p] ?? p;
}

/// Every deposit, withdrawal and transfer as one list of rows, newest first.
Future<List<Map<String, dynamic>>> _loadActivity() async {
  final rows = <Map<String, dynamic>>[];
  for (final d in await WalletRepository.getDeposits()) {
    rows.add({
      'kind': 'deposit',
      'id': d['id'],
      'raw': d,
      'provider': _providerName(d['provider'], _depositMethods),
      'title': 'Deposit by ${_providerName(d['provider'], _depositMethods)}',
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
      'raw': d,
      'provider': _providerName(d['provider'], _withdrawMethods),
      'title':
          'Withdrawal to ${_providerName(d['provider'], _withdrawMethods)}',
      'amount': d['totalDebitedUsd'] ?? d['totalDebited'] ?? d['amount'],
      'status': d['status'],
      'at': d['createdAt'],
      'note': d['failureReason'],
    });
  }
  for (final t in await WalletRepository.getTransfers()) {
    final sent = t['direction'] == 'SENT';
    rows.add({
      'kind': 'transfer',
      'raw': t,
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

const _activityKinds = {
  'all': 'All types',
  'deposit': 'Deposits',
  'withdrawal': 'Withdrawals',
  'transfer': 'Transfers',
};

const _activityStatuses = {
  'all': 'Any status',
  'done': 'Completed',
  'pending': 'Pending',
  'failed': 'Failed',
};

const _activityPeriods = {
  'all': 'Any time',
  '7': 'Last 7 days',
  '30': 'Last 30 days',
  '90': 'Last 90 days',
};

String _statusClass(Object? status) {
  final s = status.toString().toUpperCase();
  if (const ['COMPLETED', 'SUCCESS', 'SUCCEEDED', 'DONE'].contains(s)) {
    return 'done';
  }
  if (const ['FAILED', 'CANCELLED', 'REJECTED', 'EXPIRED'].contains(s)) {
    return 'failed';
  }
  return 'pending';
}

String _dayHeading(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(d.year, d.month, d.day);
  final gap = today.difference(that).inDays;
  if (gap == 0) return 'Today';
  if (gap == 1) return 'Yesterday';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  final year = d.year == now.year ? '' : ' ${d.year}';
  return '${d.day} ${months[d.month - 1]}$year';
}

/// Every payment that has moved, with a search box and filters for the type, the status and the time.
class _Activity extends StatefulWidget {
  const _Activity();
  @override
  State<_Activity> createState() => _ActivityState();
}

class _ActivityState extends State<_Activity> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 12);

  @override
  Future<void> liveReload() => load();

  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? problem;
  String query = '';
  String kind = 'all';
  String status = 'all';
  String period = 'all';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final all = await _loadActivity();
      if (!mounted) return;
      setState(() {
        rows = all;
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

  bool get filtered => kind != 'all' || status != 'all' || period != 'all';

  List<Map<String, dynamic>> get shown {
    final cutoff = period == 'all'
        ? null
        : DateTime.now().subtract(Duration(days: int.parse(period)));
    return [
      for (final r in rows)
        if ((kind == 'all' || r['kind'] == kind) &&
            (status == 'all' || _statusClass(r['status']) == status) &&
            (cutoff == null ||
                (DateTime.tryParse('${r['at']}')?.isAfter(cutoff) ?? false)) &&
            matchesSearch({...r}..remove('raw'), query))
          r,
    ];
  }

  Widget list(List<Map<String, dynamic>> items) {
    final children = <Widget>[];
    String? last;
    for (final r in items) {
      final at = DateTime.tryParse('${r['at']}')?.toLocal();
      final heading = at == null ? 'Earlier' : _dayHeading(at);
      if (heading != last) {
        last = heading;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Text(heading,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: inkMuted)),
        ));
      }
      final waiting = r['status'].toString() == 'PENDING' &&
          r['id'] != null &&
          r['kind'] != 'transfer';
      children.add(_ActivityTile(r,
          waiting: waiting,
          onTap: () => showActivityDetail(context, r, onChanged: load)));
      children
          .add(Divider(height: 1, thickness: 1, indent: 90, color: inkLine));
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 40),
      children: children,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = shown;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: LiveSearch(
            hint: 'Search by name, provider, amount or status',
            delay: const Duration(milliseconds: 150),
            onQuery: (q) => setState(() => query = q)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: FilterBar(
          onClear: filtered
              ? () => setState(() {
                    kind = 'all';
                    status = 'all';
                    period = 'all';
                  })
              : null,
          children: [
            FilterPill<String>(
                label: 'Type',
                icon: Icons.swap_vert,
                value: kind,
                options: _activityKinds,
                onChanged: (v) => setState(() => kind = v)),
            FilterPill<String>(
                label: 'Status',
                icon: Icons.flag_outlined,
                value: status,
                options: _activityStatuses,
                onChanged: (v) => setState(() => status = v)),
            FilterPill<String>(
                label: 'Time',
                icon: Icons.schedule,
                value: period,
                options: _activityPeriods,
                onChanged: (v) => setState(() => period = v)),
          ],
        ),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: loading
            ? const Center(child: BrandSpinner())
            : RefreshIndicator(
                onRefresh: load,
                child: problem != null
                    ? ListView(children: [
                        EmptyState(problem!, icon: Icons.cloud_off_outlined)
                      ])
                    : items.isEmpty
                        ? ListView(children: [
                            if (rows.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 40),
                                child: SvgPicture.asset('assets/illustrations/no-activity.svg', height: 120),
                              ),
                            EmptyState(
                                rows.isEmpty
                                    ? 'No money has moved yet'
                                    : 'Nothing matches your search and filters',
                                icon: Icons.receipt_long_outlined)
                          ])
                        : list(items),
              ),
      ),
    ]);
  }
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

class _CardsSheetState extends State<_CardsSheet> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 20);

  @override
  Future<void> liveReload() => load();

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
        return 'Enter your card on the page that opened, then come back and tap "I have added it".';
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
            return 'The card is not saved yet. Finish the form on the card page, then tap again.';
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
                leading: PayLogo(c['brand'], width: 52, fallback: Icons.credit_card),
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

const _positive = Color(0xFF1B8F5A);
const _negative = Color(0xFFC53030);

/// 12345.6 as 12,345.60
String _grouped(num v) {
  final parts = v.abs().toStringAsFixed(2).split('.');
  final whole = parts[0];
  final b = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) b.write(',');
    b.write(whole[i]);
  }
  return '${v < 0 ? '-' : ''}$b.${parts[1]}';
}

Widget _heading(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 0, 8),
      child: Row(children: [
        Expanded(
          child: Text(text,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: strong)),
        ),
        if (trailing != null) trailing,
      ]),
    );

/// A round button with its name under it.
class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onTap, {this.primary = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: primary ? mineBubble : tint),
              child:
                  Icon(icon, color: primary ? Colors.white : strong, size: 24),
            ),
            const SizedBox(height: 8),
            Text(label,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: strong)),
          ]),
        ),
      );
}

/// Rows in one rounded card, with a thin line between them.
class _Group extends StatelessWidget {
  const _Group(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: inkLine)),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, indent: 70, color: inkLine),
            children[i],
          ],
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.title, this.subtitle,
      {this.onTap, this.trailing, this.danger = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: danger ? _negative.withValues(alpha: 0.1) : tint),
              child: Icon(icon, size: 20, color: danger ? _negative : strong),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: danger ? _negative : strong)),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!,
                            style: TextStyle(fontSize: 13, color: inkMuted)),
                      ),
                  ]),
            ),
            trailing ?? Icon(Icons.chevron_right, color: inkMuted),
          ]),
        ),
      );
}

/// One payment: what it was, when, and how much, in green when money came in.
class _ActivityTile extends StatelessWidget {
  const _ActivityTile(this.r, {this.waiting = false, this.onTap});
  final Map<String, dynamic> r;
  final bool waiting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = r['title'].toString();
    final incoming = r['kind'] == 'deposit' ||
        (r['kind'] == 'transfer' && title.startsWith('Received'));
    final status = r['status'].toString().toUpperCase();
    final done =
        const ['COMPLETED', 'SUCCESS', 'SUCCEEDED', 'DONE'].contains(status);
    final failed =
        const ['FAILED', 'CANCELLED', 'REJECTED', 'EXPIRED'].contains(status);
    final amount = (r['amount'] as num?) ?? 0;
    final note = (r['note'] ?? '').toString();
    final detail = [
      ago(r['at']),
      if (!done) status.toLowerCase(),
      if (failed && note.isNotEmpty) friendlyReason(note),
      if (waiting) 'tap to check',
    ].where((s) => s.isNotEmpty).join(', ');
    final tone = failed ? inkMuted : (incoming ? _positive : strong);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(children: [
          if (payKey(r['provider']) != null)
            PayBadge(r['provider'], incoming: incoming)
          else
            Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: incoming ? _positive.withValues(alpha: 0.12) : tint),
            child: Icon(incoming ? Icons.south_west : Icons.north_east,
                size: 20, color: incoming ? _positive : strong),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: strong)),
              const SizedBox(height: 2),
              Text(detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13, color: failed ? _negative : inkMuted)),
            ]),
          ),
          const SizedBox(width: 10),
          Text('${incoming ? '+' : '-'}${_grouped(amount)}',
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: tone,
                  decoration: failed ? TextDecoration.lineThrough : null)),
        ]),
      ),
    );
  }
}

/// The last few payments, shown on the wallet page itself.
class _Recent extends StatefulWidget {
  const _Recent({super.key, required this.onChanged});
  final Future<void> Function() onChanged;
  @override
  State<_Recent> createState() => _RecentState();
}

class _RecentState extends State<_Recent> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 12);

  @override
  Future<void> liveReload() async {
    final next = await _loadActivity();
    // A finished future, so the list is swapped without showing a spinner.
    if (mounted) setState(() => rows = SynchronousFuture(next));
  }

  late Future<List<dynamic>> rows = _loadActivity();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
        future: rows,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
                height: 90, child: Center(child: BrandSpinner()));
          }
          final list = snap.data ?? const [];
          if (snap.hasError || list.isEmpty) {
            return _Group([
              Padding(
                padding: const EdgeInsets.all(26),
                child: Center(
                  child: Text(
                      snap.hasError
                          ? 'Could not load your activity. Pull down to try again.'
                          : 'No money has moved yet. Add money to get started.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: inkMuted, height: 1.4)),
                ),
              ),
            ]);
          }
          return _Group([
            for (final r in list.take(4))
              _ActivityTile(Map<String, dynamic>.from(r as Map),
                  onTap: () => showActivityDetail(
                      context, Map<String, dynamic>.from(r),
                      onChanged: widget.onChanged)),
          ]);
        },
      );
}

/// What the wallet page shows while the wallet is frozen. The owner can lift a freeze they made themselves.
class _FrozenBanner extends StatelessWidget {
  const _FrozenBanner({required this.byStaff, required this.onUnfreeze});
  final bool byStaff;
  final VoidCallback onUnfreeze;

  @override
  Widget build(BuildContext context) {
    final blue = Colors.lightBlueAccent;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
          color: blue.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: blue.withValues(alpha: 0.4))),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              shape: BoxShape.circle, color: blue.withValues(alpha: 0.25)),
          child: Icon(Icons.ac_unit, color: strong, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Wallet frozen',
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 15, color: strong)),
            const SizedBox(height: 2),
            Text(
                byStaff
                    ? 'Support froze this wallet. Contact support to have it unfrozen.'
                    : 'Money cannot move until you unfreeze it.',
                style:
                    TextStyle(color: inkMuted, height: 1.35, fontSize: 13.5)),
          ]),
        ),
        if (!byStaff) ...[
          const SizedBox(width: 10),
          PillButton('Unfreeze',
              icon: Icons.lock_open_outlined, onTap: onUnfreeze),
        ],
      ]),
    );
  }
}

/// One line of a quote: the name on the left, the figure on the right.
class _QuoteRow extends StatelessWidget {
  const _QuoteRow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final i = text.indexOf(': ');
    if (i < 0) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text,
            style: TextStyle(
                color: _negative, fontWeight: FontWeight.w600, height: 1.4)),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: Text(text.substring(0, i),
                style: TextStyle(color: inkMuted, fontSize: 14.5))),
        const SizedBox(width: 12),
        Flexible(
          child: Text(text.substring(i + 2),
              textAlign: TextAlign.right,
              style: TextStyle(
                  color: strong, fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}
