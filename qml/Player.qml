// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Amber.Mpris 1.0
import Nemo.KeepAlive 1.2
import Nemo.Policy 1.0
import qml.native 1.0

// The play queue, the native gapless player, and the MPRIS service that gives
// the lock screen and headset buttons control.
QtObject {
    id: player
    property QtObject api
    property QtObject settings
    property QtObject offline
    // Streaming quality for tracks not downloaded: "raw" or "opus<kbps>".
    property string quality: "raw"

    property var queue: []
    property int index: -1
    readonly property var current: index >= 0 && index < queue.length ? queue[index] : null
    readonly property bool hasNext: index + 1 < queue.length
    readonly property bool playing: engine.playing
    readonly property bool buffering: current !== null && engine.loading
    // engine.position counts from where the current stream started; a
    // transcoded stream resumed mid-track starts at _offset.
    readonly property int position: engine.position + _offset
    // The server's length; GStreamer's own guess for streams can be far off.
    readonly property int duration: current && current.duration ? current.duration * 1000
                                                               : Math.max(0, engine.duration)
    property string errorText: ""

    // True from the moment a track is started until the user pauses or the
    // queue runs out: holds a keepalive (so the phone doesn't suspend with the
    // flip closed) and the audio playback resource.
    property bool active: false

    property bool _scrobbled: false
    property string _currentUrl: ""
    // Furthest point reached in the current track, to tell a track that
    // finished from a stream that dropped.
    property int _maxPosition: 0
    readonly property int _maxRetries: 5
    property int _retries: 0
    property bool _pausedByPolicy: false
    property int _offset: 0

    // What's playing, for Now Playing: "FLAC", "Opus 128 kbps", "Downloaded".
    readonly property string sourceLabel: {
        if (!current || _currentUrl === "")
            return ""
        if (_currentUrl.indexOf("file:") === 0)
            return "Downloaded" + (current.suffix ? " · " + current.suffix.toUpperCase() : "")
        var m = /maxBitRate=(\d+)/.exec(_currentUrl)
        if (_currentUrl.indexOf("format=opus") >= 0 && m)
            return "Opus " + m[1] + " kbps"
        return current.suffix ? current.suffix.toUpperCase() : ""
    }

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
        if (engine.source === _currentUrl && _currentUrl !== "" && !_ended) {
            active = true
            engine.resume()
        } else {
            _go(index)
        }
    }

    function pause() {
        active = false
        _pausedByPolicy = false
        engine.pause()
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
        if (position > 3000 || index <= 0) {
            // Transcoded streams can't seek: start the track over instead.
            if (_isStream(_currentUrl) && _currentUrl.indexOf("format=opus") >= 0)
                _go(index)
            else
                engine.seek(0)
        } else {
            _go(index - 1)
        }
    }

    property bool _ended: false

    function _go(i) {
        if (i < 0 || i >= queue.length)
            return
        index = i
        _retries = 0
        retryTimer.stop()
        _currentUrl = _urlFor(current)
        _trackStarted()
        active = true
        engine.play(_currentUrl, 0)
    }

    // The downloaded file when there is one, otherwise the stream.
    function _urlFor(song, offsetSec) {
        var local = offline ? offline.localUrl(song.id) : ""
        return local !== "" ? local : api.streamUrl(song.id, quality, offsetSec || 0)
    }

    function _isStream(url) {
        return url !== "" && url.indexOf("file:") !== 0
    }

    // Bookkeeping for a track that has just become current.
    function _trackStarted() {
        _offset = 0
        _scrobbled = false
        _ended = false
        _maxPosition = 0
        errorText = ""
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
        // Never the server URL: it carries the API key, and MPRIS metadata is
        // readable by anything on the session bus. A file on the phone only.
        var local = offline ? offline.coverUrl(s.albumId) : ""
        if (local === "" && s.coverArt)
            local = covers.fetch(s.coverArt, api.coverUrl(s.coverArt, 300))
        mpris.metaData.artUrl = local
    }

    // True when the current track stopped well short of its real length.
    function _cutShort() {
        return current !== null && current.duration > 0
                && current.duration * 1000 - _maxPosition > 10000
    }

    function _reconnect(why) {
        _retries++
        console.warn("skald: " + why + " at " + _maxPosition + " ms, reconnecting (" + _retries + ")")
        retryTimer.restart()
    }

    property Timer retryTimer: Timer {
        // A short pause, so a dead network isn't hammered.
        interval: 1500 * player._retries
        onTriggered: {
            if (!player.current)
                return
            player.errorText = ""
            player.active = true
            if (player._isStream(player._currentUrl) && player._currentUrl.indexOf("format=opus") >= 0) {
                // A transcoded stream has no byte ranges: ask the server to
                // start the transcode where we stopped.
                var sec = Math.floor(player._maxPosition / 1000)
                player._currentUrl = player._urlFor(player.current, sec)
                player._offset = sec * 1000
                player.engine.play(player._currentUrl, 0)
            } else {
                player._offset = 0
                player.engine.play(player._currentUrl, player._maxPosition)
            }
        }
    }

    property GaplessPlayer engine: GaplessPlayer {
        // What playbin moves on to, without a gap, when this track runs out.
        // (offline.revision: re-evaluate when a download completes.)
        nextSource: player.active && player.hasNext && player.retryTimer.running === false
                    && player.offline.revision >= 0
                    ? player._urlFor(player.queue[player.index + 1]) : ""

        onTrackStarted: {
            if (url === player._currentUrl)
                return
            // playbin has moved on to nextSource by itself.
            if (player._cutShort() && player._retries < player._maxRetries) {
                // It moved on because the stream dropped, not because the
                // track finished: go back to where it stopped.
                player._reconnect("stream ended early")
                return
            }
            player.index = player.index + 1
            player._currentUrl = url
            player._retries = 0
            player._trackStarted()
        }

        onEndOfStream: {
            if (player._cutShort() && player._retries < player._maxRetries) {
                player._reconnect("stream ended early")
            } else if (player.hasNext) {
                // nextSource wasn't ready in time (queue changed late, say).
                player.next()
            } else {
                player._ended = true
                player.active = false
            }
        }

        onErrorOccurred: {
            console.warn("skald: playback error", message)
            if (player._retries < player._maxRetries) {
                player._reconnect("playback error")
                return
            }
            player.errorText = message
            player.active = false
        }

        onPositionChanged: {
            var position = player.position
            if (position > player._maxPosition)
                player._maxPosition = position
            if (player._scrobbled || !player.current || player.duration <= 0)
                return
            // Last.fm's rule: half the track or four minutes, whichever is first.
            if (position > player.duration / 2 || position > 240000) {
                player._scrobbled = true
                if (player.settings.scrobble)
                    player.api.call("scrobble", { id: player.current.id, submission: true }, null)
            }
        }
    }

    property CoverCache covers: CoverCache {
        onReady: {
            if (player.current && player.current.coverArt === key)
                player.mpris.metaData.artUrl = fileUrl
        }
    }

    property KeepAlive keepAlive: KeepAlive { enabled: player.active }

    // The audio policy's go-ahead to play. Calls and alarms take it away.
    property Permissions audioPermission: Permissions {
        enabled: player.active || player._pausedByPolicy
        autoRelease: true
        applicationClass: "player"
        Resource {
            type: Resource.AudioPlayback
            optional: false
        }
        onLost: {
            if (player.playing) {
                player._pausedByPolicy = true
                player.engine.pause()
            }
        }
        onGranted: {
            if (player._pausedByPolicy) {
                player._pausedByPolicy = false
                player.engine.resume()
            }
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
