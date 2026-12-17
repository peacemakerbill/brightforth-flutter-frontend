import '../../../account/presentation/screens/protect.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/wallet_repository.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  num balance = 0;
  String? depositId;
  final Map<String, String> keys = {};

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() => attempt(context, () async {
        final r = await WalletRepository.getWallet();
        if (mounted) setState(() => balance = r['balance'] as num);
      });

  Future<void> deposit() async {
    final v = await ask(context, 'Deposit with M-Pesa',
        ['Phone, e.g. 254712345678', 'Amount in KES (whole shillings)']);
    if (v == null || !mounted) return;
    await attempt(context, () async {
      final r = await WalletRepository.postDepositsMpesa(
          {'phone': v[0], 'shillings': int.tryParse(v[1]) ?? 0});
      setState(() => depositId = r['id'].toString());
      if (mounted) {
        toast(context,
            'Enter your M-Pesa PIN on your phone, then tap Check deposit');
      }
    });
  }

  Future<void> check() => attempt(context, () async {
        final r = await WalletRepository.getDepositsById(depositId);
        if (mounted) toast(context, 'Deposit is ${r['status']}');
        if (r['status'] != 'PENDING') setState(() => depositId = null);
        await refresh();
      });

  Future<void> withdraw() async {
    final v = await ask(
        context, 'Withdraw', ['Phone, e.g. 254712345678', 'Amount in KES']);
    if (v == null || !mounted) return;
    final slot = v.join(':');
    final key = keys.putIfAbsent(slot, Api.newKey);
    await attempt(context, () async {
      await confirmed(context, () async {
        await WalletRepository.postWithdrawals(
            {'phone': v[0], 'amount': cents(v[1])},
            key: key);
      });
      keys.remove(slot);
      if (mounted) toast(context, 'Withdrawal requested');
      await refresh();
    });
  }

  Future<void> testMoney() => attempt(context, () async {
        await WalletRepository.postDevTopup(
            {'amount': 10000000, 'key': Api.newKey()});
        await refresh();
      });

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: ink,
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              const Text('Available balance', style: TextStyle(color: paper)),
              Text(kes(balance),
                  style: const TextStyle(
                      color: coral, fontSize: 34, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: deposit, child: const Text('Deposit with M-Pesa')),
        if (depositId != null)
          OutlinedButton(onPressed: check, child: const Text('Check deposit')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: withdraw, child: const Text('Withdraw')),
        TextButton(
            onPressed: testMoney,
            child: const Text('Add KES 100,000 test money (local only)')),
        TextButton(onPressed: refresh, child: const Text('Refresh')),
      ]);
}
