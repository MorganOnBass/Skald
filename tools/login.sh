#!/bin/sh
# Sign Skald in from the Mac, so nobody has to type a URL and password on a
# phone keypad. The password stays on this machine: the phone only gets the
# Subsonic token md5(password + salt) and the salt, written to dconf.
set -eu
HOST=${SKALD_HOST:-callback}

printf 'Server (e.g. https://music.example.net): '
read -r server
printf 'Username: '
read -r user
trap 'stty echo 2>/dev/null' EXIT INT TERM
stty -echo
printf 'Password: '
read -r pw
stty echo
echo

server=${server%/}
case $server in http://*|https://*) ;; *) server="https://$server" ;; esac
salt=$(openssl rand -hex 8)
token=$(printf '%s' "$pw$salt" | md5 -q 2>/dev/null || printf '%s' "$pw$salt" | md5sum | cut -d' ' -f1)
pw=
u=$(python3 -I -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$user")

resp=$(curl -fsS --max-time 15 "$server/rest/ping.view?u=$u&t=$token&s=$salt&v=1.16.1&c=skald&f=json")
case $resp in
    *'"status":"ok"'*) echo "Server accepted the login." ;;
    *) echo "Login failed: $resp" >&2; exit 1 ;;
esac

case "$server$user" in *"'"*) echo "Quote characters in server or username aren't supported" >&2; exit 1 ;; esac

ssh "$HOST" "
    export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/\$(id -u)/dbus/user_bus_socket
    dconf write /apps/skald/server \"'$server'\"
    dconf write /apps/skald/user \"'$user'\"
    dconf write /apps/skald/salt \"'$salt'\"
    dconf write /apps/skald/token \"'$token'\"
"
echo "Skald on $HOST is signed in to $server as $user."
