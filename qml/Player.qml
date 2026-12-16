import QtQuick 2.6
import QtMultimedia 5.6
import Amber.Mpris 1.0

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
    readonly property int position: audio.position
    readonly property int duration: audio.duration > 0 ? audio.duration
                                                       : (current && current.duration ? current.duration * 1000 : 0)
    property string errorText: ""
    property bool _scrobbled: false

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

    function toggle() {
        if (!current)
            return
        if (playing)
            audio.pause()
        else
            audio.play()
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
        _scrobbled = false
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

    property Audio audio: Audio {
        autoLoad: true
        onStatusChanged: {
            if (status === Audio.EndOfMedia && player.hasNext)
                player.next()
        }
        onPositionChanged: {
            if (player._scrobbled || !player.current || duration <= 0)
                return
            // Last.fm's rule: half the track or four minutes, whichever is first.
            if (position > duration / 2 || position > 240000) {
                player._scrobbled = true
                if (player.settings.scrobble)
                    player.api.call("scrobble", { id: player.current.id, submission: true }, null)
            }
        }
        onError: {
            player.errorText = errorString
            console.warn("skald: playback error", error, errorString)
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
        onPlayRequested: player.audio.play()
        onPauseRequested: player.audio.pause()
        onPlayPauseRequested: player.toggle()
        onStopRequested: player.audio.pause()
        onNextRequested: player.next()
        onPreviousRequested: player.previous()
    }
}
