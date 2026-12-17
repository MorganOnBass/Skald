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

- With the flip closed: whether the outer screen shows what's playing
  (MPRIS metadata), and whether a wired headset's button pauses, resumes
  and skips. (The outer screen isn't touch-sensitive and only the volume
  keys are outside, so there are no on-screen controls to test.)
- The keypad letter jump on the Artists page (2–9, press again for the next
  letter on the key).

## Next

- **Sailfish Secrets** for the login, if Commodore ever ships it: the login
  file is private to Skald's sandbox, but apps running outside the sandbox
  as the same user could still read it.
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
