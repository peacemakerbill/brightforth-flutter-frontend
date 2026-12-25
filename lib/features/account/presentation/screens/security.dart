import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'protect.dart';
import '../../../messenger/presentation/widgets/pills.dart';
import '../../../auth/presentation/widgets/second_step.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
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
  static const _channels = {'': 'Default', 'EMAIL': 'Email', 'SMS': 'SMS'};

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
        final v = await askForm(
            context,
            'Verify your $what',
            [
              PanelField('Code',
                  hint: 'The code we sent',
                  keyboard: TextInputType.number,
                  icon: Icons.pin_outlined)
            ],
            subtitle: 'We sent a code to your $what.',
            confirm: 'Verify',
            icon: Icons.verified_outlined);
        if (v == null) return;
        await AuthRepository.postSecurityVerifyConfirm(what, {'code': v[0]});
      });

  Future<void> pickChannel() async {
    final now = (Api.user['otpChannel'] ?? '').toString();
    final v = await pickOne<String>(
        context,
        'Send my codes by',
        [
          PickOption('', 'Default',
              subtitle: 'Brightforth chooses the best way for you',
              icon: Icons.auto_awesome_outlined),
          PickOption('EMAIL', 'Email',
              subtitle: 'To the address on your account',
              icon: Icons.mail_outline),
          PickOption('SMS', 'SMS',
              subtitle: 'To the phone number on your account',
              icon: Icons.sms_outlined),
        ],
        selected: now,
        icon: Icons.password);
    if (v == null || v == now) return;
    await run(() => AuthRepository.putSecurity({'otpChannel': v}));
  }

  Future<void> enable() => run(() async {
        final s = await AuthRepository.postSecurity2faSetup({});
        if (!mounted) return;
        final added = await showPanel<bool>(context,
            title: 'Add Brightforth to your authenticator app',
            subtitle:
                'Use Google Authenticator, Authy, 1Password or any app that makes sign-in codes.',
            icon: Icons.phonelink_lock,
            builder: (c) => _SetupKey(
                secret: '${s['secret']}',
                uri: '${s['uri']}',
                onDone: () => Navigator.pop(c, true)));
        if (added != true || !mounted) return;
        final v = await askForm(
            context,
            'Enter the code it shows',
            [
              PanelField('6-digit code',
                  hint: '000000',
                  keyboard: TextInputType.number,
                  icon: Icons.pin_outlined)
            ],
            subtitle:
                'This proves the app is set up. The code changes every 30 seconds.',
            confirm: 'Turn on',
            icon: Icons.phonelink_lock);
        if (v == null) return;
        final r = await AuthRepository.postSecurity2faEnable({'code': v[0]});
        if (!mounted) return;
        final codes = [for (final c in (r['backupCodes'] as List)) '$c'];
        await showPanel<void>(context,
            title: 'Save your backup codes',
            subtitle:
                'Each one signs you in once if you lose your phone. They will not be shown again.',
            icon: Icons.key_outlined,
            builder: (c) =>
                _BackupCodes(codes: codes, onDone: () => Navigator.pop(c)));
      });

  Future<void> disable() => run(() async {
        final v = await askForm(
            context,
            'Turn off two-factor',
            [
              PanelField('Code from your app, or a backup code',
                  keyboard: TextInputType.number, icon: Icons.pin_outlined)
            ],
            subtitle: 'Your account will be protected by your password alone.',
            confirm: 'Turn off',
            icon: Icons.phonelink_erase);
        if (v == null) return;
        await AuthRepository.postSecurity2faDisable({'code': v[0]});
      });

  Future<void> toggleLoginCode(bool on) => run(() async {
        await confirmed(context, () async {
          await AuthRepository.putSecurity({'loginCode': on});
        });
      });

  /// Other screens add their own rows to the Devices section here.
  List<Widget> extra(BuildContext context) => [
        _SecRow(
          icon: Icons.devices_outlined,
          title: 'Where you are signed in',
          subtitle: 'See every device and sign any of them out',
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const SessionsScreen())),
        ),
        // security:extra
      ];

  @override
  Widget build(BuildContext context) {
    final u = Api.user;
    final totp = u['totpEnabled'] == true;
    final emailOk = u['emailVerified'] == true;
    final phoneOk = u['phoneVerified'] == true;
    final codeOn = u['loginCode'] == true;
    final steps = [
      ('Verify your email', emailOk),
      ('Verify your phone', phoneOk),
      ('Ask for a code when you sign in', codeOn),
      ('Turn on an authenticator app', totp),
    ];
    final channel = _channels[(u['otpChannel'] ?? '').toString()] ?? 'Default';
    return Scaffold(
      appBar: AppBar(title: Text('Security')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 720),
          child:
              ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            _Summary(steps: steps),
            if (u['mfaSetupRequired'] == true) ...[
              SizedBox(height: 14),
              PanelNote(
                  'Your role needs two-factor. Staff tools unlock as soon as you turn it on.',
                  icon: Icons.shield_outlined,
                  color: coral),
            ],
            _Section('Verification', [
              _SecRow(
                icon: Icons.mail_outline,
                title: '${u['email'] ?? 'Email'}',
                subtitle: emailOk ? 'Email verified' : 'Email not verified yet',
                status: emailOk,
                action: emailOk ? null : ('Verify', () => verify('email')),
              ),
              _SecRow(
                icon: Icons.phone_outlined,
                title: '${u['phone'] ?? 'Phone'}',
                subtitle: phoneOk ? 'Phone verified' : 'Phone not verified yet',
                status: phoneOk,
                action: phoneOk ? null : ('Verify', () => verify('phone')),
              ),
            ]),
            _Section('Signing in', [
              _SecRow(
                icon: Icons.sms_outlined,
                title: 'Send my codes by',
                subtitle: 'Where one-time codes are delivered',
                action: (channel, pickChannel),
                quiet: true,
              ),
              _SecRow(
                icon: Icons.password,
                title: 'One-time code at sign-in',
                subtitle: 'Ask for a code every time you sign in',
                trailing: Switch(value: codeOn, onChanged: toggleLoginCode),
              ),
              _SecRow(
                icon: Icons.phonelink_lock,
                title: 'Authenticator app',
                subtitle: totp
                    ? 'On. Codes come from your app.'
                    : 'Off. Adds a second step that a thief cannot guess.',
                status: totp,
                action: totp ? ('Turn off', disable) : ('Turn on', enable),
                quiet: totp,
              ),
            ]),
            _Section('Devices', extra(context)),
          ]),
        ),
      ),
    );
  }
}

const _good = Color(0xFF1B8F5A);

/// How well the account is protected: a ring and the steps still open.
class _Summary extends StatelessWidget {
  const _Summary({required this.steps});
  final List<(String, bool)> steps;

  @override
  Widget build(BuildContext context) {
    final done = steps.where((s) => s.$2).length;
    final all = done == steps.length;
    final open = [
      for (final s in steps)
        if (!s.$2) s.$1
    ];
    return Container(
      padding: EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: inkLine)),
      child: Row(children: [
        SizedBox(
          width: 64,
          height: 64,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                  value: done / steps.length,
                  strokeWidth: 6,
                  strokeCap: StrokeCap.round,
                  backgroundColor: tint,
                  color: all ? _good : accent),
            ),
            Icon(all ? Icons.verified_user : Icons.shield_outlined,
                color: all ? _good : strong, size: 26),
          ]),
        ),
        SizedBox(width: 16),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                all ? 'Your account is well protected' : 'Protect your account',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: strong)),
            SizedBox(height: 4),
            Text(
                all
                    ? 'All ${steps.length} protections are on.'
                    : '$done of ${steps.length} protections are on. Next: ${open.first.toLowerCase()}.',
                style: TextStyle(fontSize: 14, height: 1.4, color: inkMuted)),
          ]),
        ),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.rows);
  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: EdgeInsets.only(left: 6, bottom: 8),
            child: Text(title,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    color: inkMuted)),
          ),
          Container(
            decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: inkLine)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: inkLine),
                rows[i],
              ],
            ]),
          ),
        ]),
      );
}

/// One setting: an icon, what it is, and either a switch, a rounded button or an arrow.
class _SecRow extends StatelessWidget {
  const _SecRow(
      {required this.icon,
      required this.title,
      required this.subtitle,
      this.status,
      this.action,
      this.trailing,
      this.onTap,
      this.quiet = false});
  final IconData icon;
  final String title, subtitle;

  /// When set, a small tick or warning sits on the icon.
  final bool? status;
  final (String, VoidCallback)? action;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Shows the button as an outline, for actions that are not the main thing to do.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final a = action;
    final end = trailing ??
        (a != null
            ? PillButton(a.$1, onTap: a.$2, filled: !quiet)
            : (onTap != null
                ? Icon(Icons.chevron_right, color: inkMuted)
                : null));
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            CircleAvatar(
                radius: 22,
                backgroundColor: tint,
                child: Icon(icon, color: strong, size: 22)),
            if (status != null)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: EdgeInsets.all(1.5),
                  decoration:
                      BoxDecoration(color: surface, shape: BoxShape.circle),
                  child: Icon(status! ? Icons.check_circle : Icons.error,
                      size: 16, color: status! ? _good : Color(0xFFE08A1E)),
                ),
              ),
          ]),
          SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: strong)),
              SizedBox(height: 2),
              Text(subtitle,
                  style:
                      TextStyle(fontSize: 13.5, height: 1.35, color: inkMuted)),
            ]),
          ),
          if (end != null) ...[SizedBox(width: 12), end],
        ]),
      ),
    );
  }
}

/// The setup code for an authenticator app: a QR code to scan, and the key to type in when scanning is not possible.
class _SetupKey extends StatelessWidget {
  const _SetupKey(
      {required this.secret, required this.uri, required this.onDone});
  final String secret, uri;
  final VoidCallback onDone;

  bool get _onPhone =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _open(BuildContext context) async {
    var opened = false;
    try {
      opened =
          await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) {
      toast(context, 'No authenticator app was found. Type the key instead.');
    }
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
            _onPhone
                ? 'Tap the button to add Brightforth to your authenticator app. On another device, scan the code instead.'
                : 'Open your authenticator app, choose to add an account, and scan this code with its camera.',
            style: TextStyle(fontSize: 15, height: 1.45, color: strong)),
        SizedBox(height: 16),
        Center(
          child: Container(
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: QrImageView(
                data: uri,
                size: 216,
                padding: EdgeInsets.all(14),
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M),
          ),
        ),
        SizedBox(height: 16),
        Text('Cannot scan? Type this key into the app instead.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: strong)),
        SizedBox(height: 8),
        Container(
          padding: EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: tint, borderRadius: BorderRadius.circular(16)),
          child: SelectableText(secret,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 16,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w700,
                  color: strong)),
        ),
        SizedBox(height: 12),
        Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (_onPhone)
                PillButton('Open authenticator app',
                    icon: Icons.phonelink_lock, onTap: () => _open(context)),
              PillButton('Copy key', icon: Icons.copy, filled: false,
                  onTap: () async {
                await Clipboard.setData(ClipboardData(text: secret));
                if (context.mounted) toast(context, 'Key copied');
              }),
            ]),
        SizedBox(height: 20),
        PanelActions(onConfirm: onDone, confirm: 'I have added it'),
      ]);
}

/// The one-time backup codes, to copy and keep.
class _BackupCodes extends StatelessWidget {
  const _BackupCodes({required this.codes, required this.onDone});
  final List<String> codes;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: tint, borderRadius: BorderRadius.circular(16)),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (final c in codes)
              SizedBox(
                width: 130,
                child: SelectableText(c,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 16,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                        color: strong)),
              ),
          ]),
        ),
        SizedBox(height: 12),
        Center(
          child: PillButton('Copy all codes', icon: Icons.copy, filled: false,
              onTap: () async {
            await Clipboard.setData(ClipboardData(text: codes.join('\n')));
            if (context.mounted) toast(context, 'Codes copied');
          }),
        ),
        SizedBox(height: 14),
        PanelNote('Keep them somewhere private, such as a password manager.',
            icon: Icons.lock_outline),
        SizedBox(height: 20),
        PanelActions(
            onConfirm: onDone, confirm: 'I have saved them', cancel: null),
      ]);
}
