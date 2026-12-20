# Changelog

## 0.1.2 (2026-12-19)

- Skald identifies itself as `Skald/<version>` on every request (API,
  cover art, downloads and streams) instead of Qt's bare `Mozilla/5.0`.
  Cloudflare's bot protection blocked the old user agent, so servers behind
  Cloudflare failed with 403 away from home. If your server is behind
  Cloudflare, see the README for a rule that lets Skald through.

## 0.1.1 (2026-12-16)

- **Security:** the login (server address, API key, username) moves out of
  the phone's shared settings store (dconf), which every app on the phone
  can read and change, into a file that only Skald's sandbox can see.
  Existing logins move automatically on first start. If you used 0.1.0
  with an API key, consider creating a new key in Navidrome and revoking
  the old one.

## 0.1.0 (2026-12-16)

First public version.

- Browse a Navidrome / Subsonic library: artists (keypad 2–9 jumps to a
  letter), recently added, recently played, most played, random albums,
  starred albums and songs, playlists, search, and a 100-song random mix.
- Built for the Commodore Callback 8020's keys: Up/Down, Center, Left
  (back) and Right (Options) work on every page.
- Gapless playback through a small native GStreamer player; a stream that
  drops mid-track picks up where it stopped.
- Lock-screen and headset controls (MPRIS), play reporting (scrobbling).
- Offline album downloads, to the phone or a memory card, resumed after a
  restart.
- Streaming and download quality: the original file, or Opus at 96–192
  kbps (separate settings for Wi-Fi, mobile data and downloads).
- Sign in with an OpenSubsonic API key (Navidrome 0.65+), with a password
  fallback for other servers.
