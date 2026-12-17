#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Render icons/skald.svg to icons/skald.png (172 px) with macOS sips.
# (Quick Look's qlmanage draws SVGs at the wrong scale.)
set -eu
cd "$(dirname "$0")/../icons"
sips -s format png -z 172 172 skald.svg --out skald.png >/dev/null
echo "icons/skald.png"
