import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/format.dart';
import '../../../../core/ui/ui.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../../admin/data/repositories/admin_repository.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../data/repositories/kyc_repository.dart';

/// Runs an action. If the server wants the password again first, asks for it and retries once.
Future<void> confirmed(
    BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on DioException catch (e) {
    if (e.response?.statusCode != 428 || !context.mounted) rethrow;
    final proof = await _askProof(context);
    if (proof == null) throw Exception('Cancelled');
    final r = await AuthRepository.postSecurityConfirm(proof);
    Api.confirmToken = r['token'] as String;
    try {
      await action();
    } finally {
      Api.confirmToken = null;
    }
  }
}

Future<Map<String, String>?> _askProof(BuildContext context) {
  final password = TextEditingController();
  final code = TextEditingController();
  return showDialog<Map<String, String>>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Confirm it is you'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
            controller: password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Your password')),
        if (Api.user['totpEnabled'] == true)
          TextField(
              controller: code,
              decoration: const InputDecoration(
                  labelText: 'Code from your authenticator app')),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(
                c, {'password': password.text, 'code': code.text.trim()}),
            child: const Text('Confirm')),
      ],
    ),
  );
}

Future<String?> uploadKycFile(String label) async {
  final file = await openFile(acceptedTypeGroups: [
    XTypeGroup(
      label: label,
      extensions: const ['jpg', 'jpeg', 'png', 'pdf'],
      mimeTypes: const ['image/jpeg', 'image/png', 'application/pdf'],
      uniformTypeIdentifiers: const [
        'public.jpeg',
        'public.png',
        'com.adobe.pdf'
      ],
    ),
  ]);
  if (file == null) return null;
  return KycRepository.uploadKycDocuments(await file.readAsBytes());
}

Future<void> submitKyc(BuildContext context, String type) async {
  final v = await ask(context, 'Verification', ['Document number']);
  if (v == null || !context.mounted) return;
  toast(context, 'Choose a photo or PDF of your document');
  final document = await uploadKycFile('Document');
  if (document == null || !context.mounted) return;
  toast(context, 'Now choose a selfie');
  final selfie = await uploadKycFile('Selfie');
  if (selfie == null || !context.mounted) return;
  await KycRepository.postKyc({
    'idType': type,
    'idNumber': v[0],
    'country': Api.user['country'] ?? 'KE',
    'documentUrl': document,
    'selfieUrl': selfie,
  });
  if (context.mounted) toast(context, 'Submitted for review');
}

Future<void> viewKycFile(BuildContext context, dynamic userId, String kind) =>
    attempt(context, () async {
      final r = await AdminRepository.getAdminKycFilesById(userId, kind);
      var url = r['url'].toString();
      if (url.startsWith('/')) url = '$authUrl$url';
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(kind == 'selfie' ? 'Selfie' : 'Document'),
          content: SizedBox(
            width: 520,
            child: Image.network(url,
                errorBuilder: (_, __, ___) => SelectableText(
                    'This is not an image (it may be a PDF). Open this link within 5 minutes:\n\n$url')),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('Close')),
          ],
        ),
      );
    });

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});
  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Where you are signed in')),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720),
            child: Loader(
              load: () async =>
                  await AuthRepository.getSecuritySessions() as List,
              empty: 'No devices are signed in',
              header: (reload) => Padding(
                padding: EdgeInsets.fromLTRB(6, 4, 6, 14),
                child: Text(
                    'These devices can open your account. If one is not yours, sign it out and change your password.',
                    style: TextStyle(
                        fontSize: 14.5, height: 1.45, color: inkMuted)),
              ),
              item: (c, s, reload) => _SessionCard(session: s, reload: reload),
            ),
          ),
        ),
      );
}

IconData _deviceIcon(String device) {
  final t = device.toLowerCase();
  if (t.contains('android') ||
      t.contains('iphone') ||
      t.contains('ios') ||
      t.contains('mobile')) {
    return Icons.smartphone;
  }
  if (t.contains('windows') || t.contains('mac') || t.contains('linux')) {
    return Icons.laptop;
  }
  return Icons.devices_outlined;
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.reload});
  final Map<String, dynamic> session;
  final VoidCallback reload;

  Future<void> signOut(BuildContext context) async {
    final device = '${session['device']}';
    final yes = await confirmPanel(context,
        title: 'Sign this device out?',
        message: '$device will have to sign in again to open your account.',
        confirm: 'Sign out',
        danger: true,
        icon: Icons.logout);
    if (!yes || !context.mounted) return;
    await attempt(context, () async {
      await AuthRepository.deleteSecuritySessionsById(session['id']);
      reload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final device = '${session['device']}';
    final seen = ago(session['lastSeen']);
    return Container(
      margin: EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: inkLine)),
      child: Row(children: [
        CircleAvatar(
            radius: 22,
            backgroundColor: tint,
            child: Icon(_deviceIcon(device), color: strong, size: 22)),
        SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(device,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: strong)),
            SizedBox(height: 2),
            Text(
                [
                  if ('${session['ip'] ?? ''}'.isNotEmpty) '${session['ip']}',
                  if (seen.isNotEmpty) 'Active $seen',
                ].join('  '),
                style: TextStyle(fontSize: 13.5, color: inkMuted)),
          ]),
        ),
        SizedBox(width: 10),
        PillButton('Sign out',
            icon: Icons.logout, filled: false, onTap: () => signOut(context)),
      ]),
    );
  }
}
