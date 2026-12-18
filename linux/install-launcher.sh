#!/usr/bin/env bash
# Adds Brightforth to the application menu with its icon, so the taskbar and the
# launcher show the mark on every Linux desktop, Wayland included.
#
#   bash linux/install-launcher.sh [folder of the built app]
#
# The folder defaults to the release build: build/linux/x64/release/bundle
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
bundle=${1:-$here/build/linux/x64/release/bundle}
id=com.brightforth.brightforth_frontend
if [ ! -x "$bundle/brightforth_frontend" ]; then
  echo "No built app in $bundle. Run flutter build linux first, or pass the folder." >&2
  exit 1
fi
icons=${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/512x512/apps
apps=${XDG_DATA_HOME:-$HOME/.local/share}/applications
mkdir -p "$icons" "$apps"
cp "$here/assets/brand/app-icon.png" "$icons/$id.png"
cat > "$apps/$id.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Brightforth
Comment=Get your ideas funded, clear a debt and build your network
Exec=$bundle/brightforth_frontend
Icon=$id
Terminal=false
Categories=Network;Finance;
StartupWMClass=$id
EOF
update-desktop-database "$apps" 2>/dev/null || true
gtk-update-icon-cache -f -t "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor" 2>/dev/null || true
echo "Brightforth is in your application menu."
