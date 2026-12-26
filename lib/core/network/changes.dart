import 'package:flutter/foundation.dart';

/// Goes up each time this app changes something on a server, so screens know to read again.
final dataVersion = ValueNotifier<int>(0);

/// Calls that send something but change nothing a screen lists. Without this, marking a chat read while reading it
/// would set off another read.
final _quiet = RegExp(
    r'/(read|read-all|view|seen|refresh|logout|typing|signal|heartbeat|push|hakikisha|preview|lookup|check|open|render|assemble|compress|music|presence)(/|\?|$)');

void noteChange(String method, String path) {
  if (method.toUpperCase() == 'GET' || _quiet.hasMatch(path)) return;
  dataVersion.value++;
}
