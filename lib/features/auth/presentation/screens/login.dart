// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/brand.dart';
import '../../../../core/widgets/details_form.dart';
import 'password.dart';
import '../../../account/presentation/screens/security.dart';
import '../widgets/social_login.dart';
import '../../data/repositories/auth_repository.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignedIn});
  final VoidCallback onSignedIn;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final form = GlobalKey<FormState>();
  final details = DetailsController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool register = false, busy = false, hide = true;

  @override
  void dispose() {
    details.dispose();
    email.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) {
      toast(context, 'Please check the highlighted fields');
      return;
    }
    setState(() => busy = true);
    await attempt(context, () async {
      final ok =
          await signInWithCode(context, register ? 'register' : 'login', {
        'email': email.text.trim(),
        'password': password.text,
        if (register) ...details.toJson(),
      });
      if (ok) widget.onSignedIn();
    });
    if (mounted) setState(() => busy = false);
  }

  Widget brand() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [ink, Color(0xFF2A2A33)],
          ),
        ),
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrandLogo(height: 68),
            SizedBox(height: 28),
            Text("Your future doesn't have to look like your past.",
                style: TextStyle(fontSize: 22, color: accent, height: 1.4)),
            SizedBox(height: 36),
            _Point(Icons.lightbulb_outline, 'Get your ideas funded'),
            _Point(Icons.handshake_outlined, 'Get help clearing a debt'),
            _Point(Icons.lock_outline,
                'Funds held in escrow until work is proven'),
            _Point(Icons.groups_outlined, 'Chat, call and build your network'),
          ],
        ),
      );

  Widget formCard() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: register ? 680 : 440),
            child: Card(
              color: surface,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: form,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (MediaQuery.sizeOf(context).width < 1000) ...[
                      BrandLogo(height: 46, onDark: Look.dark),
                      SizedBox(height: 24),
                    ],
                    Text(register ? 'Create your account' : 'Welcome back',
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: strong)),
                    const SizedBox(height: 6),
                    Text(
                        register
                            ? 'We will create your username from your name.'
                            : 'Sign in to continue to Brightforth.',
                        textAlign: TextAlign.center),
                    if (register) DetailsFields(details),
                    if (register)
                      const SectionTitle('Sign in details')
                    else
                      const SizedBox(height: 24),
                    Field(email, register ? 'Email' : 'Email or username',
                        Icons.mail_outline,
                        keyboard: TextInputType.emailAddress,
                        validator: (v) => register
                            ? ((v ?? '').contains('@')
                                ? null
                                : 'Enter a valid email')
                            : ((v ?? '').trim().isEmpty
                                ? 'Enter your email or username'
                                : null)),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: password,
                      obscureText: hide,
                      onFieldSubmitted: (_) {
                        if (!register && !busy) submit();
                      },
                      validator: (v) => register && (v ?? '').length < 10
                          ? 'At least 10 characters'
                          : notEmpty(v),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(hide
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => hide = !hide),
                        ),
                      ),
                    ),
                    if (register) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirm,
                        obscureText: hide,
                        validator: (v) => v == password.text
                            ? null
                            : 'Passwords do not match',
                        decoration: const InputDecoration(
                            labelText: 'Confirm password',
                            prefixIcon: Icon(Icons.lock_outline)),
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: busy ? null : submit,
                        child: busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : Text(register ? 'Create account' : 'Sign in'),
                      ),
                    ),
                    SocialButtons(onSignedIn: widget.onSignedIn),
                    const SizedBox(height: 8),
                    if (!register)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const ForgotPasswordScreen())),
                        child: const Text('Forgot password?'),
                      ),
                    if (!register)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => attempt(context, () async {
                                  final v = await ask(
                                      context,
                                      'Resend activation link',
                                      ['Email or username']);
                                  if (v == null) return;
                                  final r =
                                      await AuthRepository.postActivationResend(
                                          {'email': v[0]});
                                  if (mounted) {
                                    toast(context, r['message'].toString());
                                  }
                                }),
                        child: const Text("Didn't get your activation link?"),
                      ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() => register = !register),
                      child: Text(register
                          ? 'I already have an account'
                          : 'New here? Create an account'),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: LayoutBuilder(
          builder: (c, box) => box.maxWidth >= 1000
              ? Row(children: [
                  Expanded(flex: 4, child: brand()),
                  Expanded(flex: 6, child: formCard()),
                ])
              : SafeArea(child: formCard()),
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
          Icon(icon, color: accent),
          const SizedBox(width: 12),
          Flexible(
              child: Text(text,
                  style: const TextStyle(color: paper, fontSize: 16))),
        ]),
      );
}
