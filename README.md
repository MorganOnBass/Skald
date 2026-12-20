# Skald

A music player for **Sailfish OS** that plays from your own **Navidrome**
(or other Subsonic-compatible) server. It was written for the
**Commodore Callback 8020**, so everything works from the keys, but it
should run on any Sailfish OS 5 phone with a 64-bit ARM processor.

Skald isn't made by, or affiliated with, Commodore or Jolla.

## What it does

- **Browse your library**: artists (on the keypad, 2–9 jump to a letter the
  way old phones typed: press 7 once for P, twice for Q), recently added,
  recently played, most played, random albums, starred albums and songs,
  playlists, search, and a 100-song random mix.
- **Built for the keys**: Up/Down move, Center plays or opens, Left goes
  back, and Right (Options) opens the menu on every page. On Now Playing,
  Center plays and pauses and the navigation pad's left/right skip tracks.
- **Gapless playback**: live albums and continuous records play without
  gaps between tracks.
- **Offline albums**: download albums to the phone or a memory card and
  play them without a connection. Interrupted downloads carry on when
  Skald next starts.
- **Your choice of quality**: the original files (FLAC stays FLAC, for the
  Callback's DAC), or Opus at 96–192 kbps, set separately for Wi-Fi,
  mobile data and downloads. Opus keeps albums gapless.
- **Lock-screen and headset controls**, and **play reporting** to your
  server (play counts, recently played) if you want it.

## What you need

- A phone with **Sailfish OS 5.3 or newer** on 64-bit ARM (aarch64).
  Tested on the Commodore Callback 8020.
- A **Navidrome** server. Version **0.65 or newer** lets Skald sign in with
  an API key, which is the recommended way. Older Navidrome versions and
  other Subsonic servers work with a password instead.
- For Opus streaming or downloads, transcoding on the server. Navidrome does
  this out of the box when ffmpeg is installed.

## Install

1. Download the newest `skald-<version>-1.aarch64.rpm` from the
   [Releases page](https://github.com/MorganOnBass/Skald/releases).
2. Copy it to the phone: over USB (the Callback appears as a media device;
   on a Mac you'll need an MTP app such as OpenMTP or MacDroid), or on a
   memory card.
3. On the phone, allow apps from outside the store: **Settings → System →
   Untrusted software → Allow untrusted software**.
4. Open the file: **Settings → System → Storage → User data**, then
   **Options → File manager**, find the RPM and select it, and confirm the
   install.

Skald appears in the app grid. The first time it starts, Sailfish asks you
to allow its permissions: **Audio** and **Internet** to play music, and
**Removable media** so downloads can go on a memory card.

To update, install a newer RPM the same way. Your settings and downloads
stay.

## Sign in

1. In Navidrome's web page, open **Settings → Players & API keys →
   Create**, give it a name (say "Callback"), and **copy the key**. It's
   only shown until you save.
2. In Skald, open **Settings** (Options on the main page), enter your
   server address (for example `https://music.example.net`) and the key,
   and choose **Connect**.

A key is 26 characters, which is a lot of keypad typing. If you have
Developer mode and a computer, `tools/login.sh` in this repository writes it
to the phone over SSH instead.

No API keys on your server? Choose **Sign in with a password instead**.

## Privacy and security

- Skald only talks to **your server**. No analytics, no accounts, no third
  parties.
- **The login.** With an API key, Skald stores the key, never your password.
  You can revoke the key in Navidrome at any time. With the password
  fallback it stores the Subsonic token (an MD5 of the password and a random
  salt), not the password itself, but that token can be used to guess the
  password offline, so prefer API keys. Either way it's kept in Skald's own data
  folder (`~/.local/share/net.mackechnie/skald/login.json`), which the
  Sailfish sandbox shows to Skald alone: other apps can't read it or change
  it. Apps that run *outside* the sandbox under your user could still read
  it; Sailfish Secrets would close that gap, but the Callback doesn't ship
  it. (Skald 0.1.0 kept the login in the phone's shared settings store,
  dconf, which every app can read and write. Newer versions move it out on
  first start.)
- **Use HTTPS.** Skald warns you about plain `http://` addresses: they send
  your login and your music unencrypted.
- **Your server's logs.** Subsonic clients, Skald included, send the login
  in the address of every request, so a web server or reverse proxy that
  logs full addresses writes your key into its logs. If yours does, redact
  the `apiKey`, `t`, `s`, `p` and `jwt` query parameters. In Caddy:

  ```
  log {
      output file /var/log/caddy/music.access.log
      format filter {
          request>uri query {
              replace apiKey REDACTED
              replace t REDACTED
              replace s REDACTED
              replace p REDACTED
              replace jwt REDACTED
          }
          wrap json
      }
  }
  ```
- **Behind Cloudflare?** Its bot protection can block apps (Skald
  included) with a 403. Skald sends `User-Agent: Skald/<version>`, so a WAF
  custom rule can let it through to the API only: match
  `(http.host eq "music.example.net" and starts_with(http.request.uri.path, "/rest/") and starts_with(http.user_agent, "Skald/"))`,
  action **Skip**, skipping the managed rules, Super Bot Fight Mode, User
  Agent Blocking and Browser Integrity Check. Your server still checks the
  login on every request.
- Skald runs inside Sailfish's app sandbox (Sailjail) with only the
  permissions listed above.

## Known issues

- On the Callback, the headphone output pops when playback starts or stops,
  in every app. It's the phone; it's been reported to Commodore. Track
  changes in Skald don't pop, because gapless playback keeps the output
  open.

## Bugs and ideas

Open an issue on [GitHub](https://github.com/MorganOnBass/Skald/issues).
Say which phone and Sailfish OS version you have, which server (and
version), and what happened.

Development happens on [git.mackechnie.net](https://git.mackechnie.net/morgan/skald);
the GitHub repository is a mirror, and releases are built there and copied
to GitHub. Pull requests on GitHub are welcome; they're applied on the
main repository and come back through the mirror.

## Building from source

See [HACKING.md](HACKING.md).

## Licence

GPL-3.0-or-later. See [LICENSE](LICENSE).
