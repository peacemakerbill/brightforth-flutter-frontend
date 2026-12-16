#!/usr/bin/env bash
# Brightforth launcher for Linux, macOS, WSL and Git Bash. Works with bash 3.2 and newer.
#
#   ./run.sh                          pick a platform, environment and mode from menus
#   ./run.sh -p chrome                skip the platform menu
#   ./run.sh -p android -e staging -m release
#   ./run.sh --help                   every option
set -u
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1

PLATFORM=""; DEVICE=""; MODE=""; ENV_NAME="${APP_ENV:-}"; ENV_DIR=config/env; PORT="${PORT:-2000}"; API_HOST="${BRIGHTFORTH_HOST:-}"
YES=0; QUICK=0; ACTION=""; EXTRA=()
usage() {
  cat <<'TXT'
Brightforth launcher

Usage: ./run.sh [options] [-- extra flutter run arguments]

  -p, --platform NAME   chrome, web-server, linux, macos, windows, android or ios
  -d, --device ID       a device id from `flutter devices`
  -e, --env NAME        a file in config/env: development.local, development, staging or production
  -m, --mode MODE       debug, profile or release
      --port N          web port, default 2000
      --host ADDRESS    where the backend runs, default localhost (use your LAN IP for a phone on Wi-Fi)
  -y, --yes             ask nothing: Chrome, debug
      --devices         list the devices Flutter can see, then stop
      --doctor          run flutter doctor, then stop
      --quick           skip the animation
  -h, --help            this text
TXT
}
need() { [ $# -ge 2 ] && [ -n "$2" ] || { echo "$1 needs a value" >&2; exit 2; }; }
while [ $# -gt 0 ]; do
  case "$1" in
    -p|--platform) need "$@"; PLATFORM="$2"; shift 2 ;;
    -d|--device)   need "$@"; DEVICE="$2"; shift 2 ;;
    -e|--env)      need "$@"; ENV_NAME="$2"; shift 2 ;;
    -m|--mode)     need "$@"; MODE="$2"; shift 2 ;;
    --port)        need "$@"; PORT="$2"; shift 2 ;;
    --host)        need "$@"; API_HOST="$2"; shift 2 ;;
    -y|--yes)      YES=1; shift ;;
    --quick)       QUICK=1; shift ;;
    --devices)     ACTION=devices; shift ;;
    --doctor)      ACTION=doctor; shift ;;
    -h|--help)     usage; exit 0 ;;
    --)            shift; EXTRA=("$@"); break ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

TTY=0; [ -t 0 ] && [ -t 1 ] && TTY=1
G=""; F=""; OK=""; ERR=""; DIM=""; B=""; R=""
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != dumb ]; then
  G=$'\033[38;5;179m'; F=$'\033[38;5;72m'; OK=$'\033[38;5;78m'; ERR=$'\033[38;5;203m'; DIM=$'\033[38;5;245m'; B=$'\033[1m'; R=$'\033[0m'
fi
say()  { printf '%s\n' "$*"; }
info() { say "  ${F}*${R} $*"; }
fail() { say "  ${ERR}x${R} $*"; }
rule() { say "  ${DIM}------------------------------------------------------------${R}"; }
trap 'printf "\033[?25h"; exit 130' INT

banner() {
  local art=(
    '              \    |    /              '
    '          `.   \   |   /   .'\''          '
    '        ---    .-------.    ---        '
    '              /         \              '
    '  ___________/___________\___________  '
  ) line
  say ""
  for line in "${art[@]}"; do
    say "  ${G}${line}${R}"
    [ "$TTY" = 1 ] && [ "$QUICK" = 0 ] && [ "$YES" = 0 ] && sleep 0.09
  done
  say "               ${B}${F}B R I G H T F O R T H${R}"
  say "  ${DIM}Your future doesn't have to look like your past.${R}"
  say ""
}

# Arrow keys, j/k or a number. The answer is left in $CHOICE.
CHOICE=0
menu() {
  local title="$1"; shift
  local items=("$@") n=$# cur=0 key rest i
  if [ "$TTY" != 1 ] || [ "$YES" = 1 ]; then CHOICE=0; return; fi
  say "  ${B}${title}${R}  ${DIM}(arrows and Enter, or a number)${R}"
  printf '\033[?25l'
  while true; do
    for ((i = 0; i < n; i++)); do
      if [ "$i" = "$cur" ]; then printf '\033[2K   %s> %d  %s%s\n' "$G$B" $((i + 1)) "${items[$i]}" "$R"
      else printf '\033[2K     %d  %s\n' $((i + 1)) "${items[$i]}"; fi
    done
    IFS= read -rsn1 key || break
    case "$key" in
      $'\033') IFS= read -rsn2 rest; case "$rest" in '[A'|OA) cur=$(((cur + n - 1) % n)) ;; '[B'|OB) cur=$(((cur + 1) % n)) ;; esac ;;
      k) cur=$(((cur + n - 1) % n)) ;;
      j) cur=$(((cur + 1) % n)) ;;
      [1-9]) if [ "$key" -le "$n" ]; then cur=$((key - 1)); break; fi ;;
      '') break ;;
    esac
    printf '\033[%dA' "$n"
  done
  printf '\033[?25h\n'
  CHOICE=$cur
}

command -v flutter >/dev/null 2>&1 || { fail "Flutter is not on your PATH. Install it from https://docs.flutter.dev/install and try again."; exit 1; }
case "$ACTION" in
  devices) exec flutter devices ;;
  doctor)  exec flutter doctor -v ;;
esac

banner
interactive=0; [ -z "$PLATFORM" ] && [ -z "$DEVICE" ] && interactive=1

envs=()
for e in development.local development staging production; do
  [ -f "$ENV_DIR/$e.json" ] && envs+=("$e")
done
for f in "$ENV_DIR"/*.json; do
  [ -f "$f" ] || continue
  e="$(basename "$f" .json)"
  case "$e" in development.local|development|staging|production) ;; *) envs+=("$e") ;; esac
done
[ ${#envs[@]} -gt 0 ] || { fail "No environment files found in $ENV_DIR"; exit 1; }
if [ -z "$ENV_NAME" ]; then
  if [ "$interactive" = 1 ]; then
    menu "Which environment?" "${envs[@]}"
    ENV_NAME="${envs[$CHOICE]}"
  else
    ENV_NAME="${envs[0]}"
  fi
fi
ENV_NAME="${ENV_NAME%.json}"
ENV_FILE="$ENV_DIR/$ENV_NAME.json"
[ -f "$ENV_FILE" ] || { fail "There is no $ENV_FILE. Available: ${envs[*]}"; exit 1; }
if [ -n "$API_HOST" ]; then
  mkdir -p .dart_tool
  safe_host="$(printf '%s' "$API_HOST" | sed 's/[&|\\]/\\&/g')"
  sed -E "s|://(localhost\|127\.0\.0\.1)|://$safe_host|g" "$ENV_FILE" > .dart_tool/brightforth-env.json || exit 1
  ENV_FILE=.dart_tool/brightforth-env.json
fi

info "Environment: $ENV_NAME"
if command -v curl >/dev/null 2>&1; then
  down=0; port=9101
  for s in auth social messenger funding wallet ai; do
    key="$(printf '%s' "$s" | tr '[:lower:]' '[:upper:]')_URL"
    url="$(sed -n 's/.*"'"$key"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$ENV_FILE" | head -n1)"
    url="${url:-http://${API_HOST:-localhost}:$port}"
    case "$url" in
      *example.com*) printf '      %s--    %-10s placeholder, edit %s.json%s\n' "$DIM" "$s" "$ENV_NAME" "$R" ;;
      *) if curl -fsS -m 2 "$url/health" >/dev/null 2>&1; then printf '      %sUP  %s  %-10s %s\n' "$OK" "$R" "$s" "$url"
         else printf '      %sDOWN%s  %-10s %s\n' "$ERR" "$R" "$s" "$url"; down=1; fi ;;
    esac
    port=$((port + 1))
  done
  [ "$down" = 1 ] && say "    ${DIM}Some services are not answering. For the local backend: cd ../brightforth && ./dev.sh start${R}"
fi
say ""

if [ -z "$PLATFORM" ] && [ -z "$DEVICE" ]; then
  ids=(chrome web-server); labels=("Web, in Chrome" "Web, open in any browser")
  case "$(uname -s)" in
    Darwin)               ids+=(macos ios);  labels+=("macOS desktop app" "iPhone or iOS simulator") ;;
    MINGW*|MSYS*|CYGWIN*) ids+=(windows);    labels+=("Windows desktop app") ;;
    *)                    ids+=(linux);      labels+=("Linux desktop app") ;;
  esac
  ids+=(android); labels+=("Android phone or emulator")
  menu "Where do you want to run Brightforth?" "${labels[@]}"
  PLATFORM="${ids[$CHOICE]}"
  if [ -z "$MODE" ]; then
    modes=(debug profile release)
    menu "Which mode?" "Debug, with hot reload" "Profile, for measuring performance" "Release, as users get it"
    MODE="${modes[$CHOICE]}"
  fi
fi
MODE="${MODE:-debug}"
case "$MODE" in debug|profile|release) ;; *) fail "Mode must be debug, profile or release"; exit 2 ;; esac

# Finds the first connected device whose platform starts with $1.
find_device() {
  flutter devices --machine 2>/dev/null | awk -v want="$1" '
    /"id"[ ]*:/ { s = $0; sub(/.*"id"[ ]*:[ ]*"/, "", s); sub(/".*/, "", s); id = s }
    /"targetPlatform"[ ]*:/ { s = $0; sub(/.*"targetPlatform"[ ]*:[ ]*"/, "", s); sub(/".*/, "", s); if (index(s, want) == 1) { print id; exit } }'
}
folder=""
args=(run)
if [ -n "$DEVICE" ]; then args+=(-d "$DEVICE")
else
  case "$PLATFORM" in
    chrome|web)           folder=web; args+=(-d chrome --web-port "$PORT") ;;
    web-server)           folder=web; args+=(-d web-server --web-port "$PORT") ;;
    linux|macos|windows)  folder="$PLATFORM"; args+=(-d "$PLATFORM") ;;
    android|ios)
      folder="$PLATFORM"
      DEVICE="$(find_device "$PLATFORM")"
      if [ -z "$DEVICE" ]; then
        fail "No $PLATFORM device found. Connect a phone or start an emulator, then check: ./run.sh --devices"
        exit 1
      fi
      args+=(-d "$DEVICE") ;;
    *) fail "Unknown platform: $PLATFORM"; usage; exit 2 ;;
  esac
fi

if [ -n "$folder" ] && [ ! -d "$folder" ]; then
  info "Adding the $folder platform folder (first time only)"
  had_test=0; [ -f test/widget_test.dart ] && had_test=1
  flutter create . --platforms="$folder" --project-name brightforth_frontend --org com.brightforth || exit 1
  [ "$had_test" = 0 ] && rm -f test/widget_test.dart
fi

if [ "$PLATFORM" = android ] && [ -z "$API_HOST" ]; then
  adb_bin="$(command -v adb || true)"
  [ -z "$adb_bin" ] && [ -x "${ANDROID_HOME:-}/platform-tools/adb" ] && adb_bin="$ANDROID_HOME/platform-tools/adb"
  if [ -n "$adb_bin" ]; then
    for p in 9101 9102 9103 9104 9105 9106 9107 9108; do "$adb_bin" -s "$DEVICE" reverse "tcp:$p" "tcp:$p" >/dev/null 2>&1; done
    info "Forwarded the backend ports to $DEVICE with adb reverse"
  else
    info "adb was not found. If the app cannot reach the backend, run: ./run.sh -p android --host YOUR_LAN_IP"
  fi
fi

args+=("--dart-define-from-file=$ENV_FILE")
[ -n "$API_HOST" ] && args+=("--dart-define=HOST=$API_HOST")
[ "$MODE" != debug ] && args+=("--$MODE")
[ ${#EXTRA[@]} -gt 0 ] && args+=("${EXTRA[@]}")

[ -f tool/apply_icons.sh ] && bash tool/apply_icons.sh
info "Getting packages"
flutter pub get >/dev/null || { fail "flutter pub get failed. Run it yourself to see why."; exit 1; }
rule
case "$PLATFORM" in chrome|web|web-server) say "  ${G}Opens at${R}  ${B}http://localhost:$PORT${R}" ;; esac
say "  ${G}Command${R}   ${DIM}flutter ${args[*]}${R}"
say "  ${G}Keys${R}      r hot reload, R hot restart, q quit"
rule
exec flutter "${args[@]}"
