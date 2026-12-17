import QtQuick 2.6
import QtMultimedia 5.6
import Amber.Mpris 1.0
import Nemo.KeepAlive 1.2

// The play queue, the audio element and the MPRIS service that gives the
// lock screen and headset buttons control.
QtObject {
    id: player
    property QtObject api
    property QtObject settings

    property var queue: []
    property int index: -1
    readonly property var current: index >= 0 && index < queue.length ? queue[index] : null
    readonly property bool hasNext: index + 1 < queue.length
    readonly property bool playing: audio.playbackState === Audio.PlayingState
    readonly property bool buffering: current !== null
                                      && (audio.status === Audio.Loading || audio.status === Audio.Buffering
                                          || audio.status === Audio.Stalled)
    // While resuming, show where we're resuming to rather than 0.
    readonly property int position: _resumeAt >= 0 ? _resumeAt : audio.position
    // The server's length, not GStreamer's: streaming, it guessed a 588 s
    // track was ~150 s long.
    readonly property int duration: current && current.duration ? current.duration * 1000
                                                               : Math.max(0, audio.duration)
    property string errorText: ""
    property bool _scrobbled: false

    // Stream recovery: if a track "ends" or errors well before its real
    // length, the connection dropped. Reconnect and seek back (Navidrome
    // serves byte ranges), a few times, before giving up on the track.
    readonly property int _maxRetries: 5
    property int _retries: 0
    property int _resumeAt: -1
    property int _lastPosition: 0

    // True from the moment a track is started until the user pauses or the
    // queue runs out. Holds a keepalive so the phone doesn't suspend, flip
    // closed and screen off, in the gap between two tracks (or mid-reconnect).
    property bool active: false

    property KeepAlive keepAlive: KeepAlive { enabled: player.active }

    function playQueue(songs, start, shuffle) {
        var list = songs.slice(0)
        if (shuffle) {
            for (var i = list.length - 1; i > 0; i--) {
                var j = Math.floor(Math.random() * (i + 1))
                var t = list[i]; list[i] = list[j]; list[j] = t
            }
            start = 0
        }
        queue = list
        _go(start || 0)
    }

    function playNext(songs) {
        if (index < 0) {
            playQueue(songs, 0, false)
            return
        }
        var q = queue.slice(0)
        Array.prototype.splice.apply(q, [index + 1, 0].concat(songs))
        queue = q
    }

    function enqueue(songs) {
        if (index < 0) {
            playQueue(songs, 0, false)
            return
        }
        queue = queue.concat(songs)
    }

    function removeAt(i) {
        if (i === index)
            return
        var q = queue.slice(0)
        q.splice(i, 1)
        var newIndex = i < index ? index - 1 : index
        queue = q
        index = newIndex
    }

    function jump(i) { _go(i) }

    function play() {
        if (!current)
            return
        active = true
        audio.play()
    }

    function pause() {
        active = false
        audio.pause()
    }

    function toggle() {
        if (playing)
            pause()
        else
            play()
    }

    function next() {
        if (hasNext)
            _go(index + 1)
    }

    // Like every CD player: early in a track goes back a track, later restarts it.
    function previous() {
        if (!current)
            return
        if (audio.position > 3000 || index <= 0)
            audio.seek(0)
        else
            _go(index - 1)
    }

    function _go(i) {
        if (i < 0 || i >= queue.length)
            return
        index = i
        active = true
        _scrobbled = false
        _retries = 0
        _resumeAt = -1
        _lastPosition = 0
        retryTimer.stop()
        errorText = ""
        audio.source = api.streamUrl(current.id)
        audio.play()
        _updateMeta()
        if (settings.scrobble)
            api.call("scrobble", { id: current.id, submission: false }, null)
    }

    function _updateMeta() {
        var s = current
        mpris.metaData.title = s.title
        mpris.metaData.contributingArtist = s.artist || ""
        mpris.metaData.albumTitle = s.album || ""
        mpris.metaData.duration = (s.duration || 0) * 1000
        mpris.metaData.artUrl = api.coverUrl(s.coverArt, 300)
    }

    // True when the stream stopped well short of the track's real length.
    function _cutShort() {
        return current !== null && current.duration > 0
                && current.duration * 1000 - _lastPosition > 10000
    }

    function _streamEnded() {
        if (_cutShort() && _retries < _maxRetries) {
            _reconnect("stream ended early")
            return
        }
        if (hasNext) {
            // Not from inside the Audio element's own status change: start the
            // next track on the next turn of the event loop.
            advanceTimer.restart()
        } else {
            active = false
        }
    }

    property Timer advanceTimer: Timer {
        interval: 0
        onTriggered: player.next()
    }

    function _reconnect(why) {
        _retries++
        _resumeAt = _lastPosition
        console.warn("skald: " + why + " at " + _lastPosition + " ms, reconnecting (" + _retries + ")")
        retryTimer.restart()
    }

    function _tryResume() {
        if (_resumeAt >= 0 && audio.seekable
                && (audio.status === Audio.Buffered || audio.status === Audio.Buffering
                    || audio.status === Audio.Loaded)) {
            audio.seek(_resumeAt)
            _resumeAt = -1
        }
    }

    property Timer retryTimer: Timer {
        // A short pause, so a dead network isn't hammered.
        interval: 1500 * player._retries
        onTriggered: {
            if (!player.current)
                return
            player.errorText = ""
            player.audio.source = ""
            player.audio.source = player.api.streamUrl(player.current.id)
            player.audio.play()
        }
    }

    property Audio audio: Audio {
        autoLoad: true
        onStatusChanged: {
            if (status === Audio.EndOfMedia)
                player._streamEnded()
            else
                player._tryResume()
        }
        onSeekableChanged: player._tryResume()
        onPositionChanged: {
            if (player._resumeAt >= 0 || position <= 0)
                return
            player._lastPosition = position
            if (player._scrobbled || !player.current || player.duration <= 0)
                return
            // Last.fm's rule: half the track or four minutes, whichever is first.
            if (position > player.duration / 2 || position > 240000) {
                player._scrobbled = true
                if (player.settings.scrobble)
                    player.api.call("scrobble", { id: player.current.id, submission: true }, null)
            }
        }
        onError: {
            console.warn("skald: playback error", error, errorString)
            if ((error === Audio.NetworkError || error === Audio.ResourceError)
                    && player._retries < player._maxRetries) {
                player._reconnect("playback error")
                return
            }
            player.errorText = errorString
            player.active = false
        }
    }

    property MprisPlayer mpris: MprisPlayer {
        serviceName: "skald"
        identity: "Skald"
        desktopEntry: "skald"
        canControl: true
        canPlay: player.current !== null
        canPause: player.current !== null
        canGoNext: player.hasNext
        canGoPrevious: player.current !== null
        canSeek: false
        playbackStatus: player.playing ? Mpris.Playing : (player.current !== null ? Mpris.Paused : Mpris.Stopped)
        onPlayRequested: player.play()
        onPauseRequested: player.pause()
        onPlayPauseRequested: player.toggle()
        onStopRequested: player.pause()
        onNextRequested: player.next()
        onPreviousRequested: player.previous()
    }
}
