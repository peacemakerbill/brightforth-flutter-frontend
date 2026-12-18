// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/auth_repository.dart';

/// The step after the password: an OTP, an authenticator code, or a number to enter on another device.
class SecondStepDialog extends StatefulWidget {
  const SecondStepDialog(
      {super.key, required this.path, required this.body, required this.first});
  final String path;
  final Map<String, dynamic> body;
  final Map<dynamic, dynamic> first;
  @override
  State<SecondStepDialog> createState() => _SecondStepDialogState();
}

class _SecondStepDialogState extends State<SecondStepDialog> {
  final code = TextEditingController();
  late Map<dynamic, dynamic> step = widget.first;
  String? error;
  bool busy = false, polling = false;
  Timer? timer;

  String get method => step['method'] as String;

  @override
  void dispose() {
    timer?.cancel();
    code.dispose();
    super.dispose();
  }

  Future<void> send(Map<String, dynamic> extra) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.signIn(widget.path, {...widget.body, ...extra});
      if (mounted) Navigator.pop(context, true);
      return;
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 428 &&
          data is Map &&
          data['methods'] != null) {
        step = data;
        code.clear();
        watch();
      } else {
        error = Api.message(e);
      }
    }
    if (mounted) setState(() => busy = false);
  }

  void pick(String m) {
    timer?.cancel();
    send({'method': m});
  }

  void watch() {
    timer?.cancel();
    if (method != 'prompt') return;
    timer = Timer.periodic(const Duration(milliseconds: 2500), (t) async {
      if (polling) return;
      polling = true;
      try {
        final res = await AuthRepository.postLoginPrompt(
            {'id': step['promptId'], 'secret': step['promptSecret']});
        if (res['token'] != null && mounted && t.isActive) {
          t.cancel();
          await Api.adopt(res);
          if (mounted) Navigator.pop(context, true);
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 401 && t.isActive) {
          t.cancel();
          if (mounted) setState(() => error = Api.message(e));
        }
      } finally {
        polling = false;
      }
    });
  }

  (IconData, String) way(String m) => switch (m) {
        'totp' => (Icons.phonelink_lock_outlined, 'Use my authenticator app'),
        'prompt' => (
            Icons.touch_app_outlined,
            'Get a prompt and enter a number'
          ),
        _ => (
            Icons.sms_outlined,
            method == 'otp' ? 'Send the OTP again' : 'Send me an OTP'
          ),
      };

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text("Verify it's you"),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(step['message'].toString(), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  if (method == 'prompt')
                    Text('${step['number']}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 64,
                            fontWeight: FontWeight.w700,
                            color: strong))
                  else ...[
                    TextField(
                      controller: code,
                      autofocus: true,
                      onSubmitted: (v) =>
                          send({'method': method, 'code': v.trim()}),
                      decoration: const InputDecoration(labelText: 'Code'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => send(
                              {'method': method, 'code': code.text.trim()}),
                      child: const Text('Verify'),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 16),
                  const Text('Try another way',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  for (final m in (step['methods'] as List).cast<String>())
                    if (m != method || m == 'otp')
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        enabled: !busy,
                        leading: Icon(way(m).$1),
                        title: Text(way(m).$2),
                        onTap: () => pick(m),
                      ),
                ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
        ],
      );
}
