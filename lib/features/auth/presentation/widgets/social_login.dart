import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/details_form.dart';
import '../../data/repositories/auth_repository.dart';

const _names = {
  'google': 'Google',
  'facebook': 'Facebook',
  'github': 'GitHub',
  'apple': 'Apple',
};
const _icons = {
  'google': Icons.g_mobiledata,
  'facebook': Icons.facebook,
  'github': Icons.code,
  'apple': Icons.apple,
};

/// "Continue with ..." buttons. Shows only the providers the server has keys for and the admin has on.
class SocialButtons extends StatefulWidget {
  const SocialButtons({super.key, required this.onSignedIn});
  final VoidCallback onSignedIn;
  @override
  State<SocialButtons> createState() => _SocialButtonsState();
}

class _SocialButtonsState extends State<SocialButtons> {
  static const _store = FlutterSecureStorage();
  static bool _ticketUsed = false;
  static bool _errorShown = false;
  List providers = [];

  @override
  void initState() {
    super.initState();
    load();
    final error = Uri.base.queryParameters['bf_error'];
    if (kIsWeb && error != null && !_errorShown) {
      _errorShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, error);
      });
    }
    final ticket = Uri.base.queryParameters['bf_ticket'];
    if (kIsWeb && ticket != null && !_ticketUsed) {
      _ticketUsed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final verifier = await _store.read(key: 'socialVerifier');
        if (verifier == null || !mounted) return;
        await finish({'verifier': verifier, 'ticket': ticket});
      });
    }
  }

  Future<void> load() async {
    try {
      final list = await AuthRepository.getSocialProviders() as List;
      if (mounted) setState(() => providers = list);
    } catch (_) {
      // No buttons if the server cannot be reached. Password sign-in still works.
    }
  }

  Future<void> start(String provider) => attempt(context, () async {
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
        if (kIsWeb || !mounted) return;
        final v = await ask(
            context,
            'Finish in your browser, then type the code it shows you',
            ['8-digit code']);
        if (v == null || !mounted) return;
        await finish({'verifier': verifier, 'code': v[0]});
      });

  Future<void> finish(Map<String, dynamic> proof) => attempt(context, () async {
        var extra = <String, dynamic>{};
        while (true) {
          try {
            final r =
                await AuthRepository.postSocialFinish({...proof, ...extra});
            if (r['signup'] != null) {
              if (!mounted) return;
              final details = await Navigator.push<Map<String, dynamic>>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => _CompleteSignup(
                          Map<String, dynamic>.from(r['signup']))));
              if (details == null) return;
              extra = {'details': details};
              continue;
            }
            await Api.adopt(r);
            widget.onSignedIn();
            return;
          } on DioException catch (e) {
            if (e.response?.statusCode != 428 || !mounted) rethrow;
            final v = await ask(context, Api.message(e), ['Code']);
            if (v == null) return;
            extra = {
              'details': {'code': v[0]}
            };
          }
        }
      });

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final p in providers)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => start(p.toString()),
                icon: Icon(_icons[p] ?? Icons.login),
                label: Text('Continue with ${_names[p] ?? p}'),
              ),
            ),
          ),
      ]);
}

class _CompleteSignup extends StatefulWidget {
  const _CompleteSignup(this.known);
  final Map<String, dynamic> known;
  @override
  State<_CompleteSignup> createState() => _CompleteSignupState();
}

class _CompleteSignupState extends State<_CompleteSignup> {
  final form = GlobalKey<FormState>();
  late final details = DetailsController(widget.known);

  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Almost there')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: form,
              child: ListView(padding: const EdgeInsets.all(20), children: [
                Text('Creating your account for ${widget.known['email']}'),
                DetailsFields(details),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(context, details.toJson());
                    }
                  },
                  child: const Text('Create account'),
                ),
              ]),
            ),
          ),
        ),
      );
}
