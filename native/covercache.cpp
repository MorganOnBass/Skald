// SPDX-License-Identifier: GPL-3.0-or-later
#include "covercache.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QUrl>

namespace {
const int KEEP = 40;
}

CoverCache::CoverCache(QObject *parent)
    : QObject(parent)
{
    m_dir = QDir::homePath() + QStringLiteral("/.cache/net.mackechnie/skald/covers");
    QDir().mkpath(m_dir);
}

QString CoverCache::pathFor(const QString &key) const
{
    // Hashed, so any id is a safe file name.
    QByteArray h = QCryptographicHash::hash(key.toUtf8(), QCryptographicHash::Sha1).toHex();
    return m_dir + QLatin1Char('/') + QString::fromLatin1(h) + QStringLiteral(".jpg");
}

QString CoverCache::fetch(const QString &key, const QString &url)
{
    if (key.isEmpty())
        return QString();
    QString path = pathFor(key);
    if (QFileInfo::exists(path))
        return QUrl::fromLocalFile(path).toString();
    if (url.isEmpty())
        return QString();

    QNetworkRequest request{QUrl(url)};
    request.setAttribute(QNetworkRequest::FollowRedirectsAttribute, true);
    QNetworkReply *reply = m_net.get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, key, path]() {
        reply->deleteLater();
        QString type = reply->header(QNetworkRequest::ContentTypeHeader).toString();
        if (reply->error() != QNetworkReply::NoError || !type.startsWith(QStringLiteral("image/")))
            return;
        QFile f(path + QStringLiteral(".part"));
        if (!f.open(QIODevice::WriteOnly))
            return;
        f.write(reply->readAll());
        f.close();
        QFile::remove(path);
        if (!QFile::rename(path + QStringLiteral(".part"), path))
            return;
        prune();
        emit ready(key, QUrl::fromLocalFile(path).toString());
    });
    return QString();
}

void CoverCache::prune()
{
    QFileInfoList files = QDir(m_dir).entryInfoList(QStringList() << QStringLiteral("*.jpg"),
                                                     QDir::Files, QDir::Time);
    for (int i = KEEP; i < files.size(); i++)
        QFile::remove(files.at(i).absoluteFilePath());
}
