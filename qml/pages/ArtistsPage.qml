// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../util.js" as Util

// All artists, by letter. On the keypad, 2–9 jump to a letter the way
// old phones typed: press 7 once for P, twice for Q, and so on.
Page {
    id: page
    property bool loading: true
    property string error: ""
    property string _lastKey: ""
    property int _presses: 0
    property string jumpLetter: ""

    ListModel { id: artists }

    function load() {
        loading = true
        error = ""
        artists.clear()
        Session.api.call("getArtists", {}, function(err, r) {
            loading = false
            if (err) {
                error = err
                return
            }
            var idx = r.artists.index || []
            for (var i = 0; i < idx.length; i++) {
                var list = idx[i].artist || []
                for (var j = 0; j < list.length; j++)
                    artists.append({ artistId: list[j].id, name: list[j].name,
                                     albumCount: list[j].albumCount || 0, letter: idx[i].name })
            }
        })
    }

    function goTo(i) {
        view.currentIndex = i
        view.positionViewAtIndex(i, ListView.Beginning)
        if (view.currentItem)
            view.currentItem.forceActiveFocus()
    }

    function keypadJump(digit) {
        var letters = Util.keypadLetters[digit]
        if (!letters)
            return false
        if (digit === _lastKey) {
            _presses++
        } else {
            _lastKey = digit
            _presses = 0
        }
        keyTimer.restart()
        // Skip letters no artist starts with.
        for (var n = 0; n < letters.length; n++) {
            var pos = (_presses + n) % letters.length
            var wanted = letters.charAt(pos).toUpperCase()
            for (var i = 0; i < artists.count; i++) {
                if (artists.get(i).letter.toUpperCase() === wanted) {
                    _presses = pos
                    jumpLetter = wanted
                    goTo(i)
                    return true
                }
            }
        }
        return true
    }

    Timer {
        id: keyTimer
        interval: 1200
        onTriggered: {
            page._lastKey = ""
            page._presses = 0
            page.jumpLetter = ""
        }
    }

    Component.onCompleted: load()

    SilicaListView {
        id: view
        anchors.fill: parent
        model: artists
        header: PageHeader {
            title: "Artists"
            description: page.loading ? "" : "Keys 2–9 jump to a letter"
        }

        section.property: "letter"
        section.delegate: SectionHeader { text: section }

        PullDownMenu {
            MenuItem {
                text: "Refresh"
                onClicked: page.load()
            }
        }

        delegate: ListItem {
            id: entry
            contentHeight: Theme.itemSizeSmall
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin - count.width
                anchors.verticalCenter: parent.verticalCenter
                truncationMode: TruncationMode.Fade
                text: model.name
                color: entry.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            Label {
                id: count
                anchors {
                    right: parent.right
                    rightMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }
                text: model.albumCount
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
            onClicked: pageStack.push(Qt.resolvedUrl("AlbumListPage.qml"),
                                      { artistId: model.artistId, title: model.name })
        }

        Keys.onPressed: {
            if (event.text.length === 1 && page.keypadJump(event.text))
                event.accepted = true
        }

        ViewPlaceholder {
            enabled: !page.loading && (page.error !== "" || artists.count === 0)
            text: page.error !== "" ? page.error : "No artists"
        }
        VerticalScrollDecorator {}
    }

    // The letter you just jumped to, big, for a moment.
    Rectangle {
        anchors.centerIn: parent
        width: Theme.itemSizeHuge
        height: width
        radius: Theme.paddingLarge
        color: Theme.rgba(Theme.highlightDimmerColor, 0.9)
        visible: page.jumpLetter !== ""
        Label {
            anchors.centerIn: parent
            text: page.jumpLetter
            font.pixelSize: Theme.fontSizeHuge
            color: Theme.highlightColor
        }
    }

    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: page.loading
    }
}
