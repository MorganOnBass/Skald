// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SKALD_USERAGENT_H
#define SKALD_USERAGENT_H

#include <QByteArray>
#include <QNetworkAccessManager>
#include <QNetworkRequest>

// tools/build-native.sh passes the package version (tools/version.sh).
#ifndef SKALD_VERSION
#define SKALD_VERSION "dev"
#endif

// Every request Skald makes says `Skald/<version>`: API calls, cover art,
// downloads and streams. Qt's default is a bare "Mozilla/5.0", which bot
// filters in front of a server (Cloudflare's, for one) block, and which
// gives a server admin nothing to write an exception for.
inline QByteArray skaldUserAgent()
{
    return QByteArrayLiteral("Skald/" SKALD_VERSION);
}

// A QNetworkAccessManager that sets Skald's User-Agent on every request.
// QML's XMLHttpRequest refuses to set User-Agent itself, so the QML engine
// gets one of these too (see plugin.cpp).
class SkaldNetworkAccessManager : public QNetworkAccessManager
{
public:
    explicit SkaldNetworkAccessManager(QObject *parent = nullptr)
        : QNetworkAccessManager(parent)
    {
    }

protected:
    QNetworkReply *createRequest(Operation op, const QNetworkRequest &request,
                                 QIODevice *outgoingData) override
    {
        QNetworkRequest r(request);
        r.setRawHeader("User-Agent", skaldUserAgent());
        return QNetworkAccessManager::createRequest(op, r, outgoingData);
    }
};

#endif
