// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../components"
import "../util.js" as Util

Page {
    id: page

    SilicaListView {
        id: view
        anchors.fill: parent
        model: Session.player.queue
        header: PageHeader {
            title: "Queue"
            description: Util.plural(Session.player.queue.length, "song", "songs")
        }

        delegate: SongItem {
            song: modelData
            onClicked: Session.player.jump(index)
            menu: Component {
                ContextMenu {
                    MenuItem {
                        text: "Remove from queue"
                        enabled: index !== Session.player.index
                        onClicked: Session.player.removeAt(index)
                    }
                }
            }
        }
        VerticalScrollDecorator {}
    }

    Component.onCompleted: {
        if (Session.player.index >= 0) {
            view.currentIndex = Session.player.index
            view.positionViewAtIndex(Session.player.index, ListView.Center)
        }
    }
}
