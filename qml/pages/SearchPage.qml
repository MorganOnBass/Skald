// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../util.js" as Util

Page {
    id: page
    property string query: ""
    property var songs: []
    property bool loading: false
    property string error: ""
    property bool _focused: false

    ListModel { id: results }

    function search() {
        var q = query.trim()
        results.clear()
        songs = []
        error = ""
        if (q.length < 2)
            return
        loading = true
        Session.api.call("search3", { query: q, artistCount: 5, albumCount: 10, songCount: 40 }, function(err, r) {
            loading = false
            if (q !== page.query.trim())
                return // a newer search is on its way
            if (err) {
                error = err
                return
            }
            var s = r.searchResult3 || {}
            var i, a
            var artists = s.artist || [], albums = s.album || []
            for (i = 0; i < artists.length; i++) {
                a = artists[i]
                results.append({ kind: "Artists", itemId: a.id, title: a.name,
                                 subtitle: Util.plural(a.albumCount || 0, "album", "albums"), songIndex: -1 })
            }
            for (i = 0; i < albums.length; i++) {
                a = albums[i]
                results.append({ kind: "Albums", itemId: a.id, title: a.name,
                                 subtitle: (a.artist || "") + (a.year ? " · " + a.year : ""), songIndex: -1 })
            }
            page.songs = s.song || []
            for (i = 0; i < page.songs.length; i++) {
                a = page.songs[i]
                results.append({ kind: "Songs", itemId: a.id, title: a.title,
                                 subtitle: (a.artist || "") + " · " + (a.album || ""), songIndex: i })
            }
        })
    }

    Timer {
        id: debounce
        interval: 600
        onTriggered: page.search()
    }

    onStatusChanged: {
        if (status === PageStatus.Active && !_focused && view.headerItem) {
            _focused = true
            view.headerItem.forceActiveFocus()
        }
    }

    SilicaListView {
        id: view
        anchors.fill: parent
        model: results

        header: SearchField {
            width: view.width
            placeholderText: "Artists, albums, songs"
            inputMethodHints: Qt.ImhNoAutoUppercase
            onTextChanged: {
                page.query = text
                debounce.restart()
            }
            EnterKey.iconSource: "image://theme/icon-m-search"
            EnterKey.onClicked: {
                debounce.stop()
                page.search()
                focus = false
            }
        }

        section.property: "kind"
        section.delegate: SectionHeader { text: section }

        delegate: ListItem {
            id: entry
            contentHeight: Theme.itemSizeMedium
            Column {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    width: parent.width
                    truncationMode: TruncationMode.Fade
                    text: model.title
                    color: entry.highlighted ? Theme.highlightColor : Theme.primaryColor
                }
                Label {
                    width: parent.width
                    truncationMode: TruncationMode.Fade
                    text: model.subtitle
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: entry.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                }
            }
            onClicked: {
                if (model.kind === "Artists") {
                    pageStack.push(Qt.resolvedUrl("AlbumListPage.qml"), { artistId: model.itemId, title: model.title })
                } else if (model.kind === "Albums") {
                    pageStack.push(Qt.resolvedUrl("SongListPage.qml"),
                                   { kind: "album", itemId: model.itemId, title: model.title })
                } else {
                    Session.player.playQueue(page.songs, model.songIndex, false)
                    pageStack.push(Qt.resolvedUrl("NowPlayingPage.qml"))
                }
            }
            menu: model.kind === "Songs" ? songMenu : null

            Component {
                id: songMenu
                ContextMenu {
                    MenuItem {
                        text: "Play next"
                        onClicked: Session.player.playNext([page.songs[model.songIndex]])
                    }
                    MenuItem {
                        text: "Add to queue"
                        onClicked: Session.player.enqueue([page.songs[model.songIndex]])
                    }
                }
            }
        }

        ViewPlaceholder {
            enabled: !page.loading && page.query.trim().length >= 2 && results.count === 0
            text: page.error !== "" ? page.error : "Nothing found"
        }
        VerticalScrollDecorator {}
    }

    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: page.loading
    }
}
