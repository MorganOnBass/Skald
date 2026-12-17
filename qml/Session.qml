pragma Singleton
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Nemo.Configuration 1.0
import Nemo.KeepAlive 1.2
import qml.native 1.0

// Everything the pages share: settings, the Subsonic API, downloads and the
// player. Pages are created by Silica's page stack and can't see the window's
// ids, so they reach these through `import ".."` and `Session.<thing>`.
// (Not named Skald.qml: macOS can't tell it apart from skald.qml.)
QtObject {
    id: session

    property ConfigurationGroup settings: ConfigurationGroup {
        path: "/apps/skald"
        property string server: ""
        // Preferred: an OpenSubsonic API key (revocable, not derived from
        // the password).
        property string apiKey: ""
        // Display name; from tokenInfo when signed in with a key.
        property string user: ""
        // Fallback for servers without API keys: Subsonic token auth. The
        // password itself is never stored, only md5(password + salt) and salt.
        property string salt: ""
        property string token: ""
        property bool scrobble: true
        // Where downloads go: "" for the phone, or a memory card's mount point.
        property string downloadLocation: ""
        // "raw" or "opus<kbps>" (see Api.streamUrl).
        property string streamQualityWifi: "raw"
        property string streamQualityMobile: "opus160"
        property string downloadQuality: "raw"
    }

    readonly property bool configured: settings.server !== ""
                                       && (settings.apiKey !== ""
                                           || (settings.user !== "" && settings.token !== "" && settings.salt !== ""))

    property OfflineStore offline: OfflineStore { location: session.settings.downloadLocation }
    property Api api: Api { settings: session.settings; offline: session.offline }
    // Mobile quality only when the phone is really routing over cellular;
    // Wi-Fi, ethernet, unknown or offline all count as "not mobile".
    property NetworkInfo network: NetworkInfo {}
    readonly property bool onWifi: network.route !== "cellular"
    readonly property string streamQuality: onWifi ? settings.streamQualityWifi : settings.streamQualityMobile

    property Player player: Player {
        api: session.api
        settings: session.settings
        offline: session.offline
        quality: session.streamQuality
    }

    // Keep the phone awake while albums download.
    property KeepAlive downloadKeepAlive: KeepAlive { enabled: session.offline.busy }

    // Cover art: the downloaded copy when there is one, else the server's.
    function cover(albumId, coverArt, size) {
        var local = albumId ? offline.coverUrl(albumId) : ""
        return local !== "" ? local : api.coverUrl(coverArt, size)
    }

    // Pick up downloads that were unfinished when Skald last stopped, once
    // there's a login and a network. The store keeps only album ids; the
    // stream URLs (which carry the login token) are rebuilt here.
    function resumeDownloads() {
        if (!configured || network.route === "" || !offline.available)
            return
        // Copy first. A C++ list property read from QML is a live view that
        // is re-read on every access, and each album queued below drops out
        // of `resumable`, so walking it directly skips every other album.
        var live = offline.resumable
        var ids = []
        for (var n = 0; n < live.length; n++)
            ids.push(live[n])
        for (var i = 0; i < ids.length; i++) {
            var stored = offline.album(ids[i])
            var songs = stored.song || []
            var quality = stored.skaldQuality || "raw"
            var urls = []
            for (var j = 0; j < songs.length; j++)
                urls.push(api.streamUrl(songs[j].id, quality))
            var meta = {}
            for (var k in stored) {
                if (k !== "song")
                    meta[k] = stored[k]
            }
            console.log("skald: resuming download of", stored.name)
            offline.downloadAlbum(meta, songs, urls, api.coverUrl(stored.coverArt, 600))
        }
    }

    property Timer resumeTimer: Timer {
        // Shortly after start, and again whenever the network or the card
        // comes back.
        interval: 3000
        running: true
        onTriggered: session.resumeDownloads()
    }
    property Connections resumeOnChange: Connections {
        target: session.network
        onRouteChanged: session.resumeTimer.restart()
    }
    property Connections resumeOnCard: Connections {
        target: session.offline
        onLocationChanged: session.resumeTimer.restart()
    }

    // Download a whole album. `album` is a getAlbum/getAlbumList2 album.
    function downloadAlbum(album) {
        api.call("getAlbum", { id: album.id }, function(err, r) {
            if (err)
                return
            var full = r.album
            var quality = settings.downloadQuality
            var songs = []
            var urls = []
            var serverSongs = full.song || []
            for (var i = 0; i < serverSongs.length; i++) {
                var s = serverSongs[i]
                if (quality !== "raw") {
                    // Saved as Ogg Opus: record that, so the file gets .opus.
                    var t = {}
                    for (var key in s)
                        t[key] = s[key]
                    t.suffix = "opus"
                    t.contentType = "audio/ogg"
                    t.bitRate = parseInt(quality.replace("opus", ""), 10)
                    delete t.size
                    s = t
                }
                songs.push(s)
                urls.push(api.streamUrl(s.id, quality))
            }
            var meta = {}
            for (var k in full) {
                if (k !== "song")
                    meta[k] = full[k]
            }
            // Remembered so an interrupted download resumes at the same quality.
            meta.skaldQuality = quality
            offline.downloadAlbum(meta, songs, urls, api.coverUrl(full.coverArt, 600))
        })
    }
}
