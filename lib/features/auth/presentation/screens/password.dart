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
