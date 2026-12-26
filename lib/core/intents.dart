import 'package:flutter/foundation.dart';

/// The name of a tab the home screen should show, set by a button elsewhere in the app.
final openTab = ValueNotifier<String?>(null);

/// Something the wallet should start: action, amount, note and recipient. Nothing happens without the person
/// completing it on the wallet's own screens.
final walletIntent = ValueNotifier<Map<String, String>?>(null);
