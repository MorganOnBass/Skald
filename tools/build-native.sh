#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Build qml/native/libskaldnative.so for the phone (aarch64, Qt 5.6, GStreamer).
#
# Headers and libraries are Jolla's own RPMs for the phone's release (public
# repo), unpacked into build/sysroot. Compiled with GCC 13 in Docker, native on
# an Apple Silicon Mac; moc is Jolla's aarch64 moc, run through Jolla's own
# dynamic loader so the container's older glibc doesn't matter.
set -eu
cd "$(dirname "$0")/.."
CONTAINER=${CONTAINER:-docker}   # or podman (the CI runner)

RELEASE=${SAILFISH_RELEASE:-5.3.0.27}
REPO=https://releases.jolla.com/releases/$RELEASE/jolla/aarch64
PKGS="glibc glibc-devel glibc-headers linux-glibc-devel
      qt5-qtcore qt5-qtcore-devel qt5-qtgui qt5-qtgui-devel qt5-qtnetwork qt5-qtnetwork-devel
      qt5-qtdbus qt5-qtdbus-devel
      qt5-qtdeclarative qt5-qtdeclarative-devel qt5-tools
      gstreamer1.0 gstreamer1.0-devel glib2 glib2-devel"

mkdir -p build/rpms
STAMP=build/rpms/.done-$RELEASE-$(echo $PKGS | cksum | cut -d" " -f1)
if [ ! -f "$STAMP" ]; then
    rm -rf build/rpms/*.rpm build/rpms/.done-* build/sysroot
    echo "fetching Jolla $RELEASE packages"
    curl -fsS --retry 5 --retry-delay 3 --retry-all-errors "$REPO/repodata/repomd.xml" -o build/rpms/repomd.xml
    primary=$(grep -o 'repodata/[^"]*primary.xml.gz' build/rpms/repomd.xml | head -1)
    curl -fsS --retry 5 --retry-delay 3 --retry-all-errors "$REPO/$primary" | gunzip -c > build/rpms/primary.xml
    for name in $PKGS; do
        set -- $(python3 -I -c '
import re, sys
x = open("build/rpms/primary.xml").read()
for p in re.findall(r"<package type=\"rpm\">.*?</package>", x, re.S):
    if re.search(r"<name>(.*?)</name>", p).group(1) == sys.argv[1] and "<arch>aarch64</arch>" in p:
        loc = re.search(r"<location href=\"(.*?)\"", p).group(1)
        sha = re.search(r"<checksum type=\"sha256\"[^>]*>([0-9a-f]{64})</checksum>", p).group(1)
        print(loc, sha); break
' "$name")
        loc=${1:-}; sha=${2:-}
        [ -n "$loc" ] && [ -n "$sha" ] || { echo "package $name not found in $REPO" >&2; exit 1; }
        echo "  $name"
        out="build/rpms/$(basename "$loc")"
        curl -fsS --retry 5 --retry-delay 3 --retry-all-errors "$REPO/$loc" -o "$out"
        # The repo metadata came over HTTPS from Jolla; hold every package to it.
        got=$(shasum -a 256 "$out" | cut -d" " -f1)
        [ "$got" = "$sha" ] || { rm -f "$out"; echo "checksum mismatch for $name, stopping" >&2; exit 1; }
    done
    touch "$STAMP"
fi

$CONTAINER build -q --platform linux/arm64 -t skald-build native >/dev/null

VERSION=$(tools/version.sh)
$CONTAINER run --rm --platform linux/arm64 -v "$PWD:/src" -w /src -e VERSION="$VERSION" skald-build sh -eu -c '
    SR=/src/build/sysroot
    if [ ! -d $SR/usr/include/qt5 ]; then
        rm -rf $SR; mkdir -p $SR
        for r in build/rpms/*.rpm; do bsdtar -xf "$r" -C $SR; done
    fi
    LDSO=$(ls $SR/lib/ld-linux-aarch64.so.1 $SR/usr/lib/ld-linux-aarch64.so.1 2>/dev/null | head -1)
    moc() { "$LDSO" --library-path $SR/lib64:$SR/usr/lib64 $SR/usr/lib64/qt5/bin/moc "$@"; }

    O=build/native; rm -rf $O; mkdir -p $O
    for h in native/*.h; do moc "$h" -o $O/moc_$(basename "$h" .h).cpp; done
    moc native/plugin.cpp -o $O/plugin.moc

    Q=$SR/usr/include/qt5
    CXXFLAGS="-std=c++11 -O2 -fPIC -Wall -Wextra -fvisibility=hidden
        -DQT_NO_DEBUG -DQT_PLUGIN -DQT_QML_LIB -DQT_DBUS_LIB -DQT_NETWORK_LIB -DQT_GUI_LIB -DQT_CORE_LIB
        --sysroot=$SR -B$SR/usr/lib64 -I$O -Inative
        -I$Q -I$Q/QtCore -I$Q/QtGui -I$Q/QtNetwork -I$Q/QtDBus -I$Q/QtQml
        -I$SR/usr/include/gstreamer-1.0 -I$SR/usr/include/glib-2.0 -I$SR/usr/lib64/glib-2.0/include"
    g++ $CXXFLAGS -DSKALD_VERSION="\"$VERSION\"" -shared -o qml/native/libskaldnative.so \
        native/*.cpp $O/moc_*.cpp \
        -L$SR/usr/lib64 -L$SR/lib64 -Wl,-rpath-link,$SR/usr/lib64:$SR/lib64 \
        -lQt5Qml -lQt5DBus -lQt5Network -lQt5Gui -lQt5Core -lgstreamer-1.0 -lgobject-2.0 -lglib-2.0
    strip qml/native/libskaldnative.so
'
ls -l qml/native/libskaldnative.so
