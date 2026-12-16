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
    # The sandbox (sailjaild) only accepts a real .desktop file in
    # /usr/share/applications: not a symlink, not ~/.local. Copying it there
    # needs root, so only nag when it is out of date.
    cmp -s "$d/skald.desktop" /usr/share/applications/skald.desktop || {
        echo "skald.desktop changed: as root, copy $d/skald.desktop to /usr/share/applications/ (see README)" >&2
    }
'
echo "deployed to $HOST"
