// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../components"

// Albums from getAlbumList2 (newest, recent, frequent, random), the starred
// albums, or one artist's albums.
Page {
    id: page
    property string title
    property string listType: "newest"
    property string artistId: ""
    property var albums: []
    property bool loading: true
    property string error: ""

    function load() {
        loading = true
        error = ""
        var done = function(err, list) {
            loading = false
            if (err)
                error = err
            else
                albums = list || []
        }
        if (listType === "downloaded") {
            // From the phone, no server needed.
            loading = false
            return
        }
        if (artistId !== "") {
            Session.api.call("getArtist", { id: artistId }, function(e, r) { done(e, r && r.artist.album) })
        } else if (listType === "starred") {
            Session.api.call("getStarred2", {}, function(e, r) { done(e, r && r.starred2.album) })
        } else {
            Session.api.call("getAlbumList2", { type: listType, size: 200 },
                             function(e, r) { done(e, r && r.albumList2.album) })
        }
    }

    Component.onCompleted: load()

    SilicaListView {
        anchors.fill: parent
        model: page.listType === "downloaded" ? Session.offline.albums : page.albums
        header: PageHeader { title: page.title }

        PullDownMenu {
            MenuItem {
                text: "Refresh"
                onClicked: page.load()
            }
        }

        delegate: AlbumItem {
            album: modelData
            showArtist: page.artistId === ""
        }

        ViewPlaceholder {
            enabled: !page.loading && (page.error !== "" || (page.listType === "downloaded"
                                                              ? Session.offline.albums.length === 0
                                                              : page.albums.length === 0))
            text: page.error !== "" ? page.error
                                    : page.listType === "downloaded" ? "Nothing downloaded" : "No albums"
            hintText: page.error !== "" ? "Try Refresh from Options"
                                        : page.listType === "downloaded" ? "Choose Download in an album's Options" : ""
        }
        VerticalScrollDecorator {}
    }

    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: page.loading
    }
}
