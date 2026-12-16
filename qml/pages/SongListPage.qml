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
                if (page.kind === "album" && page.meta)
                    return (page.meta.artist || "") + (page.meta.year ? " · " + page.meta.year : "")
                return page.loading ? "" : Util.plural(page.songs.length, "song", "songs")
            }
        }

        PullDownMenu {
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
