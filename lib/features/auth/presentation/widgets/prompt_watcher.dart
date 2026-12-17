import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/services/push.dart';
import '../../../../core/ui/ui.dart';
import '../../data/repositories/auth_repository.dart';

/// While someone is signed in, looks for sign-in requests waiting for them to enter the matching number.
class PromptWatcher extends StatefulWidget {
  const PromptWatcher({super.key, required this.child});
  final Widget child;
  @override
  State<PromptWatcher> createState() => _PromptWatcherState();
}

class _PromptWatcherState extends State<PromptWatcher> {
  Timer? timer;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    startPush();
    timer = Timer.periodic(const Duration(seconds: 4), (_) => check());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> check() async {
    if (busy || Api.token == null) return;
    busy = true;
    try {
      final list = await AuthRepository.getSecurityPrompts() as List;
      if (list.isNotEmpty && mounted) await ask(list.first as Map);
    } catch (_) {
      // Offline or between sessions. The next tick tries again.
    } finally {
      busy = false;
    }
  }

  Future<void> ask(Map p) async {
    final number = TextEditingController();
    final approve = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('Is it you trying to sign in?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${p['device']}\n${p['ip']}', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          const Text('Enter the number shown on that screen.',
              textAlign: TextAlign.center),
          TextField(
            controller: number,
            autofocus: true,
            maxLength: 2,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            onSubmitted: (_) => Navigator.pop(c, true),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text("It's not me")),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Approve')),
        ],
      ),
    );
    final typed = int.tryParse(number.text) ?? 0;
    if (approve == null || !mounted) return;
    await attempt(context, () async {
      await AuthRepository.postSecurityPromptsById(
          p['id'], approve ? {'number': typed} : {'deny': true});
      if (mounted) {
        toast(context, approve ? 'Sign-in approved' : 'Sign-in blocked');
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
