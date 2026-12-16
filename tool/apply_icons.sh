#!/usr/bin/env bash
# Copies the Brightforth icons into whichever platform folders exist. Safe to run any time.
cd "$(dirname "$0")/.." || exit 1
for p in android web ios macos windows; do
  [ -d "$p" ] || continue
  (cd "tool/icons" && find "$p" -type f) | while IFS= read -r f; do
    [ -d "$(dirname "$f")" ] || continue
    cmp -s "tool/icons/$f" "$f" || cp "tool/icons/$f" "$f"
  done
done
exit 0
