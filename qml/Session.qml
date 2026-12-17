pragma Singleton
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
        // Subsonic token auth: the password itself is never stored, only
        // md5(password + salt) and the salt.
        property string server: ""
        property string user: ""
        property string salt: ""
        property string token: ""
        property bool scrobble: true
        // Where downloads go: "" for the phone, or a memory card's mount point.
        property string downloadLocation: ""
    }

    readonly property bool configured: settings.server !== "" && settings.user !== ""
                                       && settings.token !== "" && settings.salt !== ""

    property OfflineStore offline: OfflineStore { location: session.settings.downloadLocation }
    property Api api: Api { settings: session.settings; offline: session.offline }
    property Player player: Player { api: session.api; settings: session.settings; offline: session.offline }

    // Keep the phone awake while albums download.
    property KeepAlive downloadKeepAlive: KeepAlive { enabled: session.offline.busy }

    // Cover art: the downloaded copy when there is one, else the server's.
    function cover(albumId, coverArt, size) {
        var local = albumId ? offline.coverUrl(albumId) : ""
        return local !== "" ? local : api.coverUrl(coverArt, size)
    }

    // Download a whole album. `album` is a getAlbum/getAlbumList2 album.
    function downloadAlbum(album) {
        api.call("getAlbum", { id: album.id }, function(err, r) {
            if (err)
                return
            var full = r.album
            var songs = full.song || []
            var urls = []
            for (var i = 0; i < songs.length; i++)
                urls.push(api.streamUrl(songs[i].id))
            var meta = {}
            for (var k in full) {
                if (k !== "song")
                    meta[k] = full[k]
            }
            offline.downloadAlbum(meta, songs, urls, api.coverUrl(full.coverArt, 600))
        })
    }
}
