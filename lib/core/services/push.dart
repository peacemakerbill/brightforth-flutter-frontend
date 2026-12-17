import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../network/api.dart';
import '../../features/auth/data/repositories/auth_repository.dart';

// Set these in config/env/development.local.json. With no API key, push stays off.
const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

String? _registered;

/// Stops this phone receiving the signed-in person's notifications. Called on sign-out.
Future<void> stopPush() async {
  final token = _registered;
  if (token == null) return;
  _registered = null;
  try {
    await Api.unregisterPush(token);
  } catch (e) {
    debugPrint('Could not unregister push notifications: $e');
  }
}

/// Registers this phone for push notifications. Safe to call on every platform.
Future<void> startPush() async {
  if (_apiKey.isEmpty || kIsWeb) return;
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return;
  }
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
          options: const FirebaseOptions(
              apiKey: _apiKey,
              appId: _appId,
              messagingSenderId: _senderId,
              projectId: _projectId));
    }
    final fcm = FirebaseMessaging.instance;
    await fcm.requestPermission();
    final token = await fcm.getToken();
    if (token != null) {
      await AuthRepository.putSecurityPush({'token': token});
      _registered = token;
    }
  } catch (e) {
    debugPrint('Push notifications are off: $e');
  }
}
