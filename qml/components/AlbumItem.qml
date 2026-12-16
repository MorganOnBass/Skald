import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

ListItem {
    id: item
    property var album
    property bool showArtist: true

    contentHeight: Theme.itemSizeLarge

    function withSongs(fn) {
        Session.api.songsFor("album", album.id, function(err, songs) {
            if (!err && songs && songs.length)
                fn(songs)
        })
    }

    Rectangle {
        id: artBox
        x: Theme.horizontalPageMargin
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.itemSizeMedium
        height: width
        color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
        Image {
            anchors.fill: parent
            sourceSize.width: width
            sourceSize.height: height
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            source: Session.api.coverUrl(album.coverArt, 150)
        }
    }
    Column {
        anchors {
            left: artBox.right
            leftMargin: Theme.paddingMedium
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            text: album.name
            color: item.highlighted ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            text: [item.showArtist ? album.artist : "", album.year ? "" + album.year : ""]
                  .filter(function(s) { return s }).join(" · ")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
        }
    }

    onClicked: pageStack.push(Qt.resolvedUrl("../pages/SongListPage.qml"),
                              { kind: "album", itemId: album.id, title: album.name })

    menu: Component {
        ContextMenu {
            MenuItem {
                text: "Play"
                onClicked: item.withSongs(function(songs) { Session.player.playQueue(songs, 0, false) })
            }
            MenuItem {
                text: "Shuffle"
                onClicked: item.withSongs(function(songs) { Session.player.playQueue(songs, 0, true) })
            }
            MenuItem {
                text: "Play next"
                onClicked: item.withSongs(function(songs) { Session.player.playNext(songs) })
            }
            MenuItem {
                text: "Add to queue"
                onClicked: item.withSongs(function(songs) { Session.player.enqueue(songs) })
            }
        }
    }
}
