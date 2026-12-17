// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../components"
import "../util.js" as Util

// An album, a playlist, or the starred songs.
Page {
    id: page
    property string kind: "album"
    property string itemId: ""
    property string title
    property var songs: []
    property var meta: null
    property bool loading: true
    property string error: ""
    // (revision and busy: re-read when downloads progress.)
    readonly property string offlineState: kind === "album" && Session.offline.revision >= 0
                                           && Session.offline.busy !== undefined
                                           ? Session.offline.albumState(itemId) : ""

    function load() {
        loading = true
        error = ""
        Session.api.songsFor(kind, itemId, function(err, list, m) {
            loading = false
            if (err) {
                error = err
                return
            }
            songs = list || []
            meta = m
        })
    }

    function play(start, shuffle) {
        Session.player.playQueue(songs, start, shuffle)
        pageStack.push(Qt.resolvedUrl("NowPlayingPage.qml"))
    }

    Component.onCompleted: load()

    SilicaListView {
        id: view
        anchors.fill: parent
        model: page.songs

        header: PageHeader {
            title: page.title
            description: {
                if (page.kind === "album" && page.meta) {
                    var d = (page.meta.artist || "") + (page.meta.year ? " · " + page.meta.year : "")
                    var states = { done: "Downloaded", partial: "Partly downloaded",
                                   queued: "Download queued", downloading: "Downloading…" }
                    return states[page.offlineState] ? d + " · " + states[page.offlineState] : d
                }
                return page.loading ? "" : Util.plural(page.songs.length, "song", "songs")
            }
        }

        PullDownMenu {
            MenuItem {
                visible: page.kind === "album" && page.offlineState !== ""
                text: "Remove download"
                onClicked: Session.offline.removeAlbum(page.itemId)
            }
            MenuItem {
                visible: page.kind === "album" && page.meta !== null
                         && (page.offlineState === "" || page.offlineState === "partial")
                text: page.offlineState === "partial" ? "Finish download" : "Download album"
                onClicked: Session.downloadAlbum(page.meta)
            }
            MenuItem {
                text: "Add all to queue"
                enabled: page.songs.length > 0
                onClicked: Session.player.enqueue(page.songs)
            }
            MenuItem {
                text: "Shuffle"
                enabled: page.songs.length > 0
                onClicked: page.play(0, true)
            }
            MenuItem {
                text: "Play all"
                enabled: page.songs.length > 0
                onClicked: page.play(0, false)
            }
        }

        delegate: SongItem {
            song: modelData
            albumView: page.kind === "album"
            onClicked: page.play(index, false)
        }

        ViewPlaceholder {
            enabled: !page.loading && (page.error !== "" || page.songs.length === 0)
            text: page.error !== "" ? page.error : "No songs"
        }
        VerticalScrollDecorator {}
    }

    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: page.loading
    }
}
