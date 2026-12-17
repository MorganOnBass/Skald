// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

CoverBackground {
    readonly property var song: Session.player.current

    Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        opacity: 0.35
        asynchronous: true
        sourceSize.width: width
        sourceSize.height: height
        source: song ? Session.cover(song.albumId, song.coverArt, 300) : ""
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.paddingLarge
        spacing: Theme.paddingSmall
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 3
            color: Theme.highlightColor
            text: song ? song.title : "Skald"
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeSmall
            text: song ? (song.artist || "") : ""
        }
    }

    CoverActionList {
        enabled: song !== null
        CoverAction {
            iconSource: Session.player.playing ? "image://theme/icon-cover-pause" : "image://theme/icon-cover-play"
            onTriggered: Session.player.toggle()
        }
        CoverAction {
            iconSource: "image://theme/icon-cover-next-song"
            onTriggered: Session.player.next()
        }
    }
}
