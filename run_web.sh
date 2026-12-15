#!/usr/bin/env bash
# Brightforth in Chrome on port 2000, no menus. Any run.sh option can be added, for example: ./run_web.sh --port 3000
exec bash "$(dirname "$0")/run.sh" --platform chrome --mode debug --quick "$@"
