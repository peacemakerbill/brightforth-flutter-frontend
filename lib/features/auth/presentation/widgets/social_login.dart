// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/auth_repository.dart';

const _store = FlutterSecureStorage();

class SocialProvider {
  const SocialProvider(this.id, this.name);
  final String id;
  final String name;
}

/// The three sign-in providers. The buttons always show; the server says which ones are set up.
const socialProviders = <SocialProvider>[
  SocialProvider('google', 'Google'),
  SocialProvider('github', 'GitHub'),
  SocialProvider('facebook', 'Facebook'),
];

/// The providers the server has keys for and the admin has switched on. Null when the server cannot be reached.
Future<Set<String>?> loadSocialProviders() async {
  try {
    final list = await AuthRepository.getSocialProviders() as List;
    return {for (final p in list) p.toString()};
  } catch (_) {
    return null;
  }
}

/// The secret kept before the person left for the provider. Only its hash was sent.
Future<String?> savedSocialVerifier() => _store.read(key: 'socialVerifier');

/// What a returning web page was given by the provider: a one time ticket, or an error to show.
String? returnedTicket() =>
    kIsWeb ? Uri.base.queryParameters['bf_ticket'] : null;
String? returnedError() => kIsWeb ? Uri.base.queryParameters['bf_error'] : null;

/// Asks the person for the rest of their details when a provider did not give enough to create an account.
typedef NeedDetails = Future<Map<String, dynamic>?> Function(
    Map<String, dynamic> known);

/// Sends the person to the provider. On the web the page is replaced and comes back with a ticket.
/// On a phone or desktop the browser shows an 8 digit code, which is asked for here.
Future<void> startSocial(BuildContext context, String provider,
    {required NeedDetails details, required VoidCallback signedIn}) async {
  final verifier = '${Api.newKey()}${Api.newKey()}';
  await _store.write(key: 'socialVerifier', value: verifier);
  final challenge = sha256.convert(utf8.encode(verifier)).toString();
  final query = {
    'challenge': challenge,
    if (kIsWeb)
      'returnTo': Uri(
              scheme: Uri.base.scheme,
              host: Uri.base.host,
              port: Uri.base.port,
              path: Uri.base.path)
          .toString(),
  };
  final url = Uri.parse('$auth/auth/social/$provider/start')
      .replace(queryParameters: query);
  await launchUrl(url,
      mode: LaunchMode.externalApplication, webOnlyWindowName: '_self');
  if (kIsWeb || !context.mounted) return;
  final v = await ask(
      context,
      'Finish in your browser, then type the code it shows you',
      ['8-digit code']);
  if (v == null || !context.mounted) return;
  await finishSocial(context, {'verifier': verifier, 'code': v[0]},
      details: details, signedIn: signedIn);
}

/// The last step: trade the ticket or code for a session, asking for more details or a security code when the server needs them.
Future<void> finishSocial(BuildContext context, Map<String, dynamic> proof,
    {required NeedDetails details, required VoidCallback signedIn}) async {
  var extra = <String, dynamic>{};
  String? method;
  while (true) {
    try {
      final r = await AuthRepository.postSocialFinish({...proof, ...extra});
      if (r['signup'] != null) {
        final given = await details(Map<String, dynamic>.from(r['signup']));
        if (given == null) return;
        extra = {'details': given};
        continue;
      }
      await Api.adopt(r);
      signedIn();
      return;
    } on DioException catch (e) {
      if (e.response?.statusCode != 428 || !context.mounted) rethrow;
      final data = e.response?.data;
      final asked = data is Map ? data['method'] : null;
      // Someone who uses an authenticator app may not have it with them. They can ask for a code by email instead.
      if (asked == 'totp' && method == null) {
        final how = await pickOne<String>(
            context,
            'Confirm it is you',
            [
              PickOption('totp', 'Use my authenticator app',
                  subtitle: 'The 6-digit code in the app',
                  icon: Icons.phonelink_lock),
              PickOption('otp', 'Email me a code instead',
                  subtitle: 'For when your phone is not with you',
                  icon: Icons.mail_outline),
            ],
            subtitle: Api.message(e));
        if (how == null) return;
        if (how == 'otp') {
          method = 'otp';
          extra = {
            'details': {'method': 'otp'}
          };
          continue;
        }
      }
      if (!context.mounted) return;
      final v = await ask(context, Api.message(e), ['Code']);
      if (v == null) return;
      extra = {
        'details': {'code': v[0], if (method != null) 'method': method}
      };
    }
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.id);
  final String id;

  /// The pictures are the providers' own marks. GitHub is drawn in white on a dark screen.
  @override
  Widget build(BuildContext context) {
    final dark = Look.dark;
    final file = switch (id) {
      'github' => dark ? 'social_github_white' : 'social_github',
      _ => 'social_$id',
    };
    return Image.asset('assets/logos/social/$file.png',
        width: 24, height: 24, filterQuality: FilterQuality.medium);
  }
}

/// "Continue with" buttons for every provider, two to a row. An odd one out takes the whole last row. They always look the same. One the server has no keys for explains itself when pressed.
class SocialButtons extends StatelessWidget {
  const SocialButtons(
      {super.key,
      required this.enabled,
      required this.onPick,
      this.busy = false});

  /// Null while the list is loading or when the server could not be reached.
  final Set<String>? enabled;
  final ValueChanged<String> onPick;
  final bool busy;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        final width = (box.maxWidth - 10) / 2;
        final last = socialProviders.length - 1;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (i, p) in socialProviders.indexed)
            SizedBox(
              width: i == last && socialProviders.length.isOdd ? box.maxWidth : width,
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => onPick(p.id),
                icon: _Mark(p.id),
                label: Text(p.name),
              ),
            ),
        ]);
      });
}
