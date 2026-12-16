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

    ssh -t callback 'devel-su sh -c "install -d -o defaultuser -g defaultuser /usr/share/skald && ln -sf /usr/share/skald/skald.desktop /usr/share/applications/skald.desktop"'

After that nothing needs root:

    tools/deploy.sh     # copy qml/, the .desktop file and the icon to /usr/share/skald
    tools/run.sh        # restart the app outside the sandbox and show its log
    tools/run.sh log    # show the log again
    tools/login.sh      # sign in from the Mac (password never leaves the Mac)

Launched from the app grid it runs in Sailjail with the Audio and Internet
permissions.

Qt on Sailfish is 5.6, so JavaScript is ES5: `var`, `function`, no arrow
functions or template strings. Shared state lives in the `Session`
singleton (`qml/Session.qml`), because pages built by Silica's page stack
can't see ids in `skald.qml`. (It isn't called `Skald.qml` because macOS
can't tell that apart from `skald.qml`.)
