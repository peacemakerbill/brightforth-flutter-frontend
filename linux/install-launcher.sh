#!/usr/bin/env bash
# Adds Brightforth to the application menu with its icon, so the taskbar and the
# launcher show the mark on every Linux desktop, Wayland included. ./run.sh does this
# by itself before it starts the desktop app.
#
#   bash linux/install-launcher.sh [--quiet] [folder of the built app]
#
# The folder defaults to the release build: build/linux/x64/release/bundle
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
quiet=0
if [ "${1:-}" = "--quiet" ]; then quiet=1; shift; fi
bundle=${1:-$here/build/linux/x64/release/bundle}
id=com.brightforth.brightforth_frontend
if [ "$quiet" = 0 ] && [ ! -x "$bundle/brightforth_frontend" ]; then
  echo "No built app in $bundle. Run flutter build linux first, or pass the folder." >&2
  exit 1
fi
data=${XDG_DATA_HOME:-$HOME/.local/share}
apps=$data/applications
mkdir -p "$apps"
changed=0
for size in 32 48 64 128 256 512; do
  src=$here/linux/icons/$size.png
  [ "$size" = 512 ] && src=$here/assets/branding/app-icon.png
  [ -f "$src" ] || continue
  dir=$data/icons/hicolor/${size}x${size}/apps
  mkdir -p "$dir"
  if ! cmp -s "$src" "$dir/$id.png" 2>/dev/null; then cp "$src" "$dir/$id.png"; changed=1; fi
done
icon=$data/icons/hicolor/256x256/apps/$id.png
[ -f "$icon" ] || icon=$data/icons/hicolor/512x512/apps/$id.png
entry="[Desktop Entry]
Type=Application
Name=Brightforth
Comment=Get your ideas funded, clear a debt and build your network
Exec=\"$bundle/brightforth_frontend\" %u
Icon=$icon
Terminal=false
Categories=Network;Finance;
MimeType=x-scheme-handler/brightforth;
StartupWMClass=$id"
if [ "$(cat "$apps/$id.desktop" 2>/dev/null || true)" != "$entry" ]; then
  printf '%s\n' "$entry" > "$apps/$id.desktop"
  changed=1
fi
if [ "$changed" = 1 ]; then
  update-desktop-database "$apps" 2>/dev/null || true
  xdg-mime default "$id.desktop" x-scheme-handler/brightforth 2>/dev/null || true
  gtk-update-icon-cache -f -t "$data/icons/hicolor" 2>/dev/null || true
fi
[ "$quiet" = 1 ] || echo "Brightforth is in your application menu."
