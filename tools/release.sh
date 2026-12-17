#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# CI only, on a v* tag: upload the RPM to the project's package registry and
# create a GitLab release with the CHANGELOG entry. Uses the job's own token.
set -eu
cd "$(dirname "$0")/.."
: "${CI_COMMIT_TAG:?tags only}" "${CI_JOB_TOKEN:?CI only}"
VERSION=${CI_COMMIT_TAG#v}
RPM=dist/skald-$VERSION-1.aarch64.rpm
[ -f "$RPM" ] || { echo "$RPM wasn't built" >&2; exit 1; }

# The release notes are the CHANGELOG section for this version.
NOTES=$(awk -v v="$VERSION" '
    $0 ~ "^## " v "( |$)" { on = 1; next }
    on && /^## / { exit }
    on { print }' CHANGELOG.md)
[ -n "$NOTES" ] || { echo "CHANGELOG.md has no entry for $VERSION" >&2; exit 1; }
grep -q -E "^## $VERSION \(unreleased\)" CHANGELOG.md && { echo "CHANGELOG still says $VERSION is unreleased" >&2; exit 1; }

PKG="$CI_API_V4_URL/projects/$CI_PROJECT_ID/packages/generic/skald/$VERSION/$(basename "$RPM")"
curl -fsS --header "JOB-TOKEN: $CI_JOB_TOKEN" --upload-file "$RPM" "$PKG" >/dev/null
echo "uploaded $(basename "$RPM")"

python3 -c '
import json, sys
tag, version, notes, url, name = sys.argv[1:6]
print(json.dumps({
    "tag_name": tag,
    "name": "Skald " + version,
    "description": notes.strip() + "\n\nInstall: copy the RPM to the phone, allow untrusted software "
                   "(Settings → System → Untrusted software), and open the file in the file manager.",
    "assets": {"links": [{"name": name, "url": url, "link_type": "package"}]},
}))' "$CI_COMMIT_TAG" "$VERSION" "$NOTES" "$PKG" "$(basename "$RPM")" > build/release.json
curl -fsS --header "JOB-TOKEN: $CI_JOB_TOKEN" --header "Content-Type: application/json" \
    --data @build/release.json "$CI_API_V4_URL/projects/$CI_PROJECT_ID/releases" >/dev/null
echo "released $CI_COMMIT_TAG"
