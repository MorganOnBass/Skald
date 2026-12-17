#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Build launcher/skald.c for the phone (aarch64 Linux, glibc) in a Docker
# GCC container. Native on an Apple Silicon Mac. Output: build/skald.
# gcc:14 is Debian bookworm, glibc 2.36: older than the phone's 2.41.
set -eu
cd "$(dirname "$0")/.."
CONTAINER=${CONTAINER:-docker}   # or podman (the CI runner)
mkdir -p build
$CONTAINER run --rm --platform linux/arm64 -v "$PWD:/src" -w /src docker.io/library/gcc:14 \
    gcc -O2 -Wall -Wextra -o build/skald launcher/skald.c -ldl
file build/skald
