// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

Page {
    id: page
    property bool _askedForLogin: false
    property bool mixLoading: false
    property string mixError: ""

    onStatusChanged: {
        if (status === PageStatus.Active && !Session.configured && !_askedForLogin) {
            _askedForLogin = true
            pageStack.push(Qt.resolvedUrl("SettingsPage.qml"))
        }
    }

    readonly property var entries: [
        { key: "nowplaying", title: "Now playing" },
        { key: "search", title: "Search" },
        { key: "downloaded", title: "Downloaded" },
        { key: "mix", title: "Random mix" },
        { key: "artists", title: "Artists" },
        { key: "newest", title: "Recently added" },
        { key: "recent", title: "Recently played" },
        { key: "frequent", title: "Most played" },
        { key: "random", title: "Random albums" },
        { key: "starredAlbums", title: "Starred albums" },
        { key: "starredSongs", title: "Starred songs" },
        { key: "playlists", title: "Playlists" }
    ]

    function size(bytes) {
        if (bytes >= 1073741824)
            return (bytes / 1073741824).toFixed(1) + " GB"
        return Math.round(bytes / 1048576) + " MB"
    }

    function open(key, title) {
        switch (key) {
        case "nowplaying":
            pageStack.push(Qt.resolvedUrl("NowPlayingPage.qml"))
            break
        case "search":
            pageStack.push(Qt.resolvedUrl("SearchPage.qml"))
            break
        case "mix":
            mixLoading = true
            mixError = ""
            Session.api.songsFor("random", "", function(err, songs) {
                mixLoading = false
                if (err) {
                    mixError = err
                    return
                }
                Session.player.playQueue(songs, 0, false)
                pageStack.push(Qt.resolvedUrl("NowPlayingPage.qml"))
            })
            break
        case "artists":
            pageStack.push(Qt.resolvedUrl("ArtistsPage.qml"))
            break
        case "downloaded":
            pageStack.push(Qt.resolvedUrl("AlbumListPage.qml"), { title: title, listType: "downloaded" })
            break
        case "starredAlbums":
            pageStack.push(Qt.resolvedUrl("AlbumListPage.qml"), { title: title, listType: "starred" })
            break
        case "starredSongs":
            pageStack.push(Qt.resolvedUrl("SongListPage.qml"), { title: title, kind: "starred" })
            break
        case "playlists":
            pageStack.push(Qt.resolvedUrl("PlaylistsPage.qml"))
            break
        default:
            pageStack.push(Qt.resolvedUrl("AlbumListPage.qml"), { title: title, listType: key })
        }
    }

    SilicaListView {
        id: view
        anchors.fill: parent
        model: page.entries

        header: PageHeader {
            title: "Skald"
            description: Session.configured
                         ? Session.settings.user + " @ " + Session.settings.server.replace(/^https?:\/\//, "")
                         : "Not connected"
        }

        PullDownMenu {
            MenuItem {
                text: "Settings"
                onClicked: pageStack.push(Qt.resolvedUrl("SettingsPage.qml"))
            }
        }

        delegate: ListItem {
            id: entry
            readonly property bool isNowPlaying: modelData.key === "nowplaying"
            contentHeight: isNowPlaying ? Theme.itemSizeMedium : Theme.itemSizeSmall
            // Downloaded albums play without a server or a login.
            enabled: modelData.key === "downloaded"
                     || (Session.configured && (!isNowPlaying || Session.player.current !== null))
            opacity: enabled ? 1.0 : Theme.opacityLow

            Column {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    width: parent.width
                    truncationMode: TruncationMode.Fade
                    text: modelData.title
                    color: entry.highlighted ? Theme.highlightColor : Theme.primaryColor
                }
                Label {
                    visible: text !== ""
                    width: parent.width
                    truncationMode: TruncationMode.Fade
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: entry.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                    text: {
                        if (entry.isNowPlaying) {
                            var s = Session.player.current
                            return s ? (Session.player.playing ? "▶ " : "❚❚ ") + s.title + " · " + (s.artist || "")
                                     : "Nothing yet"
                        }
                        if (modelData.key === "mix")
                            return page.mixLoading ? "Picking 100 songs…" : page.mixError
                        if (modelData.key === "downloaded") {
                            var o = Session.offline
                            if (o.busy)
                                return "Downloading " + o.currentTitle + " · " + Math.round(o.currentProgress * 100)
                                       + "% · " + o.pendingSongs + " left"
                            if (o.lastError !== "")
                                return "Failed: " + o.lastError
                            return o.albums.length > 0 ? o.albums.length + " albums · " + page.size(o.bytesUsed) : ""
                        }
                        return ""
                    }
                }
            }
            onClicked: page.open(modelData.key, modelData.title)
        }

        VerticalScrollDecorator {}
    }
}
