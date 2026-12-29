#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if (( EUID == 0 )); then echo "Do not run SRCDS as root." >&2; exit 1; fi
if [[ ! -x server/srcds_run || ! -s start-map.txt ]]; then echo "Run bash install.sh first." >&2; exit 1; fi
exec 9>server/.shaft.lock
flock -n 9 || { echo "Server or installer already running." >&2; exit 1; }
map=$(tr -d '\r' < start-map.txt)
port=${PORT:-27016}
slots=${MAXPLAYERS:-32}
if [[ ! $map =~ ^(deathrun|dr)_[a-z0-9_]+$ || ! -f server/garrysmod/maps/$map.bsp ]] || ! grep -Fxq "$map" server/garrysmod/shaftcycle.txt; then
    echo "Invalid start-map.txt. Choose a map from server/garrysmod/shaftcycle.txt." >&2
    exit 1
fi
if [[ ! $port =~ ^[1-9][0-9]{0,4}$ || ! $slots =~ ^[1-9][0-9]?$ ]] || (( port < 1024 || port > 65535 || slots > 32 || slots < 2 )); then
    echo "Use PORT=1024..65535 and MAXPLAYERS=2..32." >&2
    exit 1
fi
umask 077
export LC_ALL=C.UTF-8
if [[ -f server/garrysmod/sv.db ]]; then python3 -B backup_shaft.py --daily; fi
cd server
exec ./srcds_run -game garrysmod -console -norestart -condebug -nohltv -port "$port" -maxplayers "$slots" \
    +mapcyclefile shaftcycle.txt +sv_hibernate_think 1 +servercfgfile shaft.cfg +gamemode deathrun +map "$map"
