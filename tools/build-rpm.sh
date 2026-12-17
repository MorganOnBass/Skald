#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Package Skald as dist/skald-<version>-1.aarch64.rpm. Needs build/skald
# (tools/build-launcher.sh) and qml/native/libskaldnative.so
# (tools/build-native.sh).
set -eu
cd "$(dirname "$0")/.."
CONTAINER=${CONTAINER:-docker}   # or podman (the CI runner)
VERSION=$(tools/version.sh)

for f in build/skald qml/native/libskaldnative.so; do
    [ -f "$f" ] || { echo "$f is missing: build it first" >&2; exit 1; }
    file "$f" | grep -q "ARM aarch64" || { echo "$f isn't an aarch64 binary" >&2; exit 1; }
done
[ -f icons/skald.png ] || tools/icon.sh

R=build/rpmroot
rm -rf "$R" dist
mkdir -p "$R/usr/bin" "$R/usr/share/skald" "$R/usr/share/applications" "$R/usr/share/licenses/skald" dist
install -m 755 build/skald "$R/usr/bin/skald"
# tar, not cp: no macOS extended attributes or .DS_Store in the package.
COPYFILE_DISABLE=1 tar --format ustar --exclude .DS_Store -cf - qml | tar -xf - -C "$R/usr/share/skald"
install -m 644 icons/skald.png "$R/usr/share/skald/skald.png"
install -m 644 skald.desktop "$R/usr/share/applications/skald.desktop"
install -m 644 LICENSE "$R/usr/share/licenses/skald/LICENSE"

$CONTAINER build -q --platform linux/arm64 -t skald-rpm packaging >/dev/null
$CONTAINER run --rm --platform linux/arm64 -v "$PWD:/src" -w /src skald-rpm \
    rpmbuild -bb --quiet \
        --define "_topdir /tmp/rpmbuild" \
        --define "_sourcedir /src/$R" \
        --define "_rpmdir /src/dist" \
        --define "_build_name_fmt %%{NAME}-%%{VERSION}-%%{RELEASE}.%%{ARCH}.rpm" \
        --define "skald_version $VERSION" \
        packaging/skald.spec
ls -l dist/
