import 'package:flutter/material.dart';
import '../api.dart';
import '../ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignedIn});
  final VoidCallback onSignedIn;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final name = TextEditingController(), email = TextEditingController();
  final phone = TextEditingController(), password = TextEditingController();
  bool register = false, busy = false;

  Future<void> submit() async {
    setState(() => busy = true);
    await attempt(context, () async {
      await Api.signIn(register ? 'register' : 'login', {
        'email': email.text.trim(),
        'password': password.text,
        if (register) 'name': name.text.trim(),
        if (register) 'phone': phone.text.trim(),
      });
      widget.onSignedIn();
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  const Text('Brightforth',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w700,
                          color: forest)),
                  const Text("Your future doesn't have to look like your past.",
                      textAlign: TextAlign.center),
                  const SizedBox(height: 28),
                  if (register)
                    TextField(
                        controller: name,
                        decoration:
                            const InputDecoration(labelText: 'Full name')),
                  if (register)
                    TextField(
                        controller: phone,
                        decoration: const InputDecoration(
                            labelText: 'Phone, e.g. 254712345678')),
                  TextField(
                      controller: email,
                      decoration: const InputDecoration(labelText: 'Email')),
                  TextField(
                      controller: password,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Password (10+ characters)')),
                  const SizedBox(height: 20),
                  FilledButton(
                      onPressed: busy ? null : submit,
                      child: Text(register ? 'Create account' : 'Sign in')),
                  TextButton(
                      onPressed: () => setState(() => register = !register),
                      child: Text(register
                          ? 'I already have an account'
                          : 'Create an account')),
                ]),
          ),
        ),
      );
}
