import 'package:flutter/material.dart';
import '../api.dart';
import '../ui.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.onSignedOut});
  final VoidCallback onSignedOut;

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(Api.user['name'].toString()),
            subtitle: Text(Api.user['email'].toString())),
        ListTile(
            title: const Text('My user ID'),
            subtitle: SelectableText(Api.user['id'].toString())),
        ListTile(
            title: const Text('Identity verification'),
            subtitle: Text(Api.user['kycStatus'].toString())),
        ListTile(
            title: const Text('Sponsor status'),
            subtitle: Text(Api.user['sponsorStatus'].toString())),
        FilledButton(
          child: const Text('Verify my identity'),
          onPressed: () async {
            final type = await showDialog<String>(
              context: context,
              builder: (c) =>
                  SimpleDialog(title: const Text('Which document?'), children: [
                for (final t in ['NATIONAL_ID', 'PASSPORT', 'DRIVING_LICENCE'])
                  SimpleDialogOption(
                      onPressed: () => Navigator.pop(c, t),
                      child: Text(t.replaceAll('_', ' '))),
              ]),
            );
            if (type == null || !context.mounted) return;
            final v = await ask(context, 'Verification', [
              'Document number',
              'Link to document photo',
              'Link to selfie'
            ]);
            if (v == null || !context.mounted) return;
            await attempt(context, () async {
              await Api.post('$auth/kyc', {
                'idType': type,
                'idNumber': v[0],
                'country': 'KE',
                'documentUrl': v[1],
                'selfieUrl': v[2]
              });
              if (context.mounted) toast(context, 'Submitted for review');
            });
          },
        ),
        OutlinedButton(
          child: const Text('Apply to be a sponsor'),
          onPressed: () => attempt(context, () async {
            await Api.post('$auth/sponsor-applications', {});
            if (context.mounted) toast(context, 'Application sent');
          }),
        ),
        OutlinedButton(
          child: const Text('Edit public profile'),
          onPressed: () async {
            final v = await ask(context, 'Public profile', [
              'Headline',
              'About you',
              'Location',
              'Skills, separated by commas'
            ]);
            if (v == null || !context.mounted) return;
            await attempt(context, () async {
              await Api.put('$social/profiles/me', {
                'headline': v[0],
                'bio': v[1],
                'location': v[2],
                'skills': v[3]
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList(),
              });
              if (context.mounted) toast(context, 'Profile saved');
            });
          },
        ),
        OutlinedButton(
          child: const Text('AI campaign coach'),
          onPressed: () async {
            final v = await ask(
                context, 'AI campaign coach', ['Paste your draft campaign']);
            if (v == null || !context.mounted) return;
            await attempt(context, () async {
              final r = await Api.post('$ai/ai/campaign-coach', {'text': v[0]});
              if (!context.mounted) return;
              showDialog<void>(
                  context: context,
                  builder: (c) => AlertDialog(
                      content: SingleChildScrollView(
                          child: SelectableText(r['answer'].toString()))));
            });
          },
        ),
        TextButton(
          child: const Text('Sign out'),
          onPressed: () async {
            await Api.logout();
            onSignedOut();
          },
        ),
      ]);
}
