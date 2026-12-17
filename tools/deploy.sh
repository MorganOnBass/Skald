#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Build the RPM, copy it to the phone's Downloads, and print the install
# command (installing needs the Developer mode password, so it's yours to run).
set -eu
cd "$(dirname "$0")/.."
HOST=${SKALD_HOST:-callback}

[ build/skald -nt launcher/skald.c ] || tools/build-launcher.sh
tools/build-native.sh
tools/build-rpm.sh >/dev/null
rpm=$(ls dist/skald-*.aarch64.rpm | head -1)
scp -q "$rpm" "$HOST:Downloads/"
echo "copied $(basename "$rpm") to $HOST:Downloads. Install it with:"
echo
echo "  ssh -t $HOST devel-su pkcon --noninteractive --allow-reinstall install-local Downloads/$(basename "$rpm")"
