# To do

## ~~Bad noises in the headphones when the flip opens or closes~~ (solved 2026-12-16)

Not Skald: a Callback setting plays a tone when the flip opens or closes,
and it sounds bad through headphones. Turned off on the phone.

## Headphone pop when playback starts or stops (phone bug, reported)

Any app: the stock Playback app pops too (tested 2026-12-16), so it is the
phone's audio output. Reported to Commodore as issue 3444216798.

Since gapless playback (native player, 2026-12-16) track changes no longer
pop: the output stays open from one track to the next. What's left is the
pop on play and pause. If Commodore doesn't fix it, a looping silent stream
for a minute or two after a pause would cover quick pause/resume.

## Later

- Offline downloads (cache albums for when the connection is bad). The
  native module is the natural place: download to the cache dir, play from file.
- Confirm the lock screen shows the track and its controls work (MPRIS).
- Check the keypad letter jump on the Artists page.
- RPM packaging, so it installs without the Developer-mode setup.
