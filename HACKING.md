# Working on Skald

## Layout

- `qml/`: the app. Pure QML on Qt 5.6 and Silica. Qt on Sailfish is 5.6,
  so JavaScript is ES5: `var`, `function`, no arrow functions or template
  strings.
- `qml/Session.qml`: shared state (settings, API, player, downloads) as a
  singleton, because pages built by Silica's page stack can't see ids in
  `skald.qml`. (It isn't called `Skald.qml` because macOS can't tell that
  apart from `skald.qml`.)
- `native/`: a small C++ QML module, imported as `qml.native 1.0`:
  - `GaplessPlayer`: GStreamer playbin with gapless track changes
    (`about-to-finish`). QtMultimedia 5.6's GStreamer backend can't do
    gapless.
  - `OfflineStore`: album downloads, to the phone or a memory card.
  - `NetworkInfo`: Connman's default route, for the Wi-Fi/mobile quality.
  - `CoverCache`: cover art as local files, for MPRIS. Server URLs carry
    the login and MPRIS metadata is readable on the session bus.
- `launcher/skald.c`: `/usr/bin/skald`, a stand-in for `sailfish-qml skald`
  that sets `SOUP_FORCE_HTTP1=1` first. Over HTTP/2, the phone's
  GStreamer/libsoup3 never resumed a paused download, so long tracks stopped
  after about 80 seconds. Sailjail can't set environment variables and only
  lets the Exec binary into the sandbox, so it has to be a binary.
- `packaging/`: the RPM spec and its build container.

## Building

Everything builds in arm64 Linux containers with Docker or Podman
(`CONTAINER=podman`). Native on an Apple Silicon Mac; elsewhere you need
arm64 emulation.

    tools/build-launcher.sh   # build/skald
    tools/build-native.sh     # qml/native/libskaldnative.so
    tools/build-rpm.sh        # dist/skald-<version>-1.aarch64.rpm

`build-native.sh` uses Jolla's own RPMs for the phone's Sailfish release as
the sysroot (each checked against the SHA-256 in Jolla's repository
metadata), compiles with GCC 13 to match the phone's libstdc++, and runs
Jolla's arm64 `moc` through Jolla's dynamic loader. Set `SAILFISH_RELEASE`
to build against another release.

The QML module directory is imported as `qml.native 1.0`: SailfishApp puts
`/usr/share/skald` on the import path, so the qmldir `module` line has to
say `qml.native`, and Qt 5.6 only shows C++ types to a versioned import.

## Trying it on a phone

Needs Developer mode and an SSH host called `callback` (or set
`SKALD_HOST`).

    tools/deploy.sh

builds the RPM, copies it to the phone's Downloads and prints the install
command, which needs the Developer mode password:

    ssh -t callback devel-su pkcon --noninteractive --allow-reinstall install-local Downloads/skald-….rpm

Start Skald from the app grid: the compositor closes windows of apps
started over SSH.

Logs: the system journal needs root to read, so the player also writes
`~/.cache/net.mackechnie/skald/player.log` (song ids only, never URLs).

## Releases

The pipeline (`.gitlab-ci.yml`) builds on `main` and on `v*` tags, on a
protected project runner. To release:

1. Change `## X.Y.Z (unreleased)` in `CHANGELOG.md` to `## X.Y.Z` and
   commit.
2. Tag `vX.Y.Z` and push the tag.

The tag's pipeline uploads the RPM to the project's package registry, where
it stays, and creates a GitLab release with the changelog entry.
