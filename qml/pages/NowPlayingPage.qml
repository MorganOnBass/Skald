// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../util.js" as Util

Page {
    id: page
    readonly property var song: Session.player.current
    readonly property var upNext: Session.player.hasNext ? Session.player.queue[Session.player.index + 1] : null

    // Center key plays and pauses; the navigation pad's left and right skip.
    SoftKeys.center: SoftKeyAction {
        text: Session.player.playing ? "Pause" : "Play"
        enabled: page.song !== null
        onTriggered: Session.player.toggle()
    }

    Keys.onPressed: {
        if (event.key === Qt.Key_Left) {
            Session.player.previous()
            event.accepted = true
        } else if (event.key === Qt.Key_Right) {
            Session.player.next()
            event.accepted = true
        }
    }

    Component.onCompleted: forceActiveFocus()

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: "Queue"
                enabled: Session.player.queue.length > 0
                onClicked: pageStack.push(Qt.resolvedUrl("QueuePage.qml"))
            }
            MenuItem {
                text: "Go to album"
                enabled: page.song !== null && !!page.song.albumId
                onClicked: pageStack.push(Qt.resolvedUrl("SongListPage.qml"),
                                          { kind: "album", itemId: page.song.albumId, title: page.song.album || "" })
            }
            MenuItem {
                text: "Previous track"
                enabled: page.song !== null
                onClicked: Session.player.previous()
            }
            MenuItem {
                text: "Next track"
                enabled: Session.player.hasNext
                onClicked: Session.player.next()
            }
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            Item { width: 1; height: Theme.paddingLarge }

            Rectangle {
                id: artBox
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(page.width - 2 * Theme.horizontalPageMargin, page.height * 0.42)
                height: width
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
                Image {
                    anchors.fill: parent
                    sourceSize.width: width
                    sourceSize.height: height
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    source: page.song ? Session.cover(page.song.albumId, page.song.coverArt, 600) : ""
                }
                BusyIndicator {
                    anchors.centerIn: parent
                    running: Session.player.buffering
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                font.pixelSize: Theme.fontSizeLarge
                color: Theme.highlightColor
                text: page.song ? page.song.title : "Nothing playing"
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignHCenter
                truncationMode: TruncationMode.Fade
                text: page.song ? (page.song.artist || "") : ""
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignHCenter
                truncationMode: TruncationMode.Fade
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                text: page.song ? (page.song.album || "") + (page.song.year ? " · " + page.song.year : "") : ""
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: Session.player.sourceLabel
            }

            // Progress. Not a Slider: left and right are for skipping.
            Item {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: Theme.paddingSmall
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Theme.rgba(Theme.primaryColor, 0.2)
                }
                Rectangle {
                    height: parent.height
                    radius: height / 2
                    width: Session.player.duration > 0
                           ? parent.width * Math.min(1, Session.player.position / Session.player.duration) : 0
                    color: Theme.highlightColor
                }
            }
            Item {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: elapsed.height
                Label {
                    id: elapsed
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    text: Util.fmtTime(Session.player.position)
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryHighlightColor
                    text: page.song ? (Session.player.index + 1) + " / " + Session.player.queue.length : ""
                }
                Label {
                    anchors.right: parent.right
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    text: Util.fmtTime(Session.player.duration)
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.errorColor
                text: Session.player.errorText
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: page.upNext !== null
                horizontalAlignment: Text.AlignHCenter
                truncationMode: TruncationMode.Fade
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: page.upNext ? "Next: " + page.upNext.title + " · " + (page.upNext.artist || "") : ""
            }
        }
    }
}
