# To do

## ~~Bad noises in the headphones when the flip opens or closes~~ (solved 2026-12-16)

Not Skald: a Callback setting plays a tone when the flip opens or closes,
and it sounds bad through headphones. Turned off on the phone.

## Headphone pop when playback starts or stops (phone bug, reported)

Any app: the stock Playback app pops too (tested 2026-12-16), so it is the
phone's audio output, not Skald. Skald pops at every track change because
each track is a new stream. Reported to Commodore as issue 3444216798.

If Commodore doesn't fix it: keep a looping silent stream playing while
Skald is active (and for a minute or two after a pause) so the output never
goes idle between tracks. Parked until we hear back.

## Later

- Offline downloads (cache albums for when the connection is bad).
- Confirm the lock screen shows the track and its controls work (MPRIS).
- Check the keypad letter jump on the Artists page.
- RPM packaging, so it installs without the Developer-mode setup.
