import 'protect.dart';
import '../../../auth/presentation/widgets/second_step.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../auth/data/repositories/auth_repository.dart';

/// Signs in. If the server wants a second step, the person picks how to do it. False if they cancel.
Future<bool> signInWithCode(
    BuildContext context, String path, Map<String, dynamic> body) async {
  try {
    await Api.signIn(path, body);
    return true;
  } on DioException catch (e) {
    final data = e.response?.data;
    if (e.response?.statusCode != 428 ||
        data is! Map ||
        data['methods'] == null ||
        !context.mounted) {
      rethrow;
    }
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SecondStepDialog(path: path, body: body, first: data),
    );
    return ok == true;
  }
}

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  Future<void> run(Future<void> Function() action) async {
    await attempt(context, () async {
      await action();
      await Api.renew();
    });
    if (mounted) setState(() {});
  }

  Future<void> verify(String what) => run(() async {
        await AuthRepository.postSecurityVerifySend(what, {});
        if (!mounted) return;
        final v = await ask(
            context, 'Enter the code we sent to your $what', ['Code']);
        if (v == null) return;
        await AuthRepository.postSecurityVerifyConfirm(what, {'code': v[0]});
      });

  Future<void> enable() => run(() async {
        final s = await AuthRepository.postSecurity2faSetup({});
        if (!mounted) return;
        await showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
                  title:
                      const Text('Add Brightforth to your authenticator app'),
                  content: SelectableText(
                      'In Google Authenticator or Authy choose "Enter a setup key" and paste this:\n\n${s['secret']}\n\nOr use this link:\n${s['uri']}'),
                  actions: [
                    FilledButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('I have added it'))
                  ],
                ));
        if (!mounted) return;
        final v =
            await ask(context, 'Enter the 6-digit code it shows', ['Code']);
        if (v == null) return;
        final r = await AuthRepository.postSecurity2faEnable({'code': v[0]});
        if (!mounted) return;
        await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (c) => AlertDialog(
                  title: const Text('Save these backup codes'),
                  content: SelectableText(
                      'Each one signs you in once if you lose your phone. They will not be shown again.\n\n${(r['backupCodes'] as List).join('\n')}'),
                  actions: [
                    FilledButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('I have saved them'))
                  ],
                ));
      });

  Future<void> disable() => run(() async {
        final v = await ask(context, 'Turn off two-factor',
            ['Code from your authenticator app, or a backup code']);
        if (v == null) return;
        await AuthRepository.postSecurity2faDisable({'code': v[0]});
      });

  Widget verified(String title, String what, bool done) => ListTile(
        leading: Icon(done ? Icons.verified : Icons.error_outline,
            color: done ? Colors.green : Colors.orange),
        title: Text(title),
        subtitle: Text(done ? 'Verified' : 'Not verified yet'),
        trailing: done
            ? null
            : FilledButton(
                onPressed: () => verify(what), child: const Text('Verify')),
      );

  List<Widget> extra(BuildContext context) => [
        ListTile(
          leading: const Icon(Icons.devices),
          title: const Text('Where you are signed in'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const SessionsScreen())),
        ),
        // security:extra
      ];

  @override
  Widget build(BuildContext context) {
    final u = Api.user;
    final totp = u['totpEnabled'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Security')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (u['mfaSetupRequired'] == true)
          const Card(
              child: ListTile(
                  leading: Icon(Icons.shield_outlined),
                  title: Text(
                      'Your role needs two-factor. Staff tools unlock as soon as you turn it on.'))),
        verified('Email: ${u['email']}', 'email', u['emailVerified'] == true),
        verified('Phone: ${u['phone']}', 'phone', u['phoneVerified'] == true),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.sms_outlined),
          title: const Text('Send my codes by'),
          trailing: DropdownButton<String>(
            value: (u['otpChannel'] ?? '').toString(),
            items: const [
              DropdownMenuItem(value: '', child: Text('Default')),
              DropdownMenuItem(value: 'EMAIL', child: Text('Email')),
              DropdownMenuItem(value: 'SMS', child: Text('SMS')),
            ],
            onChanged: (v) => run(() async {
              await AuthRepository.putSecurity({'otpChannel': v ?? ''});
            }),
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.password),
          title: const Text('Ask for a one-time code when I sign in'),
          value: u['loginCode'] == true,
          onChanged: (v) => run(() async {
            await confirmed(context, () async {
              await AuthRepository.putSecurity({'loginCode': v});
            });
          }),
        ),
        ListTile(
          leading: const Icon(Icons.phonelink_lock),
          title: const Text('Authenticator app (two-factor)'),
          subtitle: Text(totp ? 'On' : 'Off'),
          trailing: FilledButton(
              onPressed: totp ? disable : enable,
              child: Text(totp ? 'Turn off' : 'Turn on')),
        ),
        ...extra(context),
      ]),
    );
  }
}
