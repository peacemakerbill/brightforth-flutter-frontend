import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../services/api.dart';
import '../../utils/ui.dart';
import 'protect.dart';
import '../../controllers/ai_controller.dart';
import '../../controllers/campaign_controller.dart';
import '../../controllers/chat_controller.dart';
import '../../controllers/privacy_controller.dart';
import '../../controllers/social_controller.dart';
import '../../controllers/wallet_controller.dart';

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
        'auth': () => PrivacyController.getPrivacyExport(),
        'social': () => SocialController.getPrivacyExport(),
        'messenger': () => ChatController.getPrivacyExport(),
        'funding': () => CampaignController.getPrivacyExport(),
        'wallet': () => WalletController.getPrivacyExport(),
        'ai': () => AiController.getPrivacyExport(),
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
          final r = await PrivacyController.postPrivacyDeletion({});
          if (mounted) {
            toast(context,
                'Your account will be deleted in ${r['days']} days. You can cancel from this screen until then.');
          }
        });
        await Api.renew();
        if (mounted) setState(() {});
      });

  Future<void> cancel() => attempt(context, () async {
        await PrivacyController.deletePrivacyDeletion();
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
