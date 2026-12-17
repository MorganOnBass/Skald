import QtQuick 2.6
import Sailfish.Silica 1.0
import ".."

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

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                text: {
                    var o = Session.offline
                    var gb = (o.bytesUsed / 1073741824).toFixed(1)
                    return o.albums.length + (o.albums.length === 1 ? " album, " : " albums, ") + gb + " GB on the phone"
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
