import 'protect.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/network/api.dart';
import '../../../../core/ui/ui.dart';
import '../../../../core/widgets/details_form.dart';
import '../../../auth/data/repositories/auth_repository.dart';

class EditDetailsScreen extends StatefulWidget {
  const EditDetailsScreen({super.key});
  @override
  State<EditDetailsScreen> createState() => _EditDetailsScreenState();
}

class _EditDetailsScreenState extends State<EditDetailsScreen> {
  final form = GlobalKey<FormState>();
  final details = DetailsController(Api.user);
  bool busy = false;

  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    await attempt(context, () async {
      await confirmed(context, () async {
        final updated = await AuthRepository.putMe(details.toJson());
        Api.user = Map<String, dynamic>.from(updated);
      });
      if (!mounted) return;
      toast(context, 'Details saved');
      Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Edit my details')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Form(
                key: form,
                child: Column(children: [
                  TextFormField(
                    initialValue: (Api.user['email'] ?? '').toString(),
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(Icons.mail_outline),
                      suffixIcon: Tooltip(
                          message: Api.user['emailVerified'] == true
                              ? 'Verified'
                              : 'Not verified yet',
                          child: Icon(Api.user['emailVerified'] == true
                              ? Icons.verified_outlined
                              : Icons.error_outline)),
                      helperText:
                          'To change your email, use Change email address in Settings.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  DetailsFields(details),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: busy ? null : save,
                        child: const Text('Save changes')),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
