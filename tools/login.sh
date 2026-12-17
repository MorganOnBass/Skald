#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Sign Skald in from a computer, so nobody has to type a 26-character key on
# a phone keypad. Uses an OpenSubsonic API key (Navidrome 0.65+: Settings >
# Players & API keys > Create). The key is checked against the server, then
# written over SSH to Skald's private login file on the phone
# (~/.local/share/net.mackechnie/skald/login.json, mode 0600). Any login left
# in dconf by older versions is wiped.
set -eu
HOST=${SKALD_HOST:-callback}

printf 'Server (e.g. https://music.example.net): '
read -r server
trap 'stty echo 2>/dev/null' EXIT INT TERM
stty -echo
printf 'API key: '
read -r key
stty echo
echo

server=${server%/}
case $server in http://*|https://*) ;; *) server="https://$server" ;; esac
case $key in *[!A-Za-z0-9_-]*|'') echo "That doesn't look like an API key" >&2; exit 1 ;; esac
case "$server" in *"'"*) echo "Quote characters in the server address aren't supported" >&2; exit 1 ;; esac

q="apiKey=$key&v=1.16.1&c=skald&f=json"
resp=$(curl -fsS --max-time 15 "$server/rest/ping.view?$q")
case $resp in
    *'"status":"ok"'*) ;;
    *) echo "The server refused the key: $resp" >&2; exit 1 ;;
esac
user=$(curl -fsS --max-time 15 "$server/rest/tokenInfo.view?$q" \
    | python3 -I -c 'import sys, json; print(json.load(sys.stdin)["subsonic-response"].get("tokenInfo", {}).get("username", ""))' \
    2>/dev/null || true)

# JSON built here, sent base64 so no shell quoting can mangle it.
blob=$(python3 -I -c 'import base64, json, sys; print(base64.b64encode(json.dumps({"server": sys.argv[1], "apiKey": sys.argv[2], "user": sys.argv[3], "token": "", "salt": ""}).encode()).decode())' "$server" "$key" "$user")
ssh "$HOST" "
    set -e
    umask 077
    d=\$HOME/.local/share/net.mackechnie/skald
    mkdir -p \$d
    echo $blob | base64 -d > \$d/login.json.tmp
    mv \$d/login.json.tmp \$d/login.json
    export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/\$(id -u)/dbus/user_bus_socket
    for k in server apiKey user token salt; do dconf reset /apps/skald/\$k; done
"
key=
blob=
echo "Skald on $HOST is signed in to $server${user:+ as $user} with an API key."
