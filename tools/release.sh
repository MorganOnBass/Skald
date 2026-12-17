#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# CI only, on a v* tag: upload the RPM to the project's package registry,
# create a GitLab release with the CHANGELOG entry (with the job's own token),
# then the same release, with the same RPM, on the GitHub mirror.
set -eu
cd "$(dirname "$0")/.."
: "${CI_COMMIT_TAG:?tags only}" "${CI_JOB_TOKEN:?CI only}"
VERSION=${CI_COMMIT_TAG#v}
RPM=dist/skald-$VERSION-1.aarch64.rpm
[ -f "$RPM" ] || { echo "$RPM wasn't built" >&2; exit 1; }
mkdir -p build   # a fresh checkout: only dist/ comes over from the build job

# The release notes are the CHANGELOG section for this version.
NOTES=$(awk -v v="$VERSION" '
    $0 ~ "^## " v "( |$)" { on = 1; next }
    on && /^## / { exit }
    on { print }' CHANGELOG.md)
[ -n "$NOTES" ] || { echo "CHANGELOG.md has no entry for $VERSION" >&2; exit 1; }
grep -q -E "^## $VERSION \(unreleased\)" CHANGELOG.md && { echo "CHANGELOG still says $VERSION is unreleased" >&2; exit 1; }

PKG="$CI_API_V4_URL/projects/$CI_PROJECT_ID/packages/generic/skald/$VERSION/$(basename "$RPM")"
curl -fsS --retry 3 --retry-all-errors --header "JOB-TOKEN: $CI_JOB_TOKEN" --upload-file "$RPM" "$PKG" >/dev/null
echo "uploaded $(basename "$RPM")"

INSTALL="Install: copy the RPM to the phone, allow untrusted software (Settings → System → Untrusted software), and open the file in the file manager. Details in the README."
python3 -c '
import json, sys
tag, version, notes, install, url, name = sys.argv[1:7]
body = notes.strip() + "\n\n" + install
json.dump({
    "tag_name": tag,
    "name": "Skald " + version,
    "description": body,
    "assets": {"links": [{"name": name, "url": url, "link_type": "package"}]},
}, open("build/release.json", "w"))
json.dump({"tag_name": tag, "name": "Skald " + version, "body": body,
           "draft": False, "prerelease": False}, open("build/github-release.json", "w"))
' "$CI_COMMIT_TAG" "$VERSION" "$NOTES" "$INSTALL" "$PKG" "$(basename "$RPM")"
curl -fsS --retry 3 --retry-all-errors --header "JOB-TOKEN: $CI_JOB_TOKEN" --header "Content-Type: application/json" \
    --data @build/release.json "$CI_API_V4_URL/projects/$CI_PROJECT_ID/releases" >/dev/null
echo "released $CI_COMMIT_TAG on GitLab"

# The GitHub mirror gets the same release and the same RPM. Nothing is built
# there: the push mirror carries the code and tag, this carries the file.
if [ -z "${GITHUB_TOKEN:-}" ]; then
    echo "GITHUB_TOKEN not set: skipping the GitHub release"
    exit 0
fi
GH=${GITHUB_REPO:-MorganOnBass/Skald}
H=build/github-headers
( umask 077; printf 'Authorization: Bearer %s\nAccept: application/vnd.github+json\nX-GitHub-Api-Version: 2022-11-28\n' "$GITHUB_TOKEN" > "$H" )
trap 'rm -f "$H"' EXIT

# Wait for the push mirror to bring the tag over (usually seconds).
i=0
until curl -fsS -o /dev/null -H @"$H" "https://api.github.com/repos/$GH/git/ref/tags/$CI_COMMIT_TAG"; do
    i=$((i + 1))
    [ $i -le 30 ] || { echo "$CI_COMMIT_TAG never reached $GH; check the push mirror" >&2; exit 1; }
    sleep 10
done

id=$(curl -fsS -H @"$H" --data @build/github-release.json "https://api.github.com/repos/$GH/releases" \
     | python3 -c 'import json, sys; print(json.load(sys.stdin)["id"])')
curl -fsS -H @"$H" -H "Content-Type: application/x-rpm" --data-binary @"$RPM" \
    "https://uploads.github.com/repos/$GH/releases/$id/assets?name=$(basename "$RPM")" >/dev/null
echo "released $CI_COMMIT_TAG on GitHub ($GH)"
