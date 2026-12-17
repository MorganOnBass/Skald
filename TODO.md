# To do

## Known issue: headphone pop when playback starts or stops

The Callback's headphone output pops whenever playback starts or stops, in
any app (the stock Playback app does it too), so it's the phone. Reported
to Commodore.

Track changes in Skald no longer pop: gapless playback keeps the output open
from one track to the next. What's left is the pop on play and pause. If
Commodore doesn't fix it, a looping silent stream for a minute or two after
a pause would cover a quick pause and resume.

## Not checked yet

- The lock screen shows the track, cover and controls (MPRIS), and they
  work, including with the flip closed.
- The keypad letter jump on the Artists page (2–9, press again for the next
  letter on the key).
- Headset buttons (play/pause, next) on a wired headset.

## Next

- **Keep the login in Sailfish Secrets** instead of dconf, so apps running
  outside the sandbox under the same user can't read the API key.
- **Report plays made offline** when the connection comes back (today a
  scrobble that fails is dropped).
- **Check free space before downloading** an album, and say so clearly
  when the card or phone is full.
- **Move downloads** between the phone and a memory card from Settings.
- **Seek within a track.** Not possible for transcoded streams without
  restarting them (timeOffset), but fine for originals and downloads.
- **Show the version** in Settings.

## Done in 0.1.0

Gapless playback, offline albums (phone or memory card, resumed after a
restart), Opus transcoding with separate Wi-Fi/mobile/download settings,
API-key sign-in, RPM packaging and releases.
