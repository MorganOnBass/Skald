#include <QDir>
#include <QFile>
#include <QQmlExtensionPlugin>
#include <QStandardPaths>
#include <QtQml>

#include "gaplessplayer.h"
#include "nativeinfo.h"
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
        debugLog(QStringLiteral("registerTypes uri=\"%1\"").arg(QString::fromUtf8(uri)));
        qmlRegisterType<NativeInfo>(uri, 1, 0, "NativeInfo");
        qmlRegisterType<GaplessPlayer>(uri, 1, 0, "GaplessPlayer");
        qmlRegisterType<OfflineStore>(uri, 1, 0, "OfflineStore");
        qmlRegisterType<NetworkInfo>(uri, 1, 0, "NetworkInfo");
    }

    // Debug notes in the app's sandbox-writable cache dir, readable over SSH:
    // ~/.cache/net.mackechnie/skald/native.log
    static void debugLog(const QString &line)
    {
        QString dir = QDir::homePath() + QStringLiteral("/.cache/net.mackechnie/skald");
        QDir().mkpath(dir);
        QFile f(dir + QStringLiteral("/native.log"));
        if (f.open(QIODevice::Append | QIODevice::Text))
            f.write((line + QLatin1Char('\n')).toUtf8());
    }
};

#include "plugin.moc"
