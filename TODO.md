# To do

## Bad noises in the headphones when the flip opens or closes (reported 2026-12-16)

Heard while streaming FLAC over the headphone jack, each time the phone
was opened or closed.

First split it: phone or Skald?
- Play a local file in the stock Playback app and open and close the flip.
  Same noise there: it's the phone (audio routing or power-state change in
  the platform), so report it to Commodore.
- Only in Skald: suspects are a buffer underrun when the display turns on or
  off (the CPU slows down, the UI starts or stops rendering), or the cover
  and window changing state. Try with the Now Playing page closed and the
  cover not showing, and look at `audio` status changes around the flip
  (Buffering/Stalled) in the log.

Describe the noise when retesting: click/pop, crackle, a stutter in the
music, or a burst of static?

## Later

- Offline downloads (cache albums for when the connection is bad).
- Confirm the lock screen shows the track and its controls work (MPRIS).
- Check the keypad letter jump on the Artists page.
- RPM packaging, so it installs without the Developer-mode setup.
