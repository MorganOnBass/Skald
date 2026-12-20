// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SKALD_COVERCACHE_H
#define SKALD_COVERCACHE_H

#include <QNetworkAccessManager>

#include "useragent.h"
#include <QObject>
#include <QString>

// Saves cover art to ~/.cache/net.mackechnie/skald/covers so it can be
// handed to other processes as a file:// URL. The server URL can't be:
// it carries the login (API key), and MPRIS metadata is readable by
// anything on the session bus. Keeps the most recent few dozen.
class CoverCache : public QObject
{
    Q_OBJECT

public:
    explicit CoverCache(QObject *parent = nullptr);

    // file:// URL if `key` is cached already, else "" and starts fetching
    // `url`; `ready(key, fileUrl)` follows when it's saved.
    Q_INVOKABLE QString fetch(const QString &key, const QString &url);

signals:
    void ready(const QString &key, const QString &fileUrl);

private:
    QString pathFor(const QString &key) const;
    void prune();

    QString m_dir;
    SkaldNetworkAccessManager m_net;
};

#endif
