<a id="top"></a>
<p align="center">
  <img src="docs/assets/banner.svg" width="100%" alt="Brightforth Flutter App"/>
</p>

<div align="center">

![Flutter 3](https://img.shields.io/badge/Flutter-3-02569B?style=for-the-badge&logo=flutter&logoColor=white) ![Dart 3](https://img.shields.io/badge/Dart-3-0175C2?style=for-the-badge&logo=dart&logoColor=white) ![LiveKit calls](https://img.shields.io/badge/LiveKit-calls-101014?style=for-the-badge&logo=webrtc&logoColor=white) ![Material 3](https://img.shields.io/badge/Material-3-757575?style=for-the-badge&logo=materialdesign&logoColor=white)

![Web port 2000](https://img.shields.io/badge/Web_port-2000-FF5A36?style=flat-square) ![Platforms Android iOS Web Desktop](https://img.shields.io/badge/Platforms-Android_iOS_Web_Desktop-2A2A33?style=flat-square)

</div>

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## Project structure

Feature-first, with layers inside each feature:

```
lib/
├── main.dart
├── core/                    shared by every feature
│   ├── constants/
│   ├── network/             API client and session
│   ├── services/            push notifications
│   ├── ui/                  colors and UI helpers
│   └── widgets/
└── features/
    ├── account/
    ├── admin/
    ├── auth/
    ├── funding/
    ├── messenger/
    │   ├── data/
    │   │   ├── repositories/    API access for the feature
    │   │   └── services/        live socket
    │   └── presentation/
    │       ├── screens/         full pages
    │       └── widgets/         pieces used by those pages
    ├── social/
    └── wallet/
```

Where new code goes:

1. A new screen goes in `features/<feature>/presentation/screens/`, and its smaller parts in `presentation/widgets/`.
2. A new API call goes in that feature's `data/repositories/`. Screens and widgets never build URLs.
3. Code moves to `core/` only when several features need it.
4. Add a `domain/` folder to a feature when it gets typed models or business rules of its own.

## <img src="docs/assets/icons/target.svg" width="30" height="30" align="top" alt=""/> At a glance

The Brightforth client. One Flutter codebase that talks to all six microservices: sign up, build a profile, raise or give funding, chat, call and manage a wallet.

<img src="docs/assets/screens.svg" width="100%" alt="Illustration of the Fund, Wallet and Profile screens"/>

<p align="center"><sub>Illustration of the main screens.</sub></p>

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/bolt.svg" width="30" height="30" align="top" alt=""/> Features

| Screen | What you can do |
|---|---|
| **Sign in and sign up** | Split-screen login on desktop, rich registration with searchable country picker and address fields |
| **Home** | Read and publish posts, like, comment, follow, message an author |
| **Fund** | Browse campaigns, start a project or debt campaign, sponsor, submit milestone proof |
| **Messages** | Private and group chat in real time, with video calls and screen sharing |
| **Wallet** | Balance, M-Pesa STK deposit, withdrawals, local test money |
| **Profile** | Username, verification badges, personal and address details, KYC, AI campaign coach |
| **Admin** | KYC reviews, campaign approvals, milestone releases, withdrawal payouts |
| **Layout** | Sidebar navigation on wide screens, bottom tabs on phones |


<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/route.svg" width="30" height="30" align="top" alt=""/> How it works

<img src="docs/assets/flow.svg" width="100%" alt="A new member, start to finish"/>

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/layers.svg" width="30" height="30" align="top" alt=""/> Architecture

<img src="docs/assets/platform.svg" width="100%" alt="The Flutter app connected to the six Brightforth services"/>

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/rocket.svg" width="30" height="30" align="top" alt=""/> Quick start

**You need:** the Flutter SDK, Chrome, and the backend running (see [brightforth](https://github.com/peacemakerbill/brightforth)).

```bash
git clone git@github.com:peacemakerbill/brightforth-flutter-frontend.git
cd brightforth-flutter-frontend
flutter pub get
./run.sh
```

The app opens at **http://localhost:2000**.

| I want to | Linux, macOS | Windows |
|---|---|---|
| Choose from menus | `./run.sh` | `run.bat` |
| Run in Chrome | `./run.sh -p chrome` | `run.bat -Platform chrome` |
| Use another port | `./run.sh -p chrome --port 3000` | `run.bat -Platform chrome -Port 3000` |
| Use another environment | `./run.sh -e staging` | `run.bat -EnvName staging` |
| Run on Android | `./run.sh -p android` | `run.bat -Platform android` |
| Reach a backend on your Wi-Fi | `./run.sh --host 192.168.1.20` | `run.bat -ApiHost 192.168.1.20` |

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/sliders.svg" width="30" height="30" align="top" alt=""/> Configuration

| Service | Default address |
|---|---|
| Auth | `http://localhost:9101` |
| Social | `http://localhost:9102` |
| Messenger | `http://localhost:9103` |
| Funding | `http://localhost:9104` |
| Wallet | `http://localhost:9105` |
| AI | `http://localhost:9106` |

Service addresses come from the JSON files in [`config/env/`](config/env/README.md). `development.local.json` is your private copy and is not committed. A backend other than your own machine also needs the app's origin added to `ALLOWED_ORIGINS` on each service.

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/folder.svg" width="30" height="30" align="top" alt=""/> Project structure

```text
lib
├── main.dart            app shell and navigation
├── api.dart             HTTP client, session, service addresses
├── ui.dart              theme and shared widgets
├── countries.dart       country list for the pickers
├── widgets/             reusable form sections
└── screens/             login, feed, campaigns, chat, call, wallet, profile, admin
```

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/shield.svg" width="30" height="30" align="top" alt=""/> Security

- The session token is kept with `flutter_secure_storage`.
- Money requests reuse one idempotency key until they succeed, so a retry after a timeout does not pay twice.
- No API keys or service secrets belong in this app. Anything shipped in a client can be read.

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/bug.svg" width="30" height="30" align="top" alt=""/> Troubleshooting

| Symptom | What to check |
|---|---|
| Cannot reach the server | Run `./dev.sh status` in the `brightforth` repo. All six should be UP |
| `Application finished` in the terminal | The Chrome window was closed. Run `./run.sh` again |
| Signed out unexpectedly | Tokens last 2 hours, and a different port is a different browser origin |
| Call does not connect | LiveKit is up: `curl http://localhost:9107` prints `OK` |
| Camera blocked on a phone | Add camera and microphone permissions to the Android manifest and iOS `Info.plist` |


<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/map.svg" width="30" height="30" align="top" alt=""/> Roadmap

- [ ] File and photo uploads
- [ ] Push notifications
- [ ] Meetings screen (available today in the messenger console)
- [ ] Offline support
- [ ] Localisation

<img src="docs/assets/divider.svg" width="100%" alt=""/>

## <img src="docs/assets/icons/link.svg" width="30" height="30" align="top" alt=""/> The Brightforth family

| Repository | What lives there |
|---|---|
| [brightforth](https://github.com/peacemakerbill/brightforth) | Docs, Docker Compose and the dev script |
| [brightforth-auth-service](https://github.com/peacemakerbill/brightforth-auth-service) | Accounts, profiles, KYC |
| [brightforth-social-service](https://github.com/peacemakerbill/brightforth-social-service) | Feed, follows, reviews |
| [brightforth-messenger-service](https://github.com/peacemakerbill/brightforth-messenger-service) | Chat, calls, meetings |
| [brightforth-funding-service](https://github.com/peacemakerbill/brightforth-funding-service) | Campaigns, escrow, milestones |
| [brightforth-wallet-service](https://github.com/peacemakerbill/brightforth-wallet-service) | Ledger, M-Pesa, withdrawals |
| [brightforth-ai-service](https://github.com/peacemakerbill/brightforth-ai-service) | Coach, translation, scam check |
| **brightforth-flutter-frontend** (you are here) | The Flutter app |


<img src="docs/assets/divider.svg" width="100%" alt=""/>

<div align="center">

**Brightforth**: your future doesn't have to look like your past.

Built in Nairobi by [Bill Graham Peacemaker](https://github.com/peacemakerbill)

[Back to top](#top)

</div>
