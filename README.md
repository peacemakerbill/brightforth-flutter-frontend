<img src="docs/assets/banner.svg" width="100%" alt="BrightSist Flutter app">

# <img src="docs/assets/icons/target.svg" width="28" height="28" alt="">&nbsp;BrightSist Flutter app

[![CI](https://github.com/peacemakerbill/brightsist-flutter-frontend/actions/workflows/ci.yml/badge.svg)](https://github.com/peacemakerbill/brightsist-flutter-frontend/actions/workflows/ci.yml) ![Flutter app](https://img.shields.io/badge/Flutter-app-2563EB?labelColor=101014) ![Dart language](https://img.shields.io/badge/Dart-language-2563EB?labelColor=101014) ![Platforms mobile, web, desktop](https://img.shields.io/badge/Platforms-mobile,%20web,%20desktop-4B4B57?labelColor=101014)

The client for BrightSist: accounts and security settings, campaigns, wallet, social feed, chat, and voice and video calls. It talks to the six backend services and builds for web, Android, iOS, Linux, macOS and Windows from one codebase.

## <img src="docs/assets/icons/bolt.svg" width="22" height="22" alt="">&nbsp;Contents

- [Getting started](#getting-started)
- [Environments](#environments)
- [How it works](#how-it-works)
- [Project structure](#project-structure)
- [Checks](#checks)
- [Building and deploying](#building-and-deploying)
- [Icons and splash screens](#icons-and-splash-screens)
- [Troubleshooting](#troubleshooting)

## <img src="docs/assets/icons/rocket.svg" width="22" height="22" alt="">&nbsp;Getting started

### 1. Install the requirements

- Flutter stable, 3.47 or newer (`flutter --version`). CI is pinned to the version in `.github/workflows/ci.yml`
- Chrome for web, or the usual Android Studio or Xcode tooling for mobile

Run `flutter doctor` and fix anything it flags for the platform you care about.

### 2. Start the backend

The app needs the services running. Follow the [root repository](https://github.com/peacemakerbill/brightsist#running-it-locally), then check `curl http://localhost:9101/health`.

### 3. Run the app

```bash
git clone https://github.com/peacemakerbill/brightsist-flutter-frontend.git
cd brightsist-flutter-frontend
./run.sh
```

The launcher asks for a platform, environment and mode, shows which services are reachable, then starts Flutter. Common shortcuts:

| I want to run on | Command |
|---|---|
| Linux desktop | `./run.sh -p linux` |
| Chrome, at http://localhost:2000 | `./run.sh -p chrome` |
| Any browser, without opening Chrome | `./run.sh -p web-server` |
| Android phone over USB | `./run.sh -p android` (backend ports are forwarded with `adb reverse`) |
| A phone on the same Wi-Fi | `./run.sh -p android --host 192.168.1.20` (your computer's IP) |
| Windows | `run.bat` |

Without the launcher:

```bash
flutter pub get
flutter run -d chrome --web-port 2000 --dart-define-from-file=config/env/development.json
```

## <img src="docs/assets/icons/sliders.svg" width="22" height="22" alt="">&nbsp;Environments

Backend addresses come from a JSON file in `config/env/`, passed in at build time.

| Key | Local value |
|---|---|
| `AUTH_URL` | `http://localhost:9101` |
| `SOCIAL_URL` | `http://localhost:9102` |
| `MESSENGER_URL` | `http://localhost:9103` |
| `FUNDING_URL` | `http://localhost:9104` |
| `WALLET_URL` | `http://localhost:9105` |
| `AI_URL` | `http://localhost:9106` |
| `HAKIKISHA_URL` | `http://localhost:9107` |

For your own values, copy `development.json` to `development.local.json`. It is git-ignored and `run.sh` prefers it.

Push notifications are off until `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID` and `FIREBASE_PROJECT_ID` are added to the file.

Everything in these files is compiled into the app and can be read by users. Never put a secret in them. More detail is in [config/env/README.md](config/env/README.md).

<img src="docs/assets/divider.svg" width="100%" alt="">

## <img src="docs/assets/icons/map.svg" width="22" height="22" alt="">&nbsp;How it works

<img src="docs/assets/screens.svg" width="100%" alt="The BrightSist app on four screens">

### Starting up

<img src="docs/assets/seq-start.svg" width="100%" alt="Sequence: restoring the session when the app starts">

### Getting data onto a screen

<img src="docs/assets/seq-screen.svg" width="100%" alt="Sequence: how a screen gets data">

Each feature is a column from the screen to the service:

```mermaid
flowchart TD
    A[Screen] --> B[Repository]
    B --> C[API client]
    C --> D[Microservice]
    E[Live updates over WebSocket] --> A
```

### Which service each part talks to

| Part of the app | Service | Port |
|---|---|---|
| Sign-in, security, KYC, sponsorship | Auth | 9101 |
| Feed, profiles, follows, reviews | Social | 9102 |
| Chats, groups, statuses, calls | Messenger | 9103 |
| Campaigns and contributions | Funding | 9104 |
| Balance, deposits, withdrawals | Wallet | 9105 |
| Campaign coach, translation, scam check | AI | 9106 |

### The launcher

`run.sh` (and `run.bat` on Windows) opens with the BrightSist logo, shows which backend services answer, then asks for a platform and a mode with a menu (the desktop app of your computer is listed first, then Chrome, other browsers and phones) you can drive with the arrow keys or the number keys. It keeps working when a terminal is plain: with `NO_COLOR` set, or in a terminal without colour or Unicode, it falls back to simple text.

| Option | Use |
|---|---|
| `-p`, `--platform` | `chrome`, `web-server`, `linux`, `android`, `windows` |
| `-d`, `--device` | A device id from `flutter devices` |
| `-e`, `--env` | An environment name from `config/env/` |
| `-m`, `--mode` | `debug`, `profile` or `release` |
| `-y`, `--yes` | Take every default and do not ask |
| `--host` | Point the app at a backend on another computer, for a phone on the same Wi-Fi |
| `--port` | The web port, 2000 by default |
| `--quick` | Skip the animation |
| `--devices`, `--doctor` | Show `flutter devices`, or run `flutter doctor -v` |

On Windows the same options are written `-Platform`, `-Device`, `-EnvName`, `-Mode`, `-Port`, `-ApiHost`, `-Yes`, `-Quick`, `-Devices` and `-Doctor`, for example `run.bat -Platform chrome`.

## <img src="docs/assets/icons/folder.svg" width="22" height="22" alt="">&nbsp;Project structure

Code is grouped by feature first, then by layer.

<img src="docs/assets/flow.svg" width="100%" alt="How the app is layered">

```text
lib/
├── main.dart
├── core/                      shared by every feature
│   ├── constants/
│   ├── network/               API client and session
│   ├── services/              push notifications
│   ├── ui/                    theme and UI helpers
│   └── widgets/
└── features/
    ├── account/               profile, security, privacy, KYC, sponsorship
    ├── admin/                 staff tools
    ├── auth/                  the sign-in page, second step, change password
    ├── funding/               campaigns, AI assistance
    ├── messenger/             chats, groups, statuses, calls
    │   ├── data/
    │   │   ├── repositories/  API access
    │   │   └── services/      live socket
    │   └── presentation/
    │       ├── screens/
    │       └── widgets/
    ├── social/                feed
    └── wallet/                balance, deposits, withdrawals
```

Conventions:

1. A full page goes in `presentation/screens/`, its parts in `presentation/widgets/`.
2. API calls go in the feature's `data/repositories/`. Screens do not build URLs.
3. Code moves to `core/` once more than one feature needs it.

## <img src="docs/assets/icons/flask.svg" width="22" height="22" alt="">&nbsp;Checks

CI runs these on every push and pull request. Run them before you push:

```bash
flutter pub get
flutter analyze --no-fatal-infos
```

Warnings fail the build, including unused imports. `dart fix --apply` resolves most of them.

## <img src="docs/assets/icons/cloud.svg" width="22" height="22" alt="">&nbsp;Building and deploying

Edit `config/env/production.json` first. It ships with `example.com` placeholders, and production addresses must be `https://` and `wss://`.

### Web

```bash
flutter build web --release --dart-define-from-file=config/env/production.json
```

The site is the contents of `build/web/`. Any static host works. With Caddy on your own server:

```text
app.example.com {
    root * /var/www/brightsist
    try_files {path} /index.html
    file_server
}
```

```bash
rsync -av build/web/ you@your-server:/var/www/brightsist/
```

Add the site's origin to `ALLOWED_ORIGINS` on all six services, or the browser will block its requests.

### Android

```bash
flutter build appbundle --release --dart-define-from-file=config/env/production.json   # Play Store
flutter build apk --release --dart-define-from-file=config/env/production.json         # direct install
```

Set up [app signing](https://docs.flutter.dev/deployment/android#sign-the-app) before publishing.

### iOS

On a Mac, with an Apple Developer account:

```bash
flutter build ipa --release --dart-define-from-file=config/env/production.json
```

### Desktop

```bash
flutter build linux --release --dart-define-from-file=config/env/production.json
flutter build macos --release --dart-define-from-file=config/env/production.json
flutter build windows --release --dart-define-from-file=config/env/production.json
```

Each one builds on its own operating system.

## <img src="docs/assets/icons/bolt.svg" width="22" height="22" alt="">&nbsp;Posts and comments

The home tab is the feed, with Everyone, Following and Saved. A post is drawn by one widget, `PostCard` in `features/social/presentation/widgets`, which the feed and the profile page share. It shows words, a grid of pictures or GIFs, or a video, and for a short text-only post one of 14 backgrounds from `core/ui/backgrounds.dart`. Tap to like, hold to pick another reaction. Repost offers a plain repost or a quote, which opens the composer with the shared post inside it.

Opening a post shows its comments in threads: replies sit under the comment they answer, can be opened and closed, and the comments can be sorted by top, newest or oldest. A comment can carry a picture or GIF. Videos are uploaded as they are, up to 60 MB, in MP4, MOV or WebM.

## <img src="docs/assets/icons/shield.svg" width="22" height="22" alt="">&nbsp;Signing in

Signing in, creating an account, forgot password, setting a new password and resending the activation link are all one page, `features/auth/presentation/screens/login.dart`. The brand panel stays where it is and only the content area changes, with a short fade, so nothing opens in a new window and the browser back button steps back inside the page. Creating an account takes two steps: the sign-in details first, then the personal and address details.

Every post has a download button: pictures and videos go to the gallery on a phone, and a post made of words is saved as a picture. Rows that run past the screen show a scroll bar and can be dragged or wheeled with the mouse.

Google, GitHub and Facebook are always shown. A provider works once its client id and secret are in the auth service environment and the admin has switched it on; until then its button explains that it is not set up yet instead of vanishing. On the web the page goes to the provider and comes back with a one-time ticket; on a phone or desktop the app waits on the same device and the browser hands the ticket back, so nothing is typed. If a provider does not give enough to make an account, the page asks for the rest in place.

## <img src="docs/assets/icons/bolt.svg" width="22" height="22" alt="">&nbsp;People, reviews and profiles

People are shown as square cards with a cover photo, a profile picture, a name and a headline (`features/social/presentation/widgets/person_card.dart`). Opening a person from a card shows a floating profile (`person_panel.dart`) that fits inside the screen at any window size.

A review is one to five stars (`stars.dart`) with an optional note. A person can review someone once. Opening the review box again shows the earlier review, and saving it edits it. The social service enforces this as well, so the app and the API agree.

Writing `@` in a chat message suggests the people in that chat to tag (`features/messenger/presentation/widgets/mentions.dart`). The people search finds someone by name, username or the start of an email address that they have not hidden.

## <img src="docs/assets/icons/bolt.svg" width="22" height="22" alt="">&nbsp;Emoji

The post composer, comments, reviews, statuses and the chat box each have an emoji button. It opens one picker (`core/emoji/emoji_picker.dart`) with every emoji, grouped, searchable and with skin tones. Reacting to a chat message uses the same picker, so any emoji can be a reaction. Reactions play Google's animated emoji, loaded from Google's font servers by code point (`core/emoji/animated_emoji.dart`). An emoji with no animation, a slow connection or being offline shows the plain emoji instead, and the app remembers which emoji have no animation. The animated emoji are licensed under CC BY 4.0.

## <img src="docs/assets/icons/bolt.svg" width="22" height="22" alt="">&nbsp;Chats

A message offers reply, edit (for 48 hours by default, set by the messenger service), forward, copy, pin, star and delete for me or for everyone. Forwarding opens a list of chats to choose from, up to 10 at a time, and forwarded messages carry a Forwarded note. Edited messages carry an Edited note.

## <img src="docs/assets/icons/target.svg" width="22" height="22" alt="">&nbsp;Search and filters

`core/ui/filters.dart` holds the pieces every list shares. `LiveSearch` is a rounded search box that reports what was typed a moment after each key is released, so results follow the person with no enter key. `FilterPill` is one filter that shows its name until something is chosen and then shows the choice, `FilterBar` lays them out with a way to clear them all, and `PillTabs` switches between views of one screen.

Where the server can search (campaigns, wallet history, admin users, wallets), the text goes to the server and late answers to an older search are ignored. Everywhere else a list gets `Loader(searchHint: ...)`, which narrows the rows already loaded by any word in them, and the feed does the same over the posts it has loaded.

## <img src="docs/assets/icons/monitor.svg" width="22" height="22" alt="">&nbsp;Appearance

Under **Appearance** (the palette button at the top right, or Profile) a person picks:

- one of four styles, each with its own colours, bars, cards and spacing, and a light and a dark version: Gallery (photo first, white pages and a bar of icons), Ledger (calm and trusted, soft blue and roomy cards), Stream (bold and fast, black pages and bright pink) and Network (professional, grey pages and boxed cards);
- light, dark, or whatever the device uses;
- one of eight fonts: Inter, Poppins, Source Sans, Nunito, Lora, Playfair Display, Space Grotesk and IBM Plex Mono;
- a text size.

Every button in the app is a pill, in every style. Dialogs, sheets, menus, chips, switches and messages share the same rounded shapes.

The choice is kept on the device. The colours and shapes live in `lib/core/ui/look.dart` as one `UiStyle` per style, with a palette for light and one for dark, and `brightsistTheme()` in `core/ui/ui.dart` turns the chosen one into the app theme. Screens read colours through `accent`, `strong`, `inkMuted`, `inkLine`, `surface` and `tint` from `core/ui/ui.dart`, and should never hold a colour of their own except over photos and video. `paper`, `ink` and `coral` are the brand colours and never change, so the logo and the dark panels stay as designed. To add a style, add a `UiStyle` to `uiStyles`. To add a font, put its files in `assets/fonts`, list them in `pubspec.yaml` and add an `AppFont` to `fonts`. The font licences are in `assets/fonts/LICENSES.txt`.

## <img src="docs/assets/icons/monitor.svg" width="22" height="22" alt="">&nbsp;Icons and splash screens

The icon is the BrightSist mark: the white and coral chevrons on an ink tile.

| Platform | Where it lives |
|---|---|
| Android | `res/mipmap-*` for older phones, the adaptive and themed icon in `res/mipmap-anydpi-v26`, the splash in `res/drawable/splash_animated.xml` (Android 12 and later) and `res/drawable/launch_background.xml` |
| iOS | `AppIcon.appiconset`, and `LaunchScreen.storyboard` for the launch screen |
| macOS | `AppIcon.appiconset` |
| Windows | `windows/runner/resources/app_icon.ico` |
| Linux | `assets/branding/app-icon.png`, set as the window icon in `linux/runner/my_application.cc` |
| Web | `web/favicon.svg`, `web/icons` and `web/index.html`, where the animated logo plays until the app draws |

`tool/icons` keeps the same icon files, and `run.sh` copies them over the platform folders, so they survive a regenerated platform folder.

On Linux the title bar and taskbar take the icon from the window. To add BrightSist to the application menu as well (needed for the taskbar icon on Wayland), build the app and run `bash linux/install-launcher.sh`.

Inside the app, `BrandLogo` is the animated splash and `BrandSpinner` is the loading indicator for whole screens and lists. Both stand still when the system asks for reduced motion.

## <img src="docs/assets/icons/bolt.svg" width="22" height="22" alt="">&nbsp;Followers, notifications and more

- Tap Followers or Following on your own profile to see the people, search them and follow or unfollow from the list.
- Notifications show the unread count in the chat menu, and each one can be deleted, or all at once.
- A finished call can be removed from the call history one at a time.
- Wallet has a Freeze my wallet button. Only staff can unfreeze it.
- Finance sees a Refunds tab that cancels a live or funded campaign and returns every contribution. The Users tab shows the platform totals.

## <img src="docs/assets/icons/bug.svg" width="22" height="22" alt="">&nbsp;Troubleshooting

| Problem | What to check |
|---|---|
| Every request fails on web | The service is down, or the app's origin is not in `ALLOWED_ORIGINS` |
| Works on web, not on a phone | On a phone `localhost` is the phone. Use `--host` with your computer's IP |
| Changed an env file, nothing happened | Values are read at build time. Stop the app and run it again |
| Chat does not update live | Check `MESSENGER_URL`, and that your proxy allows WebSocket upgrades |

## <img src="docs/assets/icons/link.svg" width="22" height="22" alt="">&nbsp;Other repositories

| Repository | Contents |
|---|---|
| [brightsist](https://github.com/peacemakerbill/brightsist) | Start here: architecture, local setup, production deployment |
| [brightsist-auth-service](https://github.com/peacemakerbill/brightsist-auth-service) | Accounts, sign-in, 2FA, passkeys, KYC, roles |
| [brightsist-social-service](https://github.com/peacemakerbill/brightsist-social-service) | Profiles, feed, follows, reviews, reports |
| [brightsist-messenger-service](https://github.com/peacemakerbill/brightsist-messenger-service) | Chats, groups, statuses, files, voice and video calls |
| [brightsist-funding-service](https://github.com/peacemakerbill/brightsist-funding-service) | Campaigns, contributions, milestone releases, refunds |
| [brightsist-wallet-service](https://github.com/peacemakerbill/brightsist-wallet-service) | Double-entry ledger, M-Pesa deposits, withdrawals |
| [brightsist-ai-service](https://github.com/peacemakerbill/brightsist-ai-service) | Campaign coach, translation, scam screening |
| **brightsist-flutter-frontend** (this repository) | The app, for web, Android, iOS and desktop |

---

Built in Nairobi by [Bill Graham Peacemaker](https://github.com/peacemakerbill).
