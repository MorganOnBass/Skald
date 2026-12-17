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
        // The login lives in LoginStore (see below), not here: every
        // sandboxed app can read and write dconf.
        property bool scrobble: true
        // Where downloads go: "" for the phone, or a memory card's mount point.
        property string downloadLocation: ""
        // "raw" or "opus<kbps>" (see Api.streamUrl).
        property string streamQualityWifi: "raw"
        property string streamQualityMobile: "opus160"
        property string downloadQuality: "raw"
    }

    // Server, API key, username; or for servers without API keys the
    // Subsonic token (md5 of password + salt) and salt, never the password.
    property LoginStore login: LoginStore {}

    // Versions up to 0.1.0 kept the login in dconf. Move it into LoginStore
    // once, then wipe it from dconf.
    property ConfigurationGroup legacyLogin: ConfigurationGroup {
        path: "/apps/skald"
        property string server: ""
        property string apiKey: ""
        property string user: ""
        property string token: ""
        property string salt: ""
    }
    Component.onCompleted: {
        var old = legacyLogin
        if (old.server === "" && old.apiKey === "" && old.token === "")
            return
        if (login.server === "")
            login.update({ server: old.server, apiKey: old.apiKey, user: old.user,
                           token: old.token, salt: old.salt })
        old.server = ""; old.apiKey = ""; old.user = ""; old.token = ""; old.salt = ""
        console.log("skald: moved the login out of dconf")
    }

    readonly property bool configured: login.server !== ""
                                       && (login.apiKey !== ""
                                           || (login.user !== "" && login.token !== "" && login.salt !== ""))

    property OfflineStore offline: OfflineStore { location: session.settings.downloadLocation }
    property Api api: Api { login: session.login; offline: session.offline }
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
        // One call: the store fills the song ids into these templates itself,
        // so a large queue doesn't mean one round trip (and one UI refresh)
        // per album.
        var qualities = ["raw", "opus192", "opus160", "opus128", "opus96"]
        var templates = {}
        for (var i = 0; i < qualities.length; i++)
            templates[qualities[i]] = api.streamUrl("__SONGID__", qualities[i])
        offline.resume(templates, api.coverUrl("__COVERART__", 600))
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
