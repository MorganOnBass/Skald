pragma Singleton
import QtQuick 2.6
import Nemo.Configuration 1.0

// Everything the pages share: settings, the Subsonic API and the player.
// Pages are created by Silica's page stack and can't see the window's ids,
// so they reach these through `import ".."` and `Session.<thing>`.
// (Not named Skald.qml: macOS can't tell it apart from skald.qml.)
QtObject {
    id: session

    property ConfigurationGroup settings: ConfigurationGroup {
        path: "/apps/skald"
        // Subsonic token auth: the password itself is never stored, only
        // md5(password + salt) and the salt.
        property string server: ""
        property string user: ""
        property string salt: ""
        property string token: ""
        property bool scrobble: true
    }

    readonly property bool configured: settings.server !== "" && settings.user !== ""
                                       && settings.token !== "" && settings.salt !== ""

    property Api api: Api { settings: session.settings }
    property Player player: Player { api: session.api; settings: session.settings }
}
