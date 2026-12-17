// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0

// Picks a quality: "raw" (the original file) or "opus<kbps>".
ComboBox {
    id: box
    property string value: "raw"
    signal chosen(string value)

    readonly property var options: [
        { value: "raw", text: "Original (FLAC, as stored)" },
        { value: "opus192", text: "Opus 192 kbps" },
        { value: "opus160", text: "Opus 160 kbps (recommended)" },
        { value: "opus128", text: "Opus 128 kbps" },
        { value: "opus96", text: "Opus 96 kbps" }
    ]

    width: parent ? parent.width : implicitWidth
    currentIndex: {
        for (var i = 0; i < options.length; i++)
            if (options[i].value === value)
                return i
        return 0
    }
    menu: ContextMenu {
        Repeater {
            model: box.options
            MenuItem {
                text: modelData.text
                onClicked: box.chosen(modelData.value)
            }
        }
    }
}
