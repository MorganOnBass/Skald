# SPDX-License-Identifier: GPL-3.0-or-later
# Build container for Skald's native QML module.
# GCC 13 to match the phone's libstdc++ (6.0.32). Headers and libraries come
# from Jolla's own RPMs, unpacked into build/sysroot by tools/build-native.sh.
FROM docker.io/library/gcc:13
RUN apt-get update \
    && apt-get install -y --no-install-recommends libarchive-tools \
    && rm -rf /var/lib/apt/lists/*
