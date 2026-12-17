import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."
import "../components"

Page {
    id: page
    property bool busy: false
    property string status: ""

    function connect() {
        busy = true
        status = ""
        Session.api.login(serverField.text, userField.text.trim(), passwordField.text, function(err, server) {
            busy = false
            if (err) {
                status = "Couldn't connect: " + err
                return
            }
            passwordField.text = ""
            status = "Connected to " + server
        })
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column
            width: parent.width

            PageHeader {
                title: "Settings"
                description: Session.configured ? "Connected as " + Session.settings.user : "Not connected"
            }

            SectionHeader { text: "Server" }

            TextField {
                id: serverField
                width: parent.width
                label: "Server address"
                placeholderText: "https://music.example.net"
                text: Session.settings.server
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: userField.focus = true
            }
            TextField {
                id: userField
                width: parent.width
                label: "Username"
                text: Session.settings.user
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: passwordField.focus = true
            }
            PasswordField {
                id: passwordField
                width: parent.width
                label: "Password"
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: if (serverField.text && userField.text && text) page.connect()
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: page.busy ? "Connecting…" : "Connect"
                enabled: !page.busy && serverField.text !== "" && userField.text !== "" && passwordField.text !== ""
                onClicked: page.connect()
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: text !== ""
                topPadding: Theme.paddingMedium
                wrapMode: Text.Wrap
                text: page.status
                color: Theme.highlightColor
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                topPadding: Theme.paddingMedium
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: "Skald keeps a Subsonic login token, never your password."
            }

            SectionHeader { text: "Downloads" }

            ComboBox {
                id: locationBox
                width: parent.width
                label: "Download to"
                // [{path, name}]: the phone first, then inserted cards. The saved
                // card stays listed while it's out, so the choice isn't lost.
                property var places: {
                    var list = [{ path: "", name: "Phone" }]
                    var saved = Session.settings.downloadLocation
                    var vols = Session.offline.volumes()
                    var seen = false
                    for (var i = 0; i < vols.length; i++) {
                        list.push({ path: vols[i].path,
                                    name: "Memory card " + vols[i].name + " ("
                                          + (vols[i].bytesFree / 1073741824).toFixed(0) + " GB free)" })
                        if (vols[i].path === saved)
                            seen = true
                    }
                    if (saved !== "" && !seen)
                        list.push({ path: saved, name: "Memory card (not inserted)" })
                    return list
                }
                currentIndex: {
                    for (var i = 0; i < places.length; i++)
                        if (places[i].path === Session.settings.downloadLocation)
                            return i
                    return 0
                }
                menu: ContextMenu {
                    Repeater {
                        model: locationBox.places
                        MenuItem {
                            text: modelData.name
                            onClicked: Session.settings.downloadLocation = modelData.path
                        }
                    }
                }
                description: "Albums already downloaded stay where they are when you switch."
            }
            QualityBox {
                label: "Download quality"
                value: Session.settings.downloadQuality
                onChosen: Session.settings.downloadQuality = value
                description: "Applies to albums downloaded from now on. Opus 160 is about a sixth the size of FLAC."
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                text: {
                    var o = Session.offline
                    var gb = (o.bytesUsed / 1073741824).toFixed(1)
                    if (!o.available)
                        return "The memory card isn't inserted."
                    var place = o.location === "" ? "on the phone" : "on the memory card"
                    return o.albums.length + (o.albums.length === 1 ? " album, " : " albums, ") + gb + " GB " + place
                           + ", " + (o.bytesFree / 1073741824).toFixed(0) + " GB free"
                           + (o.busy ? "\nDownloading: " + o.pendingSongs + " songs left" : "")
                }
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Session.offline.busy
                text: "Stop downloads"
                onClicked: Session.offline.cancel()
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Session.offline.albums.length > 0
                text: "Delete all downloads"
                onClicked: remorse.execute("Deleting all downloads", function() { Session.offline.removeAll() })
            }
            SectionHeader { text: "Playback" }

            QualityBox {
                label: "Streaming on Wi-Fi"
                value: Session.settings.streamQualityWifi
                onChosen: Session.settings.streamQualityWifi = value
            }
            QualityBox {
                label: "Streaming on mobile data"
                value: Session.settings.streamQualityMobile
                onChosen: Session.settings.streamQualityMobile = value
                description: Session.network.route === "cellular" ? "On mobile data now."
                             : Session.network.route === "" ? "Offline now."
                             : "On " + (Session.network.route === "wifi" ? "Wi-Fi" : Session.network.route) + " now."
            }

            TextSwitch {
                text: "Report plays"
                description: "Tell the server what you listen to, for play counts and Recently played."
                checked: Session.settings.scrobble
                onCheckedChanged: Session.settings.scrobble = checked
            }
        }
        VerticalScrollDecorator {}
    }
    RemorsePopup { id: remorse }
}
