<img src="../../docs/assets/banner.svg" width="100%" alt="Brightforth">

# <img src="../../docs/assets/icons/sliders.svg" width="28" height="28" alt="">&nbsp;Environments

![Flutter dart define](https://img.shields.io/badge/Flutter-dart%20define-2563EB?labelColor=101014) ![Secrets none allowed](https://img.shields.io/badge/Secrets-none%20allowed-B3261E?labelColor=101014)

One JSON file per environment, passed to Flutter with `--dart-define-from-file`.

| File | Use | Committed |
| --- | --- | :---: |
| `development.json` | The six services on your own computer | yes |
| `staging.json` | A shared test backend. Placeholder addresses, replace them | yes |
| `production.json` | The live backend. Placeholder addresses, replace them | yes |
| `development.local.json` | Your private copy of `development.json`. `run.sh` picks it first when it exists | **no**, git ignores it |

<img src="../../docs/assets/divider.svg" width="100%" alt="">

## <img src="../../docs/assets/icons/sliders.svg" width="22" height="22" alt="">&nbsp;Keys

| Key | Service | Default when the key is missing |
| --- | --- | --- |
| `AUTH_URL` | Auth and profiles | `http://localhost:9101` |
| `SOCIAL_URL` | Posts, likes, comments, followers | `http://localhost:9102` |
| `MESSENGER_URL` | Chats and calls | `http://localhost:9103` |
| `FUNDING_URL` | Campaigns and debt relief | `http://localhost:9104` |
| `WALLET_URL` | Wallet and payments | `http://localhost:9105` |
| `AI_URL` | AI assistant | `http://localhost:9106` |
| `HAKIKISHA_URL` | M-Pesa name lookup, asked only for your own data export | `http://localhost:9110` |

No trailing slash, and no `/api/v1`: the app adds that itself.

<img src="../../docs/assets/divider.svg" width="100%" alt="">

## <img src="../../docs/assets/icons/rocket.svg" width="22" height="22" alt="">&nbsp;Running

```bash
./run.sh                                   # menus: platform, environment, mode
./run.sh -p chrome -e development.local
./run.sh -p chrome -e staging
run.bat -Platform chrome -EnvName staging  # Windows
```

Or call Flutter yourself:

```bash
flutter run -d chrome --web-port 2000 --dart-define-from-file=config/env/development.json
flutter build web --release --dart-define-from-file=config/env/production.json
```

Values are read at launch. After editing a file, stop the app and run it again; hot reload will not pick it up.

For a phone on your Wi-Fi, add `--host YOUR_LAN_IP` (`-ApiHost` on Windows). The launcher swaps `localhost` for that address in a temporary copy, so your file stays as it is.

These values ship inside the app and users can read them. Keep passwords and secret keys out of them, including the `.local` file.
