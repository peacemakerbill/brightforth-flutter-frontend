// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../data/repositories/wallet_repository.dart';

const _green = Color(0xFF1B8F5A);

/// A till or a paybill whose business name M-Pesa has confirmed.
class BusinessDetails {
  const BusinessDetails(
      {required this.kind,
      required this.number,
      required this.organization,
      this.account = '',
      this.name = ''});

  /// A saved recipient as the wallet service sends it. Null when it is not a till or a paybill.
  static BusinessDetails? fromPayee(Map<String, dynamic> p) {
    final provider = '${p['provider']}';
    if (provider != 'MPESA_TILL' && provider != 'MPESA_PAYBILL') return null;
    final d = (p['details'] as Map?) ?? const {};
    return BusinessDetails(
        kind: provider == 'MPESA_TILL' ? 'TILL' : 'PAYBILL',
        number: '${d['number'] ?? ''}',
        organization: '${d['organizationName'] ?? p['name'] ?? ''}',
        account: '${d['accountReference'] ?? ''}',
        name: '${p['name'] ?? ''}');
  }

  /// TILL or PAYBILL.
  final String kind;
  final String number;

  /// The business name M-Pesa has for the number.
  final String organization;
  final String account;

  /// What the person calls it when it is saved.
  final String name;

  bool get till => kind == 'TILL';
  String get provider => till ? 'MPESA_TILL' : 'MPESA_PAYBILL';

  String get label {
    if (till) return 'Till $number';
    return account.isEmpty
        ? 'Paybill $number'
        : 'Paybill $number, account $account';
  }

  Map<String, String> get details => {
        'number': number,
        'organizationName': organization,
        if (account.isNotEmpty) 'accountReference': account,
      };
}

/// Asks for a till or paybill number, shows the business M-Pesa says owns it, and returns the details once it is confirmed.
/// With [lockKind] the person cannot switch between a till and a paybill.
Future<BusinessDetails?> showBusinessForm(BuildContext context,
    {String kind = 'TILL', bool lockKind = false, String confirm = 'Save'}) {
  return showPanel<BusinessDetails>(context,
      title: lockKind
          ? (kind == 'TILL' ? 'Pay a till number' : 'Pay a paybill')
          : 'Add a till or paybill',
      subtitle:
          'We ask M-Pesa which business owns the number, so you can be sure before any money moves.',
      icon: Icons.storefront_outlined,
      builder: (c) =>
          _BusinessForm(kind: kind, lockKind: lockKind, confirm: confirm));
}

class _BusinessForm extends StatefulWidget {
  const _BusinessForm(
      {required this.kind, required this.lockKind, required this.confirm});
  final String kind;
  final bool lockKind;
  final String confirm;
  @override
  State<_BusinessForm> createState() => _BusinessFormState();
}

class _BusinessFormState extends State<_BusinessForm> {
  late String kind = widget.kind;
  final number = TextEditingController();
  final account = TextEditingController();
  final name = TextEditingController();
  bool nameEdited = false;
  Timer? timer;
  int ticket = 0;
  bool checking = false;
  Map<String, dynamic>? owner;

  static final _shape = RegExp(r'^\d{5,7}$');

  @override
  void dispose() {
    timer?.cancel();
    number.dispose();
    account.dispose();
    name.dispose();
    super.dispose();
  }

  String get digits => number.text.replaceAll(RegExp(r'\s+'), '');
  bool get shaped => _shape.hasMatch(digits);
  bool get till => kind == 'TILL';
  bool get found => owner?['found'] == true;

  void typed(String _) {
    timer?.cancel();
    setState(() => owner = null);
    if (!shaped) return;
    timer = Timer(Duration(milliseconds: 500), check);
  }

  Future<void> check() async {
    final mine = ++ticket;
    final asked = digits;
    setState(() => checking = true);
    Map<String, dynamic> r;
    try {
      r = await WalletRepository.postOrgOwner(kind, asked);
    } catch (e) {
      r = {'found': false, 'message': Api.message(e)};
    }
    if (!mounted || mine != ticket) return;
    setState(() {
      owner = r;
      checking = false;
    });
    if (r['found'] == true && !nameEdited) {
      final org = '${r['organizationName'] ?? ''}'.trim();
      name.text = org.length > 40 ? org.substring(0, 40) : org;
    }
  }

  void save() {
    final org = '${owner?['organizationName'] ?? ''}'.trim();
    Navigator.pop(
        context,
        BusinessDetails(
            kind: kind,
            number: digits,
            organization: org,
            account: till ? '' : account.text.trim(),
            name: name.text.trim().isEmpty ? org : name.text.trim()));
  }

  Widget label(String text) => Padding(
        padding: EdgeInsets.only(left: 4, bottom: 6, top: 14),
        child: Text(text,
            style: TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.w700, color: strong)),
      );

  Widget result() {
    if (checking) {
      return Row(children: [
        SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2)),
        SizedBox(width: 12),
        Expanded(
            child: Text('Asking M-Pesa which business this is',
                style: TextStyle(color: inkMuted))),
      ]);
    }
    final o = owner;
    if (o == null) return SizedBox.shrink();
    if (o['found'] == true) {
      return PanelNote('Registered to ${o['organizationName']} with M-Pesa.',
          icon: Icons.verified_outlined, color: _green);
    }
    return PanelNote(
        '${o['message'] ?? 'No business was found for this number.'}',
        icon: Icons.help_outline,
        color: Colors.orange.shade800);
  }

  @override
  Widget build(BuildContext context) {
    final ready = found;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!widget.lockKind) ...[
        SegmentedPills(
            value: till ? 0 : 1,
            options: const ['Till number', 'Paybill'],
            onChanged: (i) {
              setState(() {
                kind = i == 0 ? 'TILL' : 'PAYBILL';
                owner = null;
              });
              timer?.cancel();
              if (shaped) check();
            }),
      ],
      label(till ? 'Till number' : 'Paybill number'),
      TextField(
        controller: number,
        autofocus: true,
        keyboardType: TextInputType.number,
        onChanged: typed,
        decoration: InputDecoration(
            hintText: till ? 'e.g. 5123456' : 'e.g. 888880',
            prefixIcon: Icon(Icons.tag)),
      ),
      SizedBox(height: 14),
      AnimatedSize(duration: Duration(milliseconds: 160), child: result()),
      if (!till) ...[
        label('Account number'),
        TextField(
          controller: account,
          decoration: InputDecoration(
              hintText: 'Optional. Leave empty to type it each time.',
              prefixIcon: Icon(Icons.numbers)),
        ),
      ],
      if (found) ...[
        label('Name for this ${till ? 'till' : 'paybill'}'),
        TextField(
          controller: name,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => nameEdited = true,
          decoration: InputDecoration(
              counterText: '', prefixIcon: Icon(Icons.edit_outlined)),
        ),
      ],
      SizedBox(height: 18),
      PanelActions(onConfirm: ready ? save : null, confirm: widget.confirm),
    ]);
  }
}
