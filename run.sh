#!/usr/bin/env bash
# Run the app in Chrome on port 2000.   ./run.sh    or   PORT=3000 ./run.sh
set -e
cd "$(dirname "$0")"
exec flutter run -d chrome --web-port "${PORT:-2000}" "$@"
