// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../util.js" as Util

Page {
    id: page
    property var playlists: []
    property bool loading: true
    property string error: ""

    function load() {
        loading = true
        error = ""
        Session.api.call("getPlaylists", {}, function(err, r) {
            loading = false
            if (err)
                error = err
            else
                playlists = r.playlists.playlist || []
        })
    }

    Component.onCompleted: load()

    SilicaListView {
        anchors.fill: parent
        model: page.playlists
        header: PageHeader { title: "Playlists" }

        PullDownMenu {
            MenuItem {
                text: "Refresh"
                onClicked: page.load()
            }
        }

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
                    text: modelData.name
                    color: entry.highlighted ? Theme.highlightColor : Theme.primaryColor
                }
                Label {
                    width: parent.width
                    truncationMode: TruncationMode.Fade
                    text: Util.plural(modelData.songCount || 0, "song", "songs")
                          + " · " + Util.fmtTime((modelData.duration || 0) * 1000)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: entry.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                }
            }
            onClicked: pageStack.push(Qt.resolvedUrl("SongListPage.qml"),
                                      { kind: "playlist", itemId: modelData.id, title: modelData.name })
        }

        ViewPlaceholder {
            enabled: !page.loading && (page.error !== "" || page.playlists.length === 0)
            text: page.error !== "" ? page.error : "No playlists"
        }
        VerticalScrollDecorator {}
    }

    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: page.loading
    }
}
