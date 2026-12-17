import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/auth_repository.dart';

String? _newPassword(String? v) =>
    (v ?? '').length < 10 ? 'At least 10 characters' : null;

class _Page extends StatelessWidget {
  const _Page(this.title, this.formKey, this.children);
  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: formKey,
                child: Column(children: [
                  for (final w in children)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12), child: w),
                ]),
              ),
            ),
          ),
        ),
      );
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final code = TextEditingController();
  final password = TextEditingController();
  bool sent = false, busy = false, sms = false;

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    await attempt(context, () async {
      if (!sent) {
        await AuthRepository.postPasswordForgot(
            {'email': email.text.trim(), 'channel': sms ? 'SMS' : 'EMAIL'});
        if (mounted) setState(() => sent = true);
      } else {
        await AuthRepository.postPasswordReset({
          'email': email.text.trim(),
          'code': code.text.trim(),
          'newPassword': password.text,
        });
        if (!mounted) return;
        toast(context, 'Password changed. Sign in with your new password');
        Navigator.pop(context);
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => _Page('Forgot password', form, [
        Text(sent
            ? 'If that account exists, a 6 digit code is on its way. It works for 15 minutes.'
            : 'Enter your email, username or phone number and we will send you a code.'),
        TextFormField(
          controller: email,
          enabled: !sent,
          keyboardType: TextInputType.emailAddress,
          validator: (v) => (v ?? '').trim().isEmpty
              ? 'Enter your email, username or phone number'
              : null,
          decoration: const InputDecoration(
              labelText: 'Email, username or phone',
              prefixIcon: Icon(Icons.person_outline)),
        ),
        if (!sent)
          SwitchListTile(
            title: const Text('Send the code by SMS'),
            subtitle: const Text(
                'Works if your phone number is verified. Otherwise it goes to your email.'),
            value: sms,
            onChanged: (v) => setState(() => sms = v),
          ),
        if (sent) ...[
          TextFormField(
            controller: code,
            keyboardType: TextInputType.number,
            validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                ? null
                : 'Enter the 6 digit code',
            decoration: const InputDecoration(
                labelText: 'Code', prefixIcon: Icon(Icons.pin_outlined)),
          ),
          TextFormField(
            controller: password,
            obscureText: true,
            validator: _newPassword,
            decoration: const InputDecoration(
                labelText: 'New password',
                prefixIcon: Icon(Icons.lock_outline)),
          ),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: busy ? null : submit,
            child: Text(sent ? 'Change password' : 'Send code'),
          ),
        ),
      ]);
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final form = GlobalKey<FormState>();
  final current = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    current.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    await attempt(context, () async {
      final res = await AuthRepository.postPasswordChange(
          {'currentPassword': current.text, 'newPassword': password.text});
      await Api.adopt(res);
      if (!mounted) return;
      toast(context, 'Password changed. Your other devices were signed out');
      Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  Widget field(TextEditingController c, String label,
          String? Function(String?) validator) =>
      TextFormField(
        controller: c,
        obscureText: true,
        validator: validator,
        decoration: InputDecoration(
            labelText: label, prefixIcon: const Icon(Icons.lock_outline)),
      );

  @override
  Widget build(BuildContext context) => _Page('Change password', form, [
        field(current, 'Current password',
            (v) => (v ?? '').isEmpty ? 'Required' : null),
        field(password, 'New password', _newPassword),
        field(confirm, 'Confirm new password',
            (v) => v == password.text ? null : 'Passwords do not match'),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: busy ? null : submit,
            child: const Text('Change password'),
          ),
        ),
      ]);
}
