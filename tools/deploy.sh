#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copy Skald onto the phone. Needs the one-time setup in the README
# (/usr/share/skald owned by defaultuser). Doesn't touch anything else.
set -eu
cd "$(dirname "$0")/.."
HOST=${SKALD_HOST:-callback}

[ -f icons/skald.png ] || tools/icon.sh
[ build/skald -nt launcher/skald.c ] || tools/build-launcher.sh

COPYFILE_DISABLE=1 tar --format ustar -cf - qml skald.desktop icons/skald.png build/skald | ssh "$HOST" '
    set -e
    d=/usr/share/skald
    [ -w "$d" ] || { echo "$d is missing or not writable: do the one-time setup in the README" >&2; exit 1; }
    rm -rf "$d/qml" "$d/icons" "$d/build"
    tar -C "$d" -xf -
    mv "$d/icons/skald.png" "$d/skald.png"
    mv "$d/build/skald" "$d/skald"
    rmdir "$d/icons" "$d/build"
    # The sandbox (sailjaild) only accepts a real .desktop file in
    # /usr/share/applications (not a symlink, not ~/.local) and only runs a
    # launcher from the standard bin directories. Installing those needs
    # root, so just say when they are out of date.
    stale=""
    cmp -s "$d/skald.desktop" /usr/share/applications/skald.desktop || stale="$stale skald.desktop"
    cmp -s "$d/skald" /usr/bin/skald || stale="$stale launcher"
    [ -z "$stale" ] || echo "out of date:$stale -- run the root install step in the README" >&2
'
echo "deployed to $HOST"
