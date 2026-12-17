// SPDX-License-Identifier: GPL-3.0-or-later
#include <QQmlExtensionPlugin>
#include <QtQml>

#include "covercache.h"
#include "gaplessplayer.h"
#include "loginstore.h"
#include "networkinfo.h"
#include "offlinestore.h"

// Loaded through qml/native/qmldir. QML imports it as `import qml.native 1.0`:
// SailfishApp puts /usr/share/skald on the import path, so the module is
// named qml.native (the qmldir `module` line must say so), and a versioned
// import is needed to see C++ types.
class SkaldNativePlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface")

public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterType<GaplessPlayer>(uri, 1, 0, "GaplessPlayer");
        qmlRegisterType<OfflineStore>(uri, 1, 0, "OfflineStore");
        qmlRegisterType<NetworkInfo>(uri, 1, 0, "NetworkInfo");
        qmlRegisterType<CoverCache>(uri, 1, 0, "CoverCache");
        qmlRegisterType<LoginStore>(uri, 1, 0, "LoginStore");
    }
};

#include "plugin.moc"
