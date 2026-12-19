import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import '../ui/ui.dart';

/// Asks first, then signs the person out of this device and calls [onSignedOut].
Future<void> confirmSignOut(
    BuildContext context, VoidCallback onSignedOut) async {
  final yes = await confirmPanel(context,
      title: 'Sign out of Brightforth?',
      message:
          'You will need to sign in again to use your account on this device.',
      confirm: 'Sign out',
      danger: true,
      icon: Icons.logout);
  if (!yes) return;
  await Api.logout();
  onSignedOut();
}
