#!/bin/sh
# Copy Skald onto the phone. Needs the one-time setup in the README
# (/usr/share/skald owned by defaultuser). Doesn't touch anything else.
set -eu
cd "$(dirname "$0")/.."
HOST=${SKALD_HOST:-callback}

[ -f icons/skald.png ] || tools/icon.sh

COPYFILE_DISABLE=1 tar --format ustar -cf - qml skald.desktop icons/skald.png | ssh "$HOST" '
    set -e
    d=/usr/share/skald
    [ -w "$d" ] || { echo "$d is missing or not writable: do the one-time setup in the README" >&2; exit 1; }
    rm -rf "$d/qml" "$d/icons"
    tar -C "$d" -xf -
    mv "$d/icons/skald.png" "$d/skald.png"
    rmdir "$d/icons"
'
echo "deployed to $HOST"
