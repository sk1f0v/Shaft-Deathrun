#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$(pwd -P)
if [[ $(uname -sm) != "Linux x86_64" || $EUID == 0 ]]; then
    echo "Use a regular user on Debian or Ubuntu x86_64." >&2
    exit 1
fi
if [[ ! $root =~ ^/[a-zA-Z0-9._/-]+$ ]]; then
    echo "Use a path without spaces or special characters." >&2
    exit 1
fi
service=0
args=()
for arg in "$@"; do
    case "$arg" in
        --service) service=1 ;;
        --offline|--validate) args+=("$arg") ;;
        *) echo "Usage: bash install.sh [--service] [--validate] [--offline]" >&2; exit 2 ;;
    esac
done
export LC_ALL=C.UTF-8
deps=(ca-certificates python3 lib32gcc-s1 lib32stdc++6 libc6-i386 util-linux)
missing=()
for pkg in "${deps[@]}"; do
    if [[ $(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null || true) != "install ok installed" ]]; then
        missing+=("$pkg")
    fi
done
if (( ${#missing[@]} )); then
    sudo apt-get update
    sudo apt-get install -y --no-install-recommends "${missing[@]}"
fi
python3 -c 'import sys; sys.exit("Python 3.10+ required" if sys.version_info < (3,10) else 0)'
mkdir -p server
exec 9>server/.shaft.lock
flock -n 9 || { echo "Stop the server or wait for installation to finish." >&2; exit 1; }
python3 -B -X utf8 deploy.py "${args[@]}"
exec 9>&-
if (( service )); then
    user=$(id -un)
    [[ $user =~ ^[a-zA-Z_][a-zA-Z0-9_-]*$ && -d /run/systemd/system ]] || { echo "A regular account and systemd are required." >&2; exit 1; }
    unit=/etc/systemd/system/shaft-deathrun.service
    if [[ -e $unit ]] && ! grep -Fxq "WorkingDirectory=$root" "$unit"; then
        echo "A different installation already owns $unit" >&2
        exit 1
    fi
    sudo tee "$unit" >/dev/null <<UNIT
[Unit]
Description=Shaft.CC Deathrun
After=network-online.target
Wants=network-online.target

[Service]
User=$user
WorkingDirectory=$root
ExecStart=/bin/bash $root/start.sh
Restart=on-failure
RestartSec=10
KillSignal=SIGINT
TimeoutStopSec=45
NoNewPrivileges=true
UMask=0077

[Install]
WantedBy=multi-user.target
UNIT
    sudo systemctl daemon-reload
    sudo systemctl enable --now shaft-deathrun.service
else
    echo "Run: bash start.sh"
fi
