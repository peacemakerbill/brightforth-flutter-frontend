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
      --intro           play the opening animation, then stop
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
    --intro)       ACTION=intro; shift ;;
    --devices)     ACTION=devices; shift ;;
    --doctor)      ACTION=doctor; shift ;;
    -h|--help)     usage; exit 0 ;;
    --)            shift; EXTRA=("$@"); break ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

# ---------------------------------------------------------------- terminal
TTY=0; [ -t 0 ] && [ -t 1 ] && TTY=1
ANIMATE=1; { [ "$QUICK" = 1 ] || [ "$YES" = 1 ] || [ "$TTY" = 0 ]; } && ANIMATE=0
COLS=80; command -v tput >/dev/null 2>&1 && COLS="$(tput cols 2>/dev/null || echo 80)"
case "$COLS" in ''|*[!0-9]*) COLS=80 ;; esac
UTF=0; case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) UTF=1 ;; esac
TRUE=0; case "${COLORTERM:-}" in *truecolor*|*24bit*) TRUE=1 ;; esac
[ -n "${WT_SESSION:-}" ] && TRUE=1
COLORS=0; [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != dumb ] && COLORS=1

CO=""; WH=""; MU=""; OKC=""; ERC=""; B=""; R=""; INKBG=""
if [ "$COLORS" = 1 ]; then
  B=$'\033[1m'; R=$'\033[0m'
  if [ "$TRUE" = 1 ]; then
    CO=$'\033[38;2;255;90;54m'; WH=$'\033[38;2;247;247;248m'; MU=$'\033[38;2;154;154;166m'
    OKC=$'\033[38;2;74;222;128m'; ERC=$'\033[38;2;255;107;107m'; INKBG=$'\033[48;2;16;16;20m'
  else
    CO=$'\033[38;5;203m'; WH=$'\033[38;5;255m'; MU=$'\033[38;5;246m'
    OKC=$'\033[38;5;78m'; ERC=$'\033[38;5;167m'; INKBG=$'\033[48;5;234m'
  fi
fi
if [ "$UTF" = 1 ] && [ "$COLORS" = 1 ]; then
  DOT="●"; PTR="›"; V="│"; H="─"; TL="╭"; TR="╮"; BL="╰"; BR="╯"
else
  DOT="o"; PTR=">"; V="|"; H="-"; TL="+"; TR="+"; BL="+"; BR="+"
fi
TAGLINE="Your future doesn't have to look like your past."
BW=76; [ "$COLS" -lt 80 ] && BW=52
say()  { printf '%s\n' "$*"; }
info() { say "  ${CO}${DOT}${R} $*"; }
fail() { say "  ${ERC}${DOT}${R} $*"; }
trap 'printf "\033[?25h"; exit 130' INT

rep() { local s="" i; for ((i = 0; i < $2; i++)); do s="$s$1"; done; printf '%s' "$s"; }

# One row of the dark panel the logo sits on. $1 text, $2 how many columns it takes.
panel_text() {
  local left=$(((BW - $2) / 2)) right=$((BW - $2 - (BW - $2) / 2))
  printf '  %s%*s%s%s%*s%s\n' "$INKBG" "$left" '' "$1" "$INKBG" "$right" '' "$R"
}
panel_rule() {
  local i out="" half=$((BW / 2)) d t r g b
  for ((i = 0; i < BW; i++)); do
    d=$((i < half ? i : BW - 1 - i)); t=$((d * 100 / half))
    if [ "$TRUE" = 1 ]; then
      r=$((16 + 239 * t / 100)); g=$((16 + 74 * t / 100)); b=$((20 + 34 * t / 100))
      out="$out"$'\033[38;2;'"$r;$g;${b}m"
    else
      if [ "$t" -lt 30 ]; then out="$out"$'\033[38;5;237m'; elif [ "$t" -lt 65 ]; then out="$out"$'\033[38;5;131m'; else out="$out"$'\033[38;5;203m'; fi
    fi
    out="$out━"
  done
  printf '  %s%s%s\n' "$INKBG" "$out" "$R"
}

draw_logo() {
  local s="$1" m="$2" rows cols segs per r k seg line
  eval "rows=\$LOGO_${s}_ROWS cols=\$LOGO_${s}_COLS segs=\$LOGO_${s}_SEGS per=\$LOGO_${s}_PER"
  BW=$cols
  if [ "$ANIMATE" = 1 ]; then
    # Lay down the empty panel, then wipe the logo in from the left: the chevrons first, then the name.
    for ((r = 0; r < rows; r++)); do printf '  %s%*s%s\n' "$INKBG" "$cols" '' "$R"; done
    printf '\033[%dA' "$rows"
    for ((k = 0; k < segs; k++)); do
      for ((r = 0; r < rows; r++)); do
        eval "seg=\${LOGO_${s}${m}_${r}[$k]}"
        printf '\033[%dG%s\033[1B' $((k * per + 3)) "$seg"
      done
      printf '\033[%dA' "$rows"
      sleep 0.035
    done
    printf '\r\033[%dB' "$rows"
  else
    for ((r = 0; r < rows; r++)); do
      line=""
      for ((k = 0; k < segs; k++)); do eval "seg=\${LOGO_${s}${m}_${r}[$k]}"; line="$line$seg"; done
      printf '  %s\n' "$line"
    done
  fi
}

# The opening sequence in tool/intro.py. It fails on a terminal too small or plain for it, and the still banner is drawn.
# The same opening in full resolution, in its own small window, when this computer has a screen and a player.
video() {
  [ -f tool/intro.mp4 ] && [ -z "${SSH_CONNECTION:-}" ] && [ -z "${BF_NO_VIDEO:-}" ] || return 1
  [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || [ "$(uname -s)" = Darwin ] || return 1
  if command -v ffplay >/dev/null 2>&1; then
    ffplay -hide_banner -loglevel quiet -autoexit -noborder -an -window_title Brightforth tool/intro.mp4 </dev/null >/dev/null 2>&1
  elif command -v mpv >/dev/null 2>&1; then
    mpv --no-terminal --no-border --no-osc --title=Brightforth tool/intro.mp4 </dev/null >/dev/null 2>&1
  else
    return 1
  fi
}

intro() {
  [ "$COLORS" = 1 ] && [ "$UTF" = 1 ] && [ "$TRUE" = 1 ] && [ -f tool/intro.py ] && command -v python3 >/dev/null 2>&1 || return 1
  local sub="Flutter app"; [ -n "$1" ] && sub="Flutter app  $1"
  python3 tool/intro.py --tagline "$TAGLINE" --subtitle "$sub" "${@:2}"
  local rc=$?
  [ "$rc" = 130 ] && exit 130
  return "$rc"
}

banner() {
  local ver; ver="$(sed -n 's/^version:[[:space:]]*\([^+[:space:]]*\).*/\1/p' pubspec.yaml 2>/dev/null | head -n1)"
  say ""
  if [ "$ANIMATE" = 1 ]; then
    # After the video only the finished logo is left in the terminal. Without it the terminal plays the animation.
    if video; then
      if intro "$ver" --still; then say ""; return; fi
      ANIMATE=0
    elif intro "$ver"; then say ""; return
    fi
  fi
  if [ "$COLORS" = 1 ] && [ "$UTF" = 1 ] && [ -f tool/logo-art.sh ]; then
    . tool/logo-art.sh
    local size=W mode=X
    if [ "$COLS" -ge 118 ]; then size=L; elif [ "$COLS" -ge 100 ]; then size=M; elif [ "$COLS" -lt 80 ]; then size=C; fi
    [ "$TRUE" = 1 ] && mode=T
    draw_logo "$size" "$mode"
    local sub="Flutter app"; [ -n "$ver" ] && sub="Flutter app  ${ver}"
    panel_text "${MU}${TAGLINE}" "${#TAGLINE}"
    panel_text "${CO}${sub}" "${#sub}"
    panel_rule
    panel_text "" 0
  else
    say "  ${CO}${B}>>${R} ${B}${WH}bright${CO}forth${R}"
    say "  ${MU}${TAGLINE}${R}"
  fi
  say ""
}

# A rounded box. box_top "Title", then box_row for each line, then box_bottom.
box_top() { printf '  %s%s%s %s%s%s%s %s%s%s%s\n' "$MU" "$TL" "$H" "$R$B" "$1" "$R$MU" "" "$(rep "$H" $((BW - 5 - ${#1})))" "$TR" "" "$R"; }
box_row() {
  if [ "$COLORS" = 1 ]; then printf '  %s%s%s %s\033[%dG%s%s%s\n' "$MU" "$V" "$R" "$1" $((BW + 2)) "$MU" "$V" "$R"
  else printf '  %s %s\n' "$V" "$1"; fi
}
box_bottom() { printf '  %s%s%s%s%s\n' "$MU" "$BL" "$(rep "$H" $((BW - 2)))" "$BR" "$R"; }

# Arrow keys, j and k, or a number. The answer is left in $CHOICE. A finished menu folds into one line.
CHOICE=0
menu() {
  local title="$1"; shift
  local items=("$@") n=$# cur=0 key rest i
  if [ "$TTY" != 1 ] || [ "$YES" = 1 ]; then CHOICE=0; return; fi
  say "  ${B}${title}${R}  ${MU}up and down, then Enter. A number works too.${R}"
  printf '\033[?25l'
  while true; do
    for ((i = 0; i < n; i++)); do
      if [ "$i" = "$cur" ]; then printf '\033[2K   %s%s%s %s%d%s  %s%s%s\n' "$CO" "$PTR" "$R" "$CO" $((i + 1)) "$R" "$B" "${items[$i]}" "$R"
      else printf '\033[2K     %s%d%s  %s\n' "$MU" $((i + 1)) "$R" "${items[$i]}"; fi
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
  printf '\033[%dA\033[J\033[?25h' $((n + 1))
  say "  ${CO}${DOT}${R} ${title}  ${B}${items[$cur]}${R}"
  CHOICE=$cur
}

# Runs a command behind a small spinner of the two chevrons. $1 is what it is doing, the rest is the command.
SPIN_LOG=""
spin() {
  local msg="$1" pid f=0 a b rc
  shift
  [ -n "$SPIN_LOG" ] || SPIN_LOG="$(mktemp 2>/dev/null || echo /tmp/brightforth-run.$$)"
  "$@" >"$SPIN_LOG" 2>&1 &
  pid=$!
  if [ "$TTY" = 1 ] && [ "$COLORS" = 1 ]; then
    printf '\033[?25l'
    while kill -0 "$pid" 2>/dev/null; do
      case $((f % 4)) in 0) a="$MU"; b="$MU" ;; 1) a="$WH"; b="$MU" ;; 2) a="$WH"; b="$CO" ;; 3) a="$MU"; b="$CO" ;; esac
      printf '\r  %s%s%s%s%s  %s' "$a" "$PTR" "$b" "$PTR" "$R" "$msg"
      f=$((f + 1)); sleep 0.11
    done
    printf '\r\033[2K\033[?25h'
  fi
  wait "$pid"; rc=$?
  return $rc
}

if [ "$ACTION" = intro ]; then
  ANIMATE=1
  banner
  exit 0
fi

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

if command -v curl >/dev/null 2>&1; then
  down=0; port=9101
  box_top "Backend  ${ENV_NAME}"
  for s in auth social messenger funding wallet ai; do
    key="$(printf '%s' "$s" | tr '[:lower:]' '[:upper:]')_URL"
    url="$(sed -n 's/.*"'"$key"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$ENV_FILE" | head -n1)"
    url="${url:-http://${API_HOST:-localhost}:$port}"
    case "$url" in
      *example.com*) state="edit"; col="$MU" ;;
      *) if curl -fsS -m 2 "$url/health" >/dev/null 2>&1; then state="up"; col="$OKC"
         else state="down"; col="$ERC"; down=1; fi ;;
    esac
    if [ "$COLORS" = 1 ]; then box_row "${col}${DOT}${R}  $(printf '%-10s' "$s")${MU}${url}${R}$(printf '\033[%dG' $((BW - 6)))${col}${state}${R}"
    else printf '    %-5s %-10s %s\n' "$state" "$s" "$url"; fi
    port=$((port + 1))
  done
  box_bottom
  if [ "$down" = 1 ]; then say "  ${MU}Some services are not answering. To start the local backend: cd ../brightforth && ./dev.sh start${R}"; fi
  say ""
fi

if [ -z "$PLATFORM" ] && [ -z "$DEVICE" ]; then
  # The desktop app of this computer comes first, then the browsers, then phones.
  case "$(uname -s)" in
    Darwin)               ids=(macos);   labels=("macOS desktop app") ;;
    MINGW*|MSYS*|CYGWIN*) ids=(windows); labels=("Windows desktop app") ;;
    *)                    ids=(linux);   labels=("Linux desktop app") ;;
  esac
  ids+=(chrome web-server); labels+=("Web, in Chrome" "Web, open in any browser")
  case "$(uname -s)" in Darwin) ids+=(ios); labels+=("iPhone or iOS simulator") ;; esac
  ids+=(android); labels+=("Android phone or emulator")
  menu "Where do you want to run Brightforth?" "${labels[@]}"
  PLATFORM="${ids[$CHOICE]}"; PLATFORM_LABEL="${labels[$CHOICE]}"
  if [ -z "$MODE" ]; then
    modes=(debug profile release)
    menu "Which mode?" "Debug, with hot reload" "Profile, for measuring performance" "Release, as users get it"
    MODE="${modes[$CHOICE]}"
  fi
fi
MODE="${MODE:-debug}"
PLATFORM_LABEL="${PLATFORM_LABEL:-${PLATFORM:-$DEVICE}}"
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
    for p in 9100 9101 9102 9103 9104 9105 9106 9107 9108; do "$adb_bin" -s "$DEVICE" reverse "tcp:$p" "tcp:$p" >/dev/null 2>&1; done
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
if ! spin "Getting packages" flutter pub get; then
  fail "flutter pub get failed:"; tail -n 12 "$SPIN_LOG" | sed 's/^/      /'; exit 1
fi
info "Packages are up to date"
say ""

box_top "Launch"
box_row "${MU}Platform     ${R}${B}${PLATFORM_LABEL}${R}"
box_row "${MU}Environment  ${R}${B}${ENV_NAME}${R}"
box_row "${MU}Mode         ${R}${B}${MODE}${R}"
case "$PLATFORM" in chrome|web|web-server) box_row "${MU}Opens at     ${R}${CO}${B}http://localhost:${PORT}${R}" ;; esac
box_bottom
say "  ${MU}flutter ${args[*]}${R}"
say ""
say "  ${CO}r${R} hot reload     ${CO}R${R} hot restart     ${CO}q${R} quit"
say ""
rm -f "$SPIN_LOG" 2>/dev/null
# The desktop app needs a launcher entry so the taskbar shows the Brightforth icon.
if [ "$PLATFORM" = linux ] && [ "$(uname -s)" = Linux ] && [ -f linux/install-launcher.sh ]; then
  case "$(uname -m)" in aarch64|arm64) arch=arm64 ;; *) arch=x64 ;; esac
  bash linux/install-launcher.sh --quiet "$PWD/build/linux/$arch/$MODE/bundle" >/dev/null 2>&1 || true
fi
exec flutter "${args[@]}"
