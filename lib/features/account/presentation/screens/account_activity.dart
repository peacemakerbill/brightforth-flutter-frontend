import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import 'protect.dart';
import '../../../auth/data/repositories/auth_repository.dart';

/// Changes the account's email: password first, then a code sent to the new address.
Future<void> changeEmail(BuildContext context, VoidCallback done) =>
    attempt(context, () async {
      final v = await ask(context, 'Change email address', ['New email']);
      if (v == null || !context.mounted) return;
      final email = v[0].trim();
      await confirmed(context, () async {
        await AuthRepository.postSecurityEmailStart({'newEmail': email});
      });
      if (!context.mounted) return;
      final c =
          await ask(context, 'Enter the code we sent to $email', ['Code']);
      if (c == null) return;
      final r = await AuthRepository.postSecurityEmailConfirm(
          {'newEmail': email, 'code': c[0]});
      Api.user = Map<String, dynamic>.from(await AuthRepository.getMe());
      done();
      if (context.mounted) toast(context, r['message'].toString());
    });

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  String when(dynamic at) {
    final t = DateTime.tryParse(at.toString())?.toLocal();
    return t == null ? at.toString() : t.toString().substring(0, 16);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Recent security activity')),
        body: Loader(
          searchHint: 'Search activity',
          load: () async => await AuthRepository.getSecurityActivity() as List,
          item: (c, e, reload) => ListTile(
            leading: const Icon(Icons.history),
            title: Text(e['event'].toString()),
            subtitle: Text([when(e['at']), e['by'], e['ip']]
                .where((x) => x.toString().isNotEmpty)
                .join('   ')),
          ),
        ),
      );
}
