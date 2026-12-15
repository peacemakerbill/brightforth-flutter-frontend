# brightforth-flutter-frontend

Flutter app for [Brightforth](https://github.com/peacemakerbill/brightforth): sign in, feed, campaigns, wallet, chat, calls, KYC and a basic admin screen.

```bash
flutter create . --project-name brightforth_frontend --org com.brightforth   # first time only, adds platform folders
flutter pub get
./run.sh   # Chrome, http://localhost:2000
```

The app talks to `localhost` by default. For a phone on your Wi-Fi: `flutter run --dart-define=HOST=192.168.x.x`.
Camera and microphone permissions must be added to the Android manifest and iOS Info.plist before testing calls on a device (see the livekit_client docs).
