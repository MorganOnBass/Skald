# Skald

A Navidrome / Subsonic music player for Sailfish OS, built for the
Commodore Callback 8020's keys: Up/Down move, Center plays or opens,
Left goes back, Right (Options) opens the menu. Pure QML, no compile step.

What it does: artists (keypad 2–9 jumps to a letter), recently added /
played, most played, random albums, starred albums and songs, playlists,
search, a random 100-song mix, a play queue, lock-screen and headset
controls (MPRIS), and play reporting (scrobbling) to the server. Songs
stream untouched (`format=raw`), so FLAC stays FLAC.

Skald stores a Subsonic token (md5 of password + salt) and the salt in
dconf under `/apps/skald`, never the password.

## Developing against a phone

Needs Developer mode on the phone and an SSH host `callback` (override with
`SKALD_HOST`).

One-time setup, as root on the phone (asks for the developer password):

    ssh -t callback 'devel-su install -d -o defaultuser -g defaultuser /usr/share/skald'
    tools/deploy.sh
    ssh -t callback 'devel-su sh -c "install -m 755 /usr/share/skald/skald /usr/bin/skald && cp /usr/share/skald/skald.desktop /usr/share/applications/"'

Repeat the last line whenever the launcher or `skald.desktop` changes;
`deploy.sh` warns you. Changes under `qml/` need no root.

Why it's like this:
- The .desktop file has to be a real file in `/usr/share/applications`:
  the sandbox service (sailjaild) ignores symlinks and
  `~/.local/share/applications`, and the app then silently fails to start
  ("Invalid application name").
- `/usr/bin/skald` is a tiny C launcher (`launcher/skald.c`, built in Docker
  by `tools/build-launcher.sh`) that sets `SOUP_FORCE_HTTP1=1` and calls
  `SailfishApp::main`. Over HTTP/2 the phone's GStreamer/libsoup3 never
  resumed a paused download, so long tracks stopped after ~80 s. Sailjail
  can't set environment variables and only lets the Exec binary into the
  sandbox, so `env` in Exec doesn't work.

Apps started from SSH get their window closed by the compositor, so start
Skald from the app grid. After the one-time setup nothing needs root:

    tools/deploy.sh     # copy qml/, the .desktop file and the icon to /usr/share/skald
    tools/login.sh      # sign in from the Mac (password never leaves the Mac)

Launched from the app grid it runs in Sailjail with the Audio and Internet
permissions.

Qt on Sailfish is 5.6, so JavaScript is ES5: `var`, `function`, no arrow
functions or template strings. Shared state lives in the `Session`
singleton (`qml/Session.qml`), because pages built by Silica's page stack
can't see ids in `skald.qml`. (It isn't called `Skald.qml` because macOS
can't tell that apart from `skald.qml`.)
