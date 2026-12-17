// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../util.js" as Util

ListItem {
    id: item
    property var song
    // Album view: show track numbers and leave out the album name.
    property bool albumView: false
    property bool starred: !!song.starred
    readonly property bool isCurrent: Session.player.current !== null && Session.player.current.id === song.id

    contentHeight: Theme.itemSizeMedium

    Column {
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * Theme.horizontalPageMargin - duration.width - Theme.paddingMedium
        anchors.verticalCenter: parent.verticalCenter
        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            text: (item.albumView && song.track ? song.track + ". " : "") + song.title
            color: item.isCurrent || item.highlighted ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            text: item.albumView ? (song.artist || "") : (song.artist || "") + " · " + (song.album || "")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
        }
    }
    Label {
        id: duration
        anchors {
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        text: (item.starred ? "★ " : "") + Util.fmtTime((song.duration || 0) * 1000)
        font.pixelSize: Theme.fontSizeExtraSmall
        color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
    }

    menu: Component {
        ContextMenu {
            MenuItem {
                text: "Play next"
                onClicked: Session.player.playNext([song])
            }
            MenuItem {
                text: "Add to queue"
                onClicked: Session.player.enqueue([song])
            }
            MenuItem {
                visible: !item.albumView && !!song.albumId
                text: "Go to album"
                onClicked: pageStack.push(Qt.resolvedUrl("../pages/SongListPage.qml"),
                                          { kind: "album", itemId: song.albumId, title: song.album || "" })
            }
            MenuItem {
                text: item.starred ? "Unstar" : "Star"
                onClicked: {
                    Session.api.call(item.starred ? "unstar" : "star", { id: song.id }, null)
                    item.starred = !item.starred
                }
            }
        }
    }
}
