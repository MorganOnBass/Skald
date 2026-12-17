#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# The version to build: the tag's on a release tag (v0.1.0 -> 0.1.0),
# otherwise the newest CHANGELOG version plus ~git<date>.<commit>, which RPM
# sorts before that release.
set -eu
cd "$(dirname "$0")/.."
if [ -n "${CI_COMMIT_TAG:-}" ]; then
    echo "${CI_COMMIT_TAG#v}"
    exit
fi
base=$(grep -m1 -E '^## [0-9]+\.[0-9]+\.[0-9]+' CHANGELOG.md | awk '{print $2}')
echo "${base}~git$(git log -1 --format=%cd --date=format:%Y%m%d).$(git rev-parse --short HEAD)"
