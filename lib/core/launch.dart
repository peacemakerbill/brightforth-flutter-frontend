import 'package:flutter/foundation.dart' show kIsWeb;

/// What the app was opened with. The activation page opens the app with a brightforth link on a phone or desktop,
/// and the web app with ?activated=1. Either way the sign in page then says the account is ready.
class Launch {
  static bool activated = false;

  static void read(List<String> args) {
    activated = args.any((a) =>
            a.startsWith('brightforth://') && a.contains('activated=1')) ||
        (kIsWeb && Uri.base.queryParameters['activated'] == '1');
  }
}
