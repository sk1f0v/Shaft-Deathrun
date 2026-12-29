#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if (( EUID == 0 )); then echo "Run as the installation owner." >&2; exit 1; fi
if [[ ! -d .git ]]; then echo "Use a Git clone or extract the new ZIP and run bash install.sh." >&2; exit 1; fi
mkdir -p server
(
    flock -n 9 || { echo "Stop the server before updating." >&2; exit 1; }
    git pull --ff-only
) 9>server/.shaft.lock
exec bash install.sh "$@"
