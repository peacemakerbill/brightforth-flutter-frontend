// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/launch.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/brand.dart';
import '../../../../core/widgets/details_form.dart';
import '../../../account/presentation/screens/security.dart';
import '../widgets/social_login.dart';
import '../../data/repositories/auth_repository.dart';

/// Everything the page can show in its content area. Moving between them never opens a new page.
enum _View {
  signIn,
  signUp,
  details,
  forgot,
  reset,
  resend,
  complete,
  activate
}

String? _newPassword(String? v) =>
    (v ?? '').length < 10 ? 'At least 10 characters' : null;

/// Sign in, create an account, forgot password, reset and resend activation, all on one page.
/// The brand panel stays where it is and only the content area changes.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignedIn});
  final VoidCallback onSignedIn;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static bool _ticketUsed = false;
  static bool _errorShown = false;

  _View view = _View.signIn;
  final signInKey = GlobalKey<FormState>();
  final signUpKey = GlobalKey<FormState>();
  final detailsKey = GlobalKey<FormState>();
  final forgotKey = GlobalKey<FormState>();
  final resetKey = GlobalKey<FormState>();
  final resendKey = GlobalKey<FormState>();
  final completeKey = GlobalKey<FormState>();

  final details = DetailsController();
  DetailsController? social;
  Completer<Map<String, dynamic>?>? pending;
  String socialEmail = '';

  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  final code = TextEditingController();
  final newPassword = TextEditingController();

  bool busy = false, hide = true, sms = false;

  /// Where the activation link went, shown on the check your email page.
  String sentTo = '';
  String? note;
  Set<String>? providers;

  @override
  void initState() {
    super.initState();
    if (Launch.activated) {
      Launch.activated = false;
      note = 'Your account is activated. Sign in to continue.';
    }
    loadSocialProviders().then((v) {
      if (mounted) setState(() => providers = v);
    });
    final error = returnedError();
    if (error != null && !_errorShown) {
      _errorShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, error);
      });
    }
    final ticket = returnedTicket();
    if (ticket != null && !_ticketUsed) {
      _ticketUsed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => finishReturn(ticket));
    }
  }

  @override
  void dispose() {
    final waiting = pending;
    if (waiting != null && !waiting.isCompleted) waiting.complete(null);
    details.dispose();
    social?.dispose();
    for (final c in [email, password, confirm, code, newPassword]) {
      c.dispose();
    }
    super.dispose();
  }

  void go(_View next, {String? message}) {
    FocusScope.of(context).unfocus();
    setState(() {
      view = next;
      note = message;
      busy = false;
    });
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    await attempt(context, action);
    if (mounted) setState(() => busy = false);
  }

  // ---------------------------------------------------------------- password sign in and sign up

  Future<void> signIn() async {
    if (!signInKey.currentState!.validate()) return;
    await run(() async {
      try {
        final ok = await signInWithCode(context, 'login',
            {'email': email.text.trim(), 'password': password.text});
        if (ok) widget.onSignedIn();
      } on DioException catch (e) {
        final d = e.response?.data;
        if (e.response?.statusCode == 403 &&
            d is Map &&
            d['code'] == 'ACTIVATION_REQUIRED') {
          if (!mounted) return;
          sentTo = (d['email'] ?? email.text.trim()).toString();
          go(_View.activate,
              message:
                  'Your account is not activated yet. We just sent you a new link.');
          return;
        }
        rethrow;
      }
    });
  }

  void continueSignUp() {
    if (!signUpKey.currentState!.validate()) return;
    go(_View.details);
  }

  Future<void> createAccount() async {
    if (!detailsKey.currentState!.validate()) {
      toast(context, 'Please check the highlighted fields');
      return;
    }
    await run(() async {
      final r = await AuthRepository.postRegister({
        'email': email.text.trim(),
        'password': password.text,
        ...details.toJson(),
      });
      if (!mounted) return;
      if (r is Map && r['token'] != null) {
        await Api.adopt(r);
        widget.onSignedIn();
        return;
      }
      sentTo = email.text.trim();
      password.clear();
      confirm.clear();
      go(_View.activate);
    });
  }

  Future<void> sendLinkAgain() async {
    await run(() async {
      final r = await AuthRepository.postActivationResend(
          {'email': sentTo.isEmpty ? email.text.trim() : sentTo});
      if (mounted) {
        setState(() => note = (r['message'] ?? 'Check your email.').toString());
      }
    });
  }

  // ---------------------------------------------------------------- forgotten password and activation

  Future<void> sendCode() async {
    if (!forgotKey.currentState!.validate()) return;
    await run(() async {
      await AuthRepository.postPasswordForgot(
          {'email': email.text.trim(), 'channel': sms ? 'SMS' : 'EMAIL'});
      if (!mounted) return;
      go(_View.reset,
          message:
              'If that account exists, a 6 digit code is on its way. It works for 15 minutes.');
    });
  }

  Future<void> resetPassword() async {
    if (!resetKey.currentState!.validate()) return;
    await run(() async {
      await AuthRepository.postPasswordReset({
        'email': email.text.trim(),
        'code': code.text.trim(),
        'newPassword': newPassword.text,
      });
      if (!mounted) return;
      code.clear();
      newPassword.clear();
      password.clear();
      go(_View.signIn,
          message: 'Password changed. Sign in with your new password.');
    });
  }

  Future<void> resendActivation() async {
    if (!resendKey.currentState!.validate()) return;
    await run(() async {
      final r = await AuthRepository.postActivationResend(
          {'email': email.text.trim()});
      if (mounted) {
        setState(() => note = (r['message'] ?? 'Check your email.').toString());
      }
    });
  }

  // ---------------------------------------------------------------- Google, GitHub, Facebook and Apple

  Future<Map<String, dynamic>?> needDetails(Map<String, dynamic> known) {
    social?.dispose();
    social = DetailsController(known);
    socialEmail = (known['email'] ?? '').toString();
    final waiting = Completer<Map<String, dynamic>?>();
    pending = waiting;
    go(_View.complete);
    return waiting.future;
  }

  Future<void> finishReturn(String ticket) async {
    if (!mounted) return;
    final verifier = await savedSocialVerifier();
    if (verifier == null || !mounted) return;
    await run(() => finishSocial(
        context, {'verifier': verifier, 'ticket': ticket},
        details: needDetails, signedIn: widget.onSignedIn));
    if (mounted && view == _View.complete) go(_View.signIn);
  }

  Future<void> pick(String id) async {
    final name = socialProviders.firstWhere((p) => p.id == id).name;
    var known = providers;
    if (known == null) {
      known = await loadSocialProviders();
      if (mounted) setState(() => providers = known);
    }
    if (!mounted) return;
    if (known == null) {
      toast(context,
          'Cannot reach the server. Check your connection and try again.');
      return;
    }
    if (!known.contains(id)) {
      toast(context,
          '$name sign-in is not set up on this server yet. Add its keys to the auth service and switch it on in the admin settings.');
      return;
    }
    await run(() => startSocial(context, id,
        details: needDetails, signedIn: widget.onSignedIn));
    if (mounted && view == _View.complete) go(_View.signIn);
  }

  void cancelComplete() {
    final waiting = pending;
    if (waiting != null && !waiting.isCompleted) waiting.complete(null);
    go(_View.signIn);
  }

  // ---------------------------------------------------------------- pieces

  Widget title(String text, [String? sub]) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text,
              style: TextStyle(
                  fontSize: 28,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: strong)),
          if (sub != null) ...[
            const SizedBox(height: 8),
            Text(sub, style: TextStyle(color: inkMuted, height: 1.45)),
          ],
        ]),
      );

  Widget banner(String text) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Look.p.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 20, color: accent),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text, style: TextStyle(color: strong, height: 1.4))),
        ]),
      );

  Widget gap([double h = 14]) => SizedBox(height: h);

  Widget primary(String label, VoidCallback? onTap) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : onTap,
          child: busy
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: Colors.white))
              : Text(label),
        ),
      );

  Widget link(String label, VoidCallback onTap) =>
      TextButton(onPressed: busy ? null : onTap, child: Text(label));

  Widget passwordField(TextEditingController c, String label,
          {String? Function(String?)? validator, VoidCallback? onDone}) =>
      TextFormField(
        controller: c,
        obscureText: hide,
        validator: validator ?? notEmpty,
        onFieldSubmitted: (_) => onDone?.call(),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: hide ? 'Show' : 'Hide',
            icon: Icon(hide
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined),
            onPressed: () => setState(() => hide = !hide),
          ),
        ),
      );

  Widget providersBlock() => Column(children: [
        gap(22),
        Row(children: [
          Expanded(child: Divider()),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text('or continue with',
                  style: TextStyle(color: inkMuted, fontSize: 13))),
          Expanded(child: Divider()),
        ]),
        gap(16),
        SocialButtons(enabled: providers, onPick: pick, busy: busy),
      ]);

  // ---------------------------------------------------------------- the views

  Widget signInView() => Form(
        key: signInKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title('Welcome back', 'Sign in to continue to Brightforth.'),
          if (note != null) banner(note!),
          Field(email, 'Email or username', Icons.mail_outline,
              keyboard: TextInputType.emailAddress,
              validator: (v) => (v ?? '').trim().isEmpty
                  ? 'Enter your email or username'
                  : null),
          gap(),
          passwordField(password, 'Password', onDone: signIn),
          Align(
            alignment: Alignment.centerRight,
            child: link('Forgot password?', () => go(_View.forgot)),
          ),
          gap(4),
          primary('Sign in', signIn),
          providersBlock(),
          gap(18),
          Center(
            child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('New here?', style: TextStyle(color: inkMuted)),
                  link('Create an account', () => go(_View.signUp)),
                ]),
          ),
          Center(
              child: link(
                  "Didn't get your activation link?", () => go(_View.resend))),
        ]),
      );

  Widget signUpView() => Form(
        key: signUpKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title('Create your account',
              'Step 1 of 2. Your sign in details. We will create your username from your name.'),
          Field(email, 'Email', Icons.mail_outline,
              keyboard: TextInputType.emailAddress,
              validator: (v) =>
                  (v ?? '').contains('@') ? null : 'Enter a valid email'),
          gap(),
          passwordField(password, 'Password', validator: _newPassword),
          gap(),
          passwordField(confirm, 'Confirm password',
              validator: (v) =>
                  v == password.text ? null : 'Passwords do not match',
              onDone: continueSignUp),
          gap(22),
          primary('Continue', continueSignUp),
          providersBlock(),
          gap(18),
          Center(
            child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Already have an account?',
                      style: TextStyle(color: inkMuted)),
                  link('Sign in', () => go(_View.signIn)),
                ]),
          ),
        ]),
      );

  Widget detailsView() => Form(
        key: detailsKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title('Tell us about you',
              'Step 2 of 2. We need this to keep money and accounts safe.'),
          DetailsFields(details),
          gap(24),
          primary('Create account', createAccount),
          gap(6),
          Center(child: link('Back', () => go(_View.signUp))),
        ]),
      );

  Widget forgotView() => Form(
        key: forgotKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title('Forgot your password?',
              'Enter your email, username or phone number and we will send you a code.'),
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            onFieldSubmitted: (_) => sendCode(),
            validator: (v) => (v ?? '').trim().isEmpty
                ? 'Enter your email, username or phone number'
                : null,
            decoration: const InputDecoration(
                labelText: 'Email, username or phone',
                prefixIcon: Icon(Icons.person_outline)),
          ),
          gap(),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                  value: false,
                  icon: Icon(Icons.mail_outline),
                  label: Text('By email')),
              ButtonSegment(
                  value: true,
                  icon: Icon(Icons.sms_outlined),
                  label: Text('By SMS')),
            ],
            selected: {sms},
            onSelectionChanged: (s) => setState(() => sms = s.first),
          ),
          if (sms) ...[
            gap(8),
            Text(
                'SMS works if your phone number is verified. Otherwise the code goes to your email.',
                style: TextStyle(color: inkMuted, fontSize: 13, height: 1.4)),
          ],
          gap(22),
          primary('Send code', sendCode),
          gap(6),
          Center(child: link('Back to sign in', () => go(_View.signIn))),
        ]),
      );

  Widget resetView() => Form(
        key: resetKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title('Set a new password'),
          if (note != null) banner(note!),
          TextFormField(
            controller: code,
            keyboardType: TextInputType.number,
            validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                ? null
                : 'Enter the 6 digit code',
            decoration: const InputDecoration(
                labelText: 'Code', prefixIcon: Icon(Icons.pin_outlined)),
          ),
          gap(),
          passwordField(newPassword, 'New password',
              validator: _newPassword, onDone: resetPassword),
          gap(22),
          primary('Change password', resetPassword),
          gap(6),
          Center(
              child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                link('Send the code again', () => go(_View.forgot)),
                link('Back to sign in', () => go(_View.signIn)),
              ])),
        ]),
      );

  Widget resendView() => Form(
        key: resendKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title('Resend your activation link',
              'We will send a new link to the email on your account.'),
          if (note != null) banner(note!),
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            onFieldSubmitted: (_) => resendActivation(),
            validator: (v) => (v ?? '').trim().isEmpty
                ? 'Enter your email or username'
                : null,
            decoration: const InputDecoration(
                labelText: 'Email or username',
                prefixIcon: Icon(Icons.mail_outline)),
          ),
          gap(22),
          primary(note == null ? 'Send the link' : 'Send it again',
              resendActivation),
          gap(6),
          Center(child: link('Back to sign in', () => go(_View.signIn))),
        ]),
      );

  Widget activateView() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(
          child: CircleAvatar(
              radius: 36,
              backgroundColor: tint,
              child: Icon(Icons.mark_email_read_outlined,
                  size: 34, color: strong)),
        ),
        gap(20),
        title('Check your email',
            'We sent an activation link to $sentTo. Open it to activate your account, then come back and sign in. If you cannot see it, look in your spam folder.'),
        if (note != null) banner(note!),
        primary('Go to sign in', () => go(_View.signIn)),
        gap(6),
        Center(child: link('Send the link again', sendLinkAgain)),
        Center(child: link('Use a different email', () => go(_View.signUp))),
      ]);

  Widget completeView() => Form(
        key: completeKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title('Almost there',
              'Creating your account for $socialEmail. We need a few more details.'),
          if (social != null) DetailsFields(social!),
          gap(24),
          primary('Create account', () {
            if (!completeKey.currentState!.validate()) return;
            final waiting = pending;
            if (waiting != null && !waiting.isCompleted) {
              setState(() => busy = true);
              waiting.complete(social!.toJson());
            }
          }),
          gap(6),
          Center(child: link('Cancel', cancelComplete)),
        ]),
      );

  Widget current() {
    switch (view) {
      case _View.signIn:
        return signInView();
      case _View.signUp:
        return signUpView();
      case _View.details:
        return detailsView();
      case _View.forgot:
        return forgotView();
      case _View.reset:
        return resetView();
      case _View.resend:
        return resendView();
      case _View.complete:
        return completeView();
      case _View.activate:
        return activateView();
    }
  }

  Widget content() => AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (now, before) => Stack(
              alignment: Alignment.topCenter,
              children: [...before, if (now != null) now]),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position:
                  Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero)
                      .animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(key: ValueKey(view), child: current()),
        ),
      );

  Widget brand() => Container(
        color: ink,
        padding: const EdgeInsets.all(56),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrandLogo(height: 68),
            SizedBox(height: 32),
            Text("Your future doesn't have to look like your past.",
                style: TextStyle(
                    fontSize: 26,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: paper)),
            SizedBox(height: 36),
            _Point(Icons.lightbulb_outline, 'Get your ideas funded'),
            _Point(Icons.handshake_outlined, 'Get help clearing a debt'),
            _Point(Icons.lock_outline,
                'Funds held in escrow until work is proven'),
            _Point(Icons.groups_outlined, 'Chat, call and build your network'),
          ],
        ),
      );

  Widget page(bool wide) => Center(
        child: SingleChildScrollView(
          padding:
              EdgeInsets.symmetric(horizontal: 24, vertical: wide ? 40 : 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!wide) ...[
                BrandLogo(height: 44, onDark: Look.dark),
                SizedBox(height: 28),
              ],
              content(),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: view == _View.signIn,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (view == _View.complete) {
            cancelComplete();
          } else {
            go(view == _View.details ? _View.signUp : _View.signIn);
          }
        },
        child: Scaffold(
          body: LayoutBuilder(
            builder: (c, box) => box.maxWidth >= 1000
                ? Row(children: [
                    Expanded(flex: 4, child: brand()),
                    Expanded(flex: 6, child: page(true)),
                  ])
                : SafeArea(child: page(false)),
          ),
        ),
      );
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Icon(icon, color: coral),
          const SizedBox(width: 12),
          Flexible(
              child: Text(text, style: TextStyle(color: paper, fontSize: 16))),
        ]),
      );
}
