// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import '../../../../core/ui/live_refresh.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/pay_logo.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/phone_input.dart';
import '../../data/repositories/wallet_repository.dart';
import 'business_form.dart';
import '../widgets/crypto_picker.dart';
import 'wallet_missing.dart';

const _green = Color(0xFF1B8F5A);

/// The accounts a person connects to add money and to withdraw it, one card for each payment gateway by its own name.
class GatewaysTab extends StatefulWidget {
  const GatewaysTab(
      {super.key,
      required this.active,
      required this.onChanged,
      required this.onCards});

  /// True while this tab is the one on screen, so it can refresh when it comes back.
  final bool active;

  /// Called after anything here changes, so the wallet tab picks it up.
  final VoidCallback onChanged;
  final Future<void> Function() onCards;

  @override
  State<GatewaysTab> createState() => _GatewaysTabState();
}

class _GatewaysTabState extends State<GatewaysTab> with LiveRefresh {
  @override
  Duration get liveEvery => const Duration(seconds: 30);

  @override
  Future<void> liveReload() => load();

  Map<String, dynamic> me = {};
  Map<String, dynamic> bank = {};
  Map<String, dynamic> cardMode = {};
  Set<String> off = {};
  List<Map<String, dynamic>> payees = [];
  bool loading = true;
  String? problem;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(GatewaysTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) load();
  }

  Future<T?> _soft<T>(Future<T> f) async {
    try {
      return await f;
    } catch (_) {
      return null;
    }
  }

  Future<void> load() async {
    Map<String, dynamic>? w;
    String? said;
    try {
      w = await WalletRepository.getWallet();
    } catch (e) {
      said = Api.message(e);
    }
    final rest = await Future.wait(<Future<Object?>>[
      _soft(WalletRepository.getProviders()),
      _soft(WalletRepository.getStripeConnectAccount()),
      _soft(WalletRepository.getCardMode()),
      _soft(WalletRepository.getPayees()),
    ]);
    if (!mounted) return;
    final prov = rest[0] as Map<String, dynamic>?;
    final unavailable = <String>{};
    for (final x in (prov?['providers'] as List?) ?? const []) {
      if (x is Map && x['deposit'] != true && x['withdraw'] != true) {
        unavailable.add(x['provider'].toString());
      }
    }
    setState(() {
      me = w ?? {};
      problem = said;
      bank = (rest[1] as Map<String, dynamic>?) ?? {};
      cardMode = (rest[2] as Map<String, dynamic>?) ?? {};
      off = unavailable;
      payees = [
        for (final p in (rest[3] as List<dynamic>?) ?? const [])
          if (p is Map) Map<String, dynamic>.from(p),
      ];
      loading = false;
    });
  }

  void changed() {
    widget.onChanged();
    load();
  }

  String _text(String key) => (me[key] ?? '').toString();

  // ---------------------------------------------------------------- M-Pesa

  Future<void> _phone(bool pochi) async {
    final saved = await editPhoneNumber(context,
        pochi: pochi,
        initial: _text(pochi ? 'pochiPhoneNumber' : 'mpesaPhoneNumber'));
    if (saved && mounted) changed();
  }

  Future<void> _removePhone(bool pochi) async {
    final yes = await confirmPanel(context,
        title:
            pochi ? 'Remove your Pochi number?' : 'Remove your M-Pesa number?',
        message: pochi
            ? 'You will not be able to withdraw to Pochi la Biashara until you add a number again.'
            : 'You will not be able to add money or withdraw by M-Pesa until you add a number again.',
        confirm: 'Remove',
        danger: true,
        icon: Icons.delete_outline);
    if (!yes || !mounted) return;
    await attempt(context, () async {
      if (pochi) {
        await WalletRepository.deletePochiPhone();
      } else {
        await WalletRepository.deleteMpesaPhone();
      }
      if (mounted) toast(context, 'Number removed');
      changed();
    });
  }

  // ---------------------------------------------------------------- PayPal

  bool get _paypalLinked => me['hasPaypalConnected'] == true;

  Future<void> _paypalConnect() async {
    final Map<String, dynamic> r;
    try {
      r = await WalletRepository.postPaypalLink();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
      return;
    }
    final url = (r['approveUrl'] ?? '').toString();
    final id = (r['setupTokenId'] ?? '').toString();
    if (!url.startsWith('http') || id.isEmpty) {
      if (mounted) toast(context, 'PayPal did not return a page to approve.');
      return;
    }
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!mounted) return;
    final done = await confirmPanel(context,
        title: 'Approve it on PayPal',
        message:
            'Sign in on the PayPal page that just opened and approve the link. When you have done that, come back here and tap the button below.',
        confirm: 'I have approved it',
        cancel: 'Not yet',
        icon: Icons.open_in_new);
    if (!done || !mounted) return;
    await attempt(context, () async {
      await WalletRepository.postPaypalLinkConfirm(id);
      if (mounted) toast(context, 'PayPal account connected');
      changed();
    });
  }

  Future<void> _paypalDisconnect() async {
    final yes = await confirmPanel(context,
        title: 'Disconnect PayPal?',
        message:
            'Your wallet will stop using ${_text('paypalConnectedEmail')} for deposits. This does not remove the approval on PayPal itself.',
        confirm: 'Disconnect',
        danger: true,
        icon: Icons.link_off);
    if (!yes || !mounted) return;
    await attempt(context, () async {
      await WalletRepository.putPaypalDisconnect();
      if (mounted) toast(context, 'PayPal disconnected');
      changed();
    });
  }

  Future<void> _paypalEmail() async {
    final v = await askForm(
        context,
        _text('paypalEmail').isEmpty
            ? 'Add a PayPal email'
            : 'Change your PayPal email',
        [
          PanelField('PayPal email address',
              hint: 'name@example.com',
              keyboard: TextInputType.emailAddress,
              icon: Icons.alternate_email,
              initial: _text('paypalEmail')),
        ],
        subtitle: 'Withdrawals to PayPal are sent to this address.',
        confirm: 'Save',
        icon: Icons.alternate_email);
    if (v == null || v[0].isEmpty || !mounted) return;
    if (!v[0].contains('@')) {
      toast(context, 'That does not look like an email address');
      return;
    }
    await attempt(context, () async {
      await WalletRepository.putPaypalEmail(v[0]);
      if (mounted) toast(context, 'PayPal email saved');
      changed();
    });
  }

  // ---------------------------------------------------------------- Stripe

  bool get _testCards => cardMode['simulationAvailable'] == true;
  bool get _bankLinked => bank['linked'] == true;

  String _bankLine() {
    if (!_bankLinked) return 'Not connected';
    final parts = [
      if ('${bank['bankName'] ?? ''}'.isNotEmpty) '${bank['bankName']}',
      if ('${bank['bankLast4'] ?? ''}'.isNotEmpty)
        'ending ${bank['bankLast4']}',
      if (bank['payoutsEnabled'] != true) 'waiting for Stripe to approve it',
    ];
    return parts.isEmpty ? 'Connected' : parts.join(', ');
  }

  Future<void> _addTestCard() async {
    final cards = [
      for (final c in (cardMode['testCards'] as List?) ?? const [])
        if (c is Map) Map<String, dynamic>.from(c),
    ];
    if (cards.isEmpty) {
      toast(context, 'There are no test cards on this server');
      return;
    }
    final key = await pickOne<String>(
        context,
        'Add a test card',
        [
          for (final c in cards)
            PickOption<String>(c['key'].toString(), c['label'].toString(),
                subtitle: (c['note'] ?? '').toString(),
                icon: Icons.credit_card),
        ],
        subtitle:
            'Stripe test cards for trying deposits. No real money is charged.',
        icon: Icons.science_outlined);
    if (key == null || !mounted) return;
    await attempt(context, () async {
      final r = await WalletRepository.postTestCard(key);
      if (mounted) {
        toast(context,
            'Test card saved, ending ${r['last4'] ?? ''}. It is now used for deposits.');
      }
      changed();
    });
  }

  Future<void> _bankConnect() async {
    final Map<String, dynamic> r;
    try {
      r = await WalletRepository.postStripeConnectLink();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
      return;
    }
    final url = (r['onboardingUrl'] ?? '').toString();
    if (!url.startsWith('http')) {
      if (mounted) toast(context, 'Stripe did not return a page to open.');
      return;
    }
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!mounted) return;
    final done = await confirmPanel(context,
        title: 'Finish on Stripe',
        message:
            'Add your bank details on the Stripe page that just opened. When you are finished, come back and tap the button below so your wallet can check the result.',
        confirm: 'I have finished',
        cancel: 'Later',
        icon: Icons.account_balance_outlined);
    if (!done || !mounted) return;
    await _bankRefresh();
  }

  Future<void> _bankRefresh() async {
    await attempt(context, () async {
      final r = await WalletRepository.postStripeConnectRefresh();
      if (mounted) {
        toast(
            context,
            r['payoutsEnabled'] == true
                ? 'Your bank account is ready for withdrawals'
                : 'Stripe is still checking your details');
      }
      changed();
    });
  }

  Future<void> _bankDisconnect() async {
    final yes = await confirmPanel(context,
        title: 'Disconnect your bank account?',
        message:
            'You will need to connect an account again before you can withdraw through Stripe.',
        confirm: 'Disconnect',
        danger: true,
        icon: Icons.link_off);
    if (!yes || !mounted) return;
    await attempt(context, () async {
      await WalletRepository.deleteStripeConnect();
      if (mounted) toast(context, 'Bank account disconnected');
      changed();
    });
  }

  // ------------------------------------------------- saved payout recipients

  List<Map<String, dynamic>> _of(String provider) => [
        for (final p in payees)
          if (p['provider'] == provider) p,
      ];

  Map<String, String> _details(Map<String, dynamic> p) => {
        for (final e in ((p['details'] as Map?) ?? const {}).entries)
          e.key.toString(): '${e.value}',
      };

  String _describe(Map<String, dynamic> p) {
    final d = _details(p);
    if (p['provider'] == 'MPESA_TILL' || p['provider'] == 'MPESA_PAYBILL') {
      final org = d['organizationName'] ?? '';
      final account = d['accountReference'] ?? '';
      final what = p['provider'] == 'MPESA_TILL'
          ? 'Till ${d['number']}'
          : 'Paybill ${d['number']}${account.isEmpty ? '' : ', account $account'}';
      return org.isEmpty ? what : '$org, $what';
    }
    if (p['provider'] == 'NOWPAYMENTS') {
      final addr = d['destination'] ?? '';
      final short = addr.length > 14
          ? '${addr.substring(0, 6)}...${addr.substring(addr.length - 6)}'
          : addr;
      return '${(d['nowPaymentsCurrency'] ?? '').toUpperCase()}, $short';
    }
    final kind = d['flutterwaveTransferType'] == 'BANK'
        ? 'Bank account'
        : 'Mobile money';
    return '$kind, ${d['currency'] ?? ''}, ${d['flutterwaveAccountNumber'] ?? d['destination'] ?? ''}';
  }

  Future<void> _savePayee(
      String name, String provider, Map<String, String> details) async {
    await attempt(context, () async {
      await WalletRepository.postPayee(
          {'name': name, 'provider': provider, 'details': details});
      if (mounted) toast(context, 'Saved');
      changed();
    });
  }

  Future<void> _addFlutterwave(bool bankAccount) async {
    final v = await askForm(
        context,
        bankAccount ? 'Add a bank account' : 'Add a mobile money number',
        [
          PanelField('Name for this recipient',
              hint: bankAccount ? 'e.g. My Lagos account' : 'e.g. My MTN line',
              capitalize: TextCapitalization.words),
          PanelField('Currency',
              hint: bankAccount ? 'e.g. NGN' : 'e.g. GHS',
              capitalize: TextCapitalization.characters),
          PanelField(
              bankAccount ? 'Account number' : 'Phone number with country code',
              keyboard: bankAccount ? TextInputType.number : TextInputType.phone),
          PanelField(bankAccount ? 'Bank code' : 'Network',
              hint: bankAccount ? null : 'e.g. MTN',
              capitalize: TextCapitalization.characters),
          PanelField('Account holder name',
              capitalize: TextCapitalization.words),
        ],
        subtitle:
            'Saved for Flutterwave withdrawals, so you only type it once.',
        confirm: 'Save',
        icon: bankAccount ? Icons.account_balance_outlined : Icons.smartphone);
    if (v == null || !mounted) return;
    if (v.take(4).any((x) => x.isEmpty)) {
      toast(context, 'Fill in every box except the holder name');
      return;
    }
    await _savePayee(v[0], 'FLUTTERWAVE', {
      'currency': v[1].toUpperCase(),
      'destination': v[2],
      'flutterwaveTransferType': bankAccount ? 'BANK' : 'MOBILE_MONEY',
      'flutterwaveAccountNumber': v[2],
      'flutterwaveAccountBank': v[3],
      if (v[4].isNotEmpty) 'flutterwaveBeneficiaryName': v[4],
    });
  }

  Future<void> _addBusiness(String kind) async {
    final b = await showBusinessForm(context, kind: kind);
    if (b == null || !mounted) return;
    final name = b.name.isEmpty ? b.organization : b.name;
    await _savePayee(name, b.provider, b.details);
  }

  Future<void> _addCrypto() async {
    final v = await askForm(
        context,
        'Add a crypto address',
        [
          PanelField('Name for this address',
              hint: 'e.g. My exchange', capitalize: TextCapitalization.words),
          PanelField('Coin', hint: 'Choose a coin', pick: pickCoin, preview: CoinLine.new),
          PanelField('Wallet address'),
        ],
        subtitle:
            'Check the address twice. Crypto sent to a wrong address cannot be brought back.',
        confirm: 'Save',
        icon: Icons.currency_bitcoin);
    if (v == null || !mounted) return;
    if (v.any((x) => x.isEmpty)) {
      toast(context, 'Fill in every box');
      return;
    }
    await _savePayee(v[0], 'NOWPAYMENTS',
        {'nowPaymentsCurrency': v[1].toLowerCase(), 'destination': v[2]});
  }

  Future<void> _removePayee(Map<String, dynamic> p) async {
    final yes = await confirmPanel(context,
        title: 'Remove ${p['name']}?',
        message: 'You can add it again later.',
        confirm: 'Remove',
        danger: true,
        icon: Icons.delete_outline);
    if (!yes || !mounted) return;
    await attempt(context, () async {
      await WalletRepository.deletePayee('${p['id']}');
      if (mounted) toast(context, 'Removed');
      changed();
    });
  }

  // ------------------------------------------------------------------ build

  Widget _recipients(String provider) {
    final list = _of(provider);
    return Column(children: [
      for (final p in list) ...[
        _Line(p['name'].toString(), _describe(p), actions: [
          _Mini('Remove', () => _removePayee(p), danger: true),
        ]),
        _gap(),
      ],
    ]);
  }

  Widget _gap() => Divider(height: 1, thickness: 1, color: inkLine);

  @override
  Widget build(BuildContext context) {
    if (loading) return Center(child: BrandSpinner());
    if (me.isEmpty) {
      return WalletMissing(message: problem, onCreated: changed);
    }
    final mpesa = _text('mpesaPhoneNumber');
    final pochi = _text('pochiPhoneNumber');
    final paypalEmail = _text('paypalEmail');
    final cardLine = me['hasSavedCard'] == true
        ? '${_text('cardBrand').isEmpty ? 'Card' : _text('cardBrand')} ending ${_text('cardLast4')}'
        : 'No card saved yet';
    final flutterwave = _of('FLUTTERWAVE');
    final crypto = _of('NOWPAYMENTS');
    final tills = _of('MPESA_TILL');
    final paybills = _of('MPESA_PAYBILL');
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(4, 4, 4, 14),
            child: Text(
                'Connect the accounts you use to add money and to withdraw it. Each gateway works on its own, so connect the ones you need.',
                style: TextStyle(height: 1.45, color: inkMuted)),
          ),
          _Gateway(
            name: 'M-Pesa',
            blurb: 'Safaricom mobile money',
            icon: Icons.phone_android,
            tag: off.contains('MPESA')
                ? _Tag('Not set up on this server yet')
                : _Tag(
                    mpesa.isEmpty && pochi.isEmpty
                        ? 'Not connected'
                        : 'Connected',
                    ok: mpesa.isNotEmpty || pochi.isNotEmpty),
            children: [
              _Line('M-Pesa number', mpesa.isEmpty ? 'Not added' : mpesa,
                  note: 'For adding money and for withdrawals.',
                  actions: [
                    _Mini(mpesa.isEmpty ? 'Add number' : 'Change',
                        () => _phone(false)),
                    if (mpesa.isNotEmpty)
                      _Mini('Remove', () => _removePhone(false), danger: true),
                  ]),
              _gap(),
              _Line('Pochi la Biashara', pochi.isEmpty ? 'Not added' : pochi,
                  note: 'Withdraw straight to your Pochi la Biashara.',
                  actions: [
                    _Mini(pochi.isEmpty ? 'Add number' : 'Change',
                        () => _phone(true)),
                    if (pochi.isNotEmpty)
                      _Mini('Remove', () => _removePhone(true), danger: true),
                  ]),
              _gap(),
              _Line('Till numbers',
                  tills.isEmpty ? 'None saved' : '${tills.length} saved',
                  note:
                      'Pay shops and businesses from your wallet. M-Pesa confirms the business name before you save one.',
                  actions: [
                    _Mini('Add a till', () => _addBusiness('TILL')),
                  ]),
              _gap(),
              if (tills.isNotEmpty) _recipients('MPESA_TILL'),
              _Line('Paybills',
                  paybills.isEmpty ? 'None saved' : '${paybills.length} saved',
                  note:
                      'Pay bills and services. Save the account number too, or type it each time.',
                  actions: [
                    _Mini('Add a paybill', () => _addBusiness('PAYBILL')),
                  ]),
              if (paybills.isNotEmpty) ...[
                _gap(),
                _recipients('MPESA_PAYBILL'),
              ],
            ],
          ),
          SizedBox(height: 14),
          _Gateway(
            name: 'PayPal',
            blurb: 'Deposits and withdrawals',
            icon: Icons.payments_outlined,
            tag: off.contains('PAYPAL')
                ? _Tag('Not set up on this server yet')
                : _Tag(
                    _paypalLinked || paypalEmail.isNotEmpty
                        ? 'Connected'
                        : 'Not connected',
                    ok: _paypalLinked || paypalEmail.isNotEmpty),
            children: [
              _Line(
                  'PayPal account for deposits',
                  _paypalLinked
                      ? _text('paypalConnectedEmail')
                      : 'Not connected',
                  note:
                      'Link your PayPal account once and add money with one tap.',
                  actions: [
                    if (_paypalLinked)
                      _Mini('Disconnect', _paypalDisconnect, danger: true)
                    else
                      _Mini('Connect PayPal', _paypalConnect),
                  ]),
              _gap(),
              _Line('PayPal email for withdrawals',
                  paypalEmail.isEmpty ? 'Not added' : paypalEmail,
                  note: 'Withdrawals are sent to this address.',
                  actions: [
                    _Mini(paypalEmail.isEmpty ? 'Add email' : 'Change',
                        _paypalEmail),
                  ]),
            ],
          ),
          SizedBox(height: 14),
          _Gateway(
            name: 'Stripe',
            blurb: 'Cards for deposits, bank account for withdrawals',
            icon: Icons.credit_card,
            tag: off.contains('STRIPE')
                ? _Tag('Not set up on this server yet')
                : (cardMode['stripeTestMode'] == true
                    ? _Tag('Test mode')
                    : _Tag(
                        me['hasSavedCard'] == true || _bankLinked
                            ? 'Connected'
                            : 'Not connected',
                        ok: me['hasSavedCard'] == true || _bankLinked)),
            children: [
              _Line('Card for deposits', cardLine,
                  logos: me['hasSavedCard'] == true ? [_text('cardBrand').toLowerCase()] : const ['visa', 'mastercard', 'amex'],
                  note:
                      'The default card is charged straight away when you add money.',
                  actions: [
                    _Mini('Manage cards', widget.onCards),
                    if (_testCards) _Mini('Add a test card', _addTestCard),
                  ]),
              _gap(),
              _Line('Bank account for withdrawals', _bankLine(),
                  note:
                      'You add your bank details on Stripe, never in this app.',
                  actions: [
                    if (_bankLinked) ...[
                      _Mini('Check status', _bankRefresh),
                      _Mini('Disconnect', _bankDisconnect, danger: true),
                    ] else
                      _Mini('Connect a bank account', _bankConnect),
                  ]),
            ],
          ),
          SizedBox(height: 14),
          _Gateway(
            name: 'Flutterwave',
            blurb: 'Bank accounts and mobile money across Africa',
            icon: Icons.public,
            tag: off.contains('FLUTTERWAVE')
                ? _Tag('Not set up on this server yet')
                : _Tag(
                    flutterwave.isEmpty
                        ? 'No recipients yet'
                        : '${flutterwave.length} saved',
                    ok: flutterwave.isNotEmpty),
            children: [
              if (flutterwave.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                      'Adding money with mobile money asks for your number each time. Save the bank accounts and mobile money numbers you withdraw to.',
                      style: TextStyle(height: 1.45, color: inkMuted)),
                )
              else
                _recipients('FLUTTERWAVE'),
              Padding(
                padding: EdgeInsets.only(top: 10),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  _Mini('Add bank account', () => _addFlutterwave(true)),
                  _Mini('Add mobile money', () => _addFlutterwave(false)),
                ]),
              ),
            ],
          ),
          SizedBox(height: 14),
          _Gateway(
            name: 'NOWPayments',
            blurb: 'Crypto deposits and withdrawals',
            icon: Icons.currency_bitcoin,
            tag: off.contains('NOWPAYMENTS')
                ? _Tag('Not set up on this server yet')
                : _Tag(
                    crypto.isEmpty
                        ? 'No addresses yet'
                        : '${crypto.length} saved',
                    ok: crypto.isNotEmpty),
            children: [
              if (crypto.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                      'Save the crypto addresses you withdraw to. Deposits give you an address to pay when you add money.',
                      style: TextStyle(height: 1.45, color: inkMuted)),
                )
              else
                _recipients('NOWPAYMENTS'),
              Padding(
                padding: EdgeInsets.only(top: 10),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  _Mini('Add an address', _addCrypto),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Gateway extends StatelessWidget {
  const _Gateway(
      {required this.name,
      required this.blurb,
      required this.icon,
      required this.tag,
      required this.children});
  final String name;
  final String blurb;
  final IconData icon;
  final Widget tag;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
        decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: inkLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            PayLogo(name, width: 68, fallback: icon),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: strong)),
                    SizedBox(height: 2),
                    Text(blurb,
                        style: TextStyle(fontSize: 13.5, color: inkMuted)),
                  ]),
            ),
            SizedBox(width: 8),
            tag,
          ]),
          SizedBox(height: 10),
          Divider(height: 1, thickness: 1, color: inkLine),
          ...children,
        ]),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.ok = false});
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(maxWidth: 130),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: ShapeDecoration(
            color: ok ? _green.withValues(alpha: 0.14) : tint,
            shape: StadiumBorder()),
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ok ? _green : inkMuted)),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.title, this.value, {this.note, this.actions = const [], this.logos = const []});
  final String title;
  final String value;
  final String? note;
  final List<Widget> actions;

  /// Card brands to show beside the value.
  final List<String> logos;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: LayoutBuilder(builder: (context, box) {
          final words = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: strong)),
            SizedBox(height: 3),
            Text(value, style: TextStyle(fontSize: 14.5, color: strong)),
            if (logos.any((l) => payKey(l) != null))
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, children: [
                  for (final l in logos)
                    if (payKey(l) != null) PayLogo(l, width: 46),
                ]),
              ),
            if (note != null)
              Padding(
                padding: EdgeInsets.only(top: 3),
                child: Text(note!, style: TextStyle(fontSize: 13, height: 1.35, color: inkMuted)),
              ),
          ]);
          final buttons = Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: actions);
          if (actions.isEmpty) return words;
          // Buttons sit beside the words when there is room, and under them on a phone.
          if (box.maxWidth < 520) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [words, SizedBox(height: 10), buttons]);
          }
          return Row(children: [
            Expanded(child: words),
            SizedBox(width: 16),
            ConstrainedBox(constraints: BoxConstraints(maxWidth: 260), child: buttons),
          ]);
        }),
      );
}

class _Mini extends StatelessWidget {
  const _Mini(this.label, this.onTap, {this.danger = false});
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final red = Theme.of(context).colorScheme.error;
    return Material(
      color: danger ? red.withValues(alpha: 0.10) : tint,
      shape: StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(label,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: danger ? red : strong)),
        ),
      ),
    );
  }
}

/// Adds or changes an M-Pesa or Pochi la Biashara number. As the number is typed, Safaricom is asked whose it is.
class _PhoneForm extends StatefulWidget {
  const _PhoneForm({required this.pochi, required this.initial});
  final bool pochi;
  final String initial;

  @override
  State<_PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends State<_PhoneForm> {
  late final TextEditingController box =
      TextEditingController(text: widget.initial);
  Timer? timer;
  int ticket = 0;
  bool checking = false;
  bool saving = false;
  Map<String, dynamic>? owner;
  String? error;

  static final _shape = RegExp(r'^\+?[0-9 ]{9,15}$');

  @override
  void initState() {
    super.initState();
    if (widget.initial.isNotEmpty) {
      Future.microtask(() {
        if (mounted) check(widget.initial);
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    box.dispose();
    super.dispose();
  }

  bool get valid => _shape.hasMatch(box.text.trim());

  void typed(String v) {
    timer?.cancel();
    setState(() {
      owner = null;
      error = null;
    });
    if (!_shape.hasMatch(v.trim())) return;
    timer = Timer(Duration(milliseconds: 600), () => check(v.trim()));
  }

  Future<void> check(String phone) async {
    final mine = ++ticket;
    setState(() => checking = true);
    Map<String, dynamic> r;
    try {
      r = await WalletRepository.postPhoneOwner(
          phone, (Api.user['name'] ?? '').toString());
    } catch (e) {
      r = {'found': false, 'message': Api.message(e)};
    }
    if (!mounted || mine != ticket) return;
    setState(() {
      owner = r;
      checking = false;
    });
  }

  Future<void> save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (widget.pochi) {
        await WalletRepository.putPochiPhone(box.text.trim());
      } else {
        await WalletRepository.putMpesaPhone(box.text.trim());
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = Api.message(e);
        });
      }
    }
  }

  Widget result() {
    if (checking) {
      return Row(children: [
        SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2)),
        SizedBox(width: 12),
        Expanded(
            child: Text('Asking Safaricom whose number this is',
                style: TextStyle(color: inkMuted))),
      ]);
    }
    final o = owner;
    if (o == null) return SizedBox.shrink();
    if (o['found'] == true) {
      final name = (o['displayName'] ?? '').toString();
      final mismatch = o['nameMatch'] == 'NO_MATCH' && !widget.pochi;
      final percent = o['matchPercent'];
      final score =
          percent == null || widget.pochi ? '' : 'Name match $percent%. ';
      return PanelNote(
          mismatch
              ? '${score}Registered to $name. That does not look like your name. Make sure this is your own number before saving it.'
              : '${score}Registered to $name with Safaricom.',
          icon:
              mismatch ? Icons.warning_amber_rounded : Icons.verified_outlined,
          color: mismatch ? Colors.orange.shade800 : _green);
    }
    return PanelNote(
        (o['message'] ?? 'We could not find a name for this number.')
            .toString(),
        icon: Icons.help_outline,
        color: Colors.orange.shade800);
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 6),
          child: Text('Phone number',
              style: TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w700, color: strong)),
        ),
        PhoneInput(
          controller: box,
          fixedCode: '254',
          autofocus: true,
          onChanged: typed,
          onSubmitted: () {
            if (valid && !saving) save();
          },
        ),
        SizedBox(height: 14),
        AnimatedSize(duration: Duration(milliseconds: 160), child: result()),
        if (error != null) ...[
          SizedBox(height: 12),
          PanelNote(error!,
              icon: Icons.error_outline,
              color: Theme.of(context).colorScheme.error),
        ],
        SizedBox(height: 18),
        PanelActions(
            onConfirm: valid ? save : null,
            confirm: 'Save number',
            busy: saving),
      ]);
}

/// Opens the panel that adds or changes an M-Pesa or Pochi la Biashara number. True when a number was saved.
Future<bool> editPhoneNumber(BuildContext context,
    {required bool pochi, String initial = ''}) async {
  final saved = await showPanel<bool>(context,
      title: pochi ? 'Pochi la Biashara number' : 'M-Pesa number',
      subtitle: pochi
          ? 'The number your Pochi la Biashara is registered on. Withdrawals to Pochi go to this number.'
          : 'Money you add by M-Pesa comes from this number, and withdrawals go to it.',
      icon: Icons.phone_android,
      builder: (c) => _PhoneForm(pochi: pochi, initial: initial));
  return saved == true;
}
