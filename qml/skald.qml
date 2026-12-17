// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import "."
import "pages"
import "cover"

ApplicationWindow {
    id: app
    allowedOrientations: Orientation.Portrait
    _defaultPageOrientations: Orientation.Portrait

    initialPage: Component { MainPage {} }
    cover: Component { CoverPage {} }

    Component.onCompleted: console.log("skald: started, configured =", Session.configured)
}
