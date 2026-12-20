// SPDX-License-Identifier: GPL-3.0-or-later
#include <QQmlExtensionPlugin>
#include <QtQml>

#include "covercache.h"
#include "gaplessplayer.h"
#include "loginstore.h"
#include "networkinfo.h"
#include "offlinestore.h"
#include "useragent.h"

#include <QQmlNetworkAccessManagerFactory>

namespace {
class SkaldNamFactory : public QQmlNetworkAccessManagerFactory
{
public:
    QNetworkAccessManager *create(QObject *parent) override
    {
        return new SkaldNetworkAccessManager(parent);
    }
};
}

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

    // Runs when the app first imports the module, before any page loads, so
    // XMLHttpRequest and remote Images get Skald's User-Agent.
    void initializeEngine(QQmlEngine *engine, const char *uri) override
    {
        Q_UNUSED(uri)
        static SkaldNamFactory factory;
        if (!engine->networkAccessManagerFactory())
            engine->setNetworkAccessManagerFactory(&factory);
    }
};

#include "plugin.moc"
