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
      // The name lookup service only runs where the paybill lookup is set up, so a missing answer does not stop the export.
      try {
        all['hakikisha'] = await PrivacyRepository.getLookupExport();
      } catch (_) {
        all['hakikisha'] = {'unavailable': 'The name lookup service did not answer'};
      }
      final text = const JsonEncoder.withIndent('  ').convert(all);
      if (!mounted) return;
      await showPanel<void>(context,
          title: 'Your data',
          subtitle: 'Everything Brightforth holds about you, as text.',
          icon: Icons.download_outlined,
          maxWidth: 640,
          builder: (c) =>
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: tint, borderRadius: BorderRadius.circular(16)),
                  child: SelectableText(text,
                      style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          height: 1.45,
                          color: strong)),
                ),
                SizedBox(height: 16),
                PanelActions(
                    onConfirm: () => Navigator.pop(c),
                    confirm: 'Close',
                    cancel: 'Copy',
                    onCancel: () async {
                      await Clipboard.setData(ClipboardData(text: text));
                      if (c.mounted) toast(c, 'Copied');
                    }),
              ]));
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
