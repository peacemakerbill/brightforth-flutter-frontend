// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/wallet_repository.dart';

/// What the wallet screens show when the person has no wallet yet: a button to open one, or the reason there is none.
class WalletMissing extends StatefulWidget {
  const WalletMissing({super.key, required this.onCreated, this.message});
  final VoidCallback onCreated;

  /// What the server said when the wallet could not be loaded.
  final String? message;

  @override
  State<WalletMissing> createState() => _WalletMissingState();
}

class _WalletMissingState extends State<WalletMissing> {
  /// Opens the wallet by itself, at most once every 20 seconds, so a failure never loops.
  static DateTime? _tried;

  bool busy = false;

  @override
  void initState() {
    super.initState();
    final last = _tried;
    if (!staff &&
        (last == null || DateTime.now().difference(last).inSeconds > 20)) {
      _tried = DateTime.now();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) create();
      });
    }
  }

  bool get staff => const ['ADMIN', 'FINANCE'].contains(Api.user['role']);

  Future<void> create() async {
    setState(() => busy = true);
    try {
      await WalletRepository.postCreateWallet();
      if (!mounted) return;
      toast(context, 'Your wallet is ready');
      widget.onCreated();
    } catch (e) {
      if (mounted) toast(context, Api.message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          BrandSpinner(),
          SizedBox(height: 16),
          Text('Setting up your wallet', style: TextStyle(color: inkMuted)),
        ]),
      );
    }
    final said = (widget.message ?? '').trim();
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
                radius: 36,
                backgroundColor: tint,
                child: Icon(Icons.account_balance_wallet_outlined,
                    size: 34, color: strong)),
            SizedBox(height: 18),
            Text(
                staff
                    ? 'Staff accounts have no wallet'
                    : 'You do not have a wallet yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: strong)),
            SizedBox(height: 8),
            Text(
                staff
                    ? 'Company money is handled in the finance tools.'
                    : 'Open one to add money, send it to people and withdraw it to M-Pesa, PayPal, your bank or crypto.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.45, color: inkMuted)),
            if (said.isNotEmpty && !staff) ...[
              SizedBox(height: 10),
              Text(said,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: inkMuted)),
            ],
            SizedBox(height: 22),
            if (!staff)
              FilledButton.icon(
                onPressed: busy ? null : create,
                icon: busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: Colors.white))
                    : Icon(Icons.add),
                label: Text('Try opening my wallet again'),
              ),
            if (!staff) ...[
              SizedBox(height: 10),
              TextButton(onPressed: widget.onCreated, child: Text('Try again')),
            ],
          ]),
        ),
      ),
    );
  }
}
