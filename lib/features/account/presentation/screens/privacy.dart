import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'protect.dart';
import '../../../funding/data/repositories/ai_repository.dart';
import '../../../funding/data/repositories/campaign_repository.dart';
import '../../../messenger/data/repositories/chat_repository.dart';
import '../../data/repositories/privacy_repository.dart';
import '../../../social/data/repositories/social_repository.dart';
import '../../../wallet/data/repositories/wallet_repository.dart';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});
  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool busy = false;

  Future<void> export() async {
    setState(() => busy = true);
    await attempt(context, () async {
      final all = <String, dynamic>{};
      final services = {
        'auth': () => PrivacyRepository.getPrivacyExport(),
        'social': () => SocialRepository.getPrivacyExport(),
        'messenger': () => ChatRepository.getPrivacyExport(),
        'funding': () => CampaignRepository.getPrivacyExport(),
        'wallet': () => WalletRepository.getPrivacyExport(),
        'ai': () => AiRepository.getPrivacyExport(),
      };
      for (final s in services.entries) {
        all[s.key] = await s.value();
      }
      final text = const JsonEncoder.withIndent('  ').convert(all);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Your data'),
          content: SizedBox(
              width: 560,
              child: SingleChildScrollView(child: SelectableText(text))),
          actions: [
            TextButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: text)),
                child: const Text('Copy')),
            FilledButton(
                onPressed: () => Navigator.pop(c), child: const Text('Close')),
          ],
        ),
      );
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> requestDeletion() => attempt(context, () async {
        await confirmed(context, () async {
          final r = await PrivacyRepository.postPrivacyDeletion({});
          if (mounted) {
            toast(context,
                'Your account will be deleted in ${r['days']} days. You can cancel from this screen until then.');
          }
        });
        await Api.renew();
        if (mounted) setState(() {});
      });

  Future<void> cancel() => attempt(context, () async {
        await PrivacyRepository.deletePrivacyDeletion();
        await Api.renew();
        if (mounted) {
          toast(context, 'Deletion cancelled');
          setState(() {});
        }
      });

  @override
  Widget build(BuildContext context) {
    final due = Api.user['deleteAt'];
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy and my data')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
          leading: const Icon(Icons.download_outlined),
          title: const Text('Get a copy of my data'),
          subtitle: const Text(
              'Profile, posts, messages you sent, campaigns and wallet history'),
          trailing: busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : FilledButton(onPressed: export, child: const Text('Export')),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.delete_outline, color: Colors.red),
          title: Text(due == null
              ? 'Delete my account'
              : 'Deletion is scheduled for ${due.toString().split('T').first}'),
          subtitle: const Text(
              'Withdraw your wallet balance first. Financial and verified identity records are kept for as long as the law requires.'),
          trailing: due == null
              ? OutlinedButton(
                  onPressed: requestDeletion, child: const Text('Delete'))
              : FilledButton(
                  onPressed: cancel, child: const Text('Keep my account')),
        ),
      ]),
    );
  }
}
