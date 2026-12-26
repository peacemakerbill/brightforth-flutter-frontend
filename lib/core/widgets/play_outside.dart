import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// The video player built into the app does not run on a Linux or Windows desktop.
bool get playsInside =>
    kIsWeb ||
    (defaultTargetPlatform != TargetPlatform.linux &&
        defaultTargetPlatform != TargetPlatform.windows);

/// Opens a video in the computer's own player or browser.
Future<void> playOutside(String link) =>
    launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
