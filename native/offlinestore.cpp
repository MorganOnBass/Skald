#include "offlinestore.h"

#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QUrl>
#include <algorithm>

namespace {
const int MAX_ATTEMPTS = 4;

QString albumSortKey(const QVariantMap &a)
{
    return (a.value(QStringLiteral("artist")).toString() + QLatin1Char('\x01')
            + a.value(QStringLiteral("name")).toString()).toLower();
}
}

OfflineStore::OfflineStore(QObject *parent)
    : QObject(parent)
{
    m_root = QDir::homePath() + QStringLiteral("/.local/share/net.mackechnie/skald/offline");
    QDir().mkpath(m_root);
    m_retryTimer.setSingleShot(true);
    connect(&m_retryTimer, &QTimer::timeout, this, &OfflineStore::startNext);
    load();
}

OfflineStore::~OfflineStore()
{
    if (m_reply)
        m_reply->abort();
}

QString OfflineStore::albumDir(const QString &albumId) const
{
    // Ids are the server's; keep them from escaping the store directory.
    QString safe = albumId;
    safe.replace(QLatin1Char('/'), QLatin1Char('_'));
    safe.replace(QStringLiteral(".."), QStringLiteral("__"));
    return m_root + QLatin1Char('/') + safe;
}

QString OfflineStore::songFileName(const QVariantMap &song)
{
    QString id = song.value(QStringLiteral("id")).toString();
    id.replace(QLatin1Char('/'), QLatin1Char('_'));
    QString suffix = song.value(QStringLiteral("suffix")).toString();
    if (suffix.isEmpty() || suffix.contains(QLatin1Char('/')))
        suffix = QStringLiteral("audio");
    return id + QLatin1Char('.') + suffix;
}

void OfflineStore::load()
{
    m_albums.clear();
    m_songFiles.clear();
    QDirIterator it(m_root, QDir::Dirs | QDir::NoDotAndDotDot);
    while (it.hasNext()) {
        QString dir = it.next();
        QFile f(dir + QStringLiteral("/album.json"));
        if (!f.open(QIODevice::ReadOnly))
            continue;
        QVariantMap album = QJsonDocument::fromJson(f.readAll()).toVariant().toMap();
        QString albumId = album.value(QStringLiteral("id")).toString();
        if (albumId.isEmpty())
            continue;
        m_albums.insert(albumId, album);
        for (const QVariant &v : album.value(QStringLiteral("song")).toList()) {
            QVariantMap song = v.toMap();
            QString path = dir + QLatin1Char('/') + songFileName(song);
            if (QFileInfo::exists(path))
                m_songFiles.insert(song.value(QStringLiteral("id")).toString(), path);
        }
    }
    recount();
}

void OfflineStore::recount()
{
    qint64 total = 0;
    QDirIterator it(m_root, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        it.next();
        total += it.fileInfo().size();
    }
    m_bytesUsed = total;
    m_revision++;
    emit albumsChanged();
}

QVariantList OfflineStore::albums() const
{
    QList<QVariantMap> list;
    for (auto it = m_albums.constBegin(); it != m_albums.constEnd(); ++it) {
        QVariantMap a = it.value();
        a.remove(QStringLiteral("song"));
        a.insert(QStringLiteral("offlineState"), albumState(it.key()));
        list.append(a);
    }
    std::sort(list.begin(), list.end(), [](const QVariantMap &x, const QVariantMap &y) {
        return albumSortKey(x) < albumSortKey(y);
    });
    QVariantList out;
    for (const QVariantMap &a : list)
        out.append(a);
    return out;
}

int OfflineStore::pendingSongs() const
{
    int n = 0;
    for (const Job &j : m_jobs)
        if (!j.songId.isEmpty())
            n++;
    if (m_reply && !m_active.songId.isEmpty())
        n++;
    return n;
}

bool OfflineStore::isQueued(const QString &albumId) const
{
    for (const Job &j : m_jobs)
        if (j.albumId == albumId)
            return true;
    return false;
}

QString OfflineStore::albumState(const QString &albumId) const
{
    if (m_reply && m_active.albumId == albumId)
        return QStringLiteral("downloading");
    if (isQueued(albumId))
        return QStringLiteral("queued");
    auto it = m_albums.constFind(albumId);
    if (it == m_albums.constEnd())
        return QString();
    for (const QVariant &v : it.value().value(QStringLiteral("song")).toList())
        if (!m_songFiles.contains(v.toMap().value(QStringLiteral("id")).toString()))
            return QStringLiteral("partial");
    return QStringLiteral("done");
}

QString OfflineStore::localUrl(const QString &songId) const
{
    auto it = m_songFiles.constFind(songId);
    return it == m_songFiles.constEnd() ? QString() : QUrl::fromLocalFile(it.value()).toString();
}

QString OfflineStore::coverUrl(const QString &albumId) const
{
    QString path = albumDir(albumId) + QStringLiteral("/cover.jpg");
    return QFileInfo::exists(path) ? QUrl::fromLocalFile(path).toString() : QString();
}

QVariantMap OfflineStore::album(const QString &albumId) const
{
    return m_albums.value(albumId);
}

void OfflineStore::downloadAlbum(const QVariantMap &album, const QVariantList &songs,
                                 const QStringList &songUrls, const QString &coverUrl)
{
    QString albumId = album.value(QStringLiteral("id")).toString();
    if (albumId.isEmpty() || songs.size() != songUrls.size())
        return;
    QString dir = albumDir(albumId);
    QDir().mkpath(dir);

    QVariantMap stored = album;
    stored.insert(QStringLiteral("song"), songs);
    QFile f(dir + QStringLiteral("/album.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write(QJsonDocument::fromVariant(stored).toJson(QJsonDocument::Compact));
    f.close();
    m_albums.insert(albumId, stored);

    if (!coverUrl.isEmpty() && !QFileInfo::exists(dir + QStringLiteral("/cover.jpg"))) {
        Job cover;
        cover.albumId = albumId;
        cover.title = album.value(QStringLiteral("name")).toString();
        cover.url = coverUrl;
        cover.path = dir + QStringLiteral("/cover.jpg");
        m_jobs.append(cover);
    }
    for (int i = 0; i < songs.size(); i++) {
        QVariantMap song = songs.at(i).toMap();
        QString songId = song.value(QStringLiteral("id")).toString();
        if (m_songFiles.contains(songId))
            continue;
        Job job;
        job.albumId = albumId;
        job.songId = songId;
        job.title = song.value(QStringLiteral("title")).toString();
        job.url = songUrls.at(i);
        job.path = dir + QLatin1Char('/') + songFileName(song);
        m_jobs.append(job);
    }
    m_lastError.clear();
    recount();
    emit statusChanged();
    startNext();
}

void OfflineStore::removeAlbum(const QString &albumId)
{
    for (int i = m_jobs.size() - 1; i >= 0; i--)
        if (m_jobs.at(i).albumId == albumId)
            m_jobs.removeAt(i);
    if (m_reply && m_active.albumId == albumId)
        m_reply->abort();   // onFinished cleans up and moves on
    QDir(albumDir(albumId)).removeRecursively();
    QVariantMap album = m_albums.take(albumId);
    for (const QVariant &v : album.value(QStringLiteral("song")).toList())
        m_songFiles.remove(v.toMap().value(QStringLiteral("id")).toString());
    recount();
    emit statusChanged();
}

void OfflineStore::removeAll()
{
    m_jobs.clear();
    if (m_reply)
        m_reply->abort();
    QDir(m_root).removeRecursively();
    QDir().mkpath(m_root);
    load();
    emit statusChanged();
}

void OfflineStore::cancel()
{
    m_jobs.clear();
    m_retryTimer.stop();
    if (m_reply)
        m_reply->abort();
    recount();
    emit statusChanged();
}

void OfflineStore::startNext()
{
    if (m_reply || m_jobs.isEmpty() || m_retryTimer.isActive()) {
        if (!m_reply && m_jobs.isEmpty()) {
            m_currentTitle.clear();
            emit statusChanged();
        }
        return;
    }
    m_active = m_jobs.takeFirst();
    m_currentTitle = m_active.title;
    m_progress = 0;

    m_file.setFileName(m_active.path + QStringLiteral(".part"));
    if (!m_file.open(QIODevice::ReadWrite)) {
        fail(QStringLiteral("Can't write ") + m_file.fileName());
        return;
    }
    m_resumeFrom = m_file.size();
    m_abortReason.clear();
    m_file.seek(m_resumeFrom);
    m_checkedResponse = false;

    QNetworkRequest request{QUrl(m_active.url)};
    request.setAttribute(QNetworkRequest::FollowRedirectsAttribute, true);
    if (m_resumeFrom > 0)
        request.setRawHeader("Range", "bytes=" + QByteArray::number(m_resumeFrom) + "-");
    m_reply = m_net.get(request);
    connect(m_reply.data(), &QNetworkReply::readyRead, this, &OfflineStore::onReadyRead);
    connect(m_reply.data(), &QNetworkReply::finished, this, &OfflineStore::onFinished);
    connect(m_reply.data(), &QNetworkReply::downloadProgress, this, [this](qint64 got, qint64 total) {
        qint64 all = total > 0 ? m_resumeFrom + total : 0;
        m_progress = all > 0 ? qreal(m_resumeFrom + got) / all : 0;
        emit progressChanged();
    });
    emit statusChanged();
}

void OfflineStore::onReadyRead()
{
    if (!m_reply)
        return;
    if (!m_checkedResponse) {
        m_checkedResponse = true;
        int status = m_reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QString type = m_reply->header(QNetworkRequest::ContentTypeHeader).toString();
        // Subsonic reports errors (bad login, missing song) as HTTP 200 JSON/XML.
        if (type.contains(QStringLiteral("json")) || type.contains(QStringLiteral("xml"))) {
            m_abortReason = QStringLiteral("the server refused the download (check the login)");
            m_reply->abort();
            return;
        }
        if (m_resumeFrom > 0 && status == 200) {
            // The server ignored the Range header: start over.
            m_file.resize(0);
            m_file.seek(0);
            m_resumeFrom = 0;
        }
    }
    m_file.write(m_reply->readAll());
}

void OfflineStore::onFinished()
{
    QNetworkReply *reply = m_reply;
    m_reply = nullptr;
    if (!reply)
        return;
    reply->deleteLater();
    if (reply->bytesAvailable())
        m_file.write(reply->readAll());
    m_file.close();

    bool albumGone = !m_albums.contains(m_active.albumId);
    if (!m_abortReason.isEmpty() && !albumGone) {
        fail(m_abortReason);
        return;
    }
    QNetworkReply::NetworkError err = reply->error();
    int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();

    if (albumGone || (err == QNetworkReply::OperationCanceledError && !isQueued(m_active.albumId)
                      && m_jobs.isEmpty())) {
        // Removed or cancelled: leave the .part for a later resume, or it was
        // already deleted with its album.
        m_currentTitle.clear();
        emit statusChanged();
        startNext();
        return;
    }
    if (err != QNetworkReply::NoError || (status != 200 && status != 206)) {
        fail(err != QNetworkReply::NoError ? reply->errorString()
                                           : QStringLiteral("HTTP %1").arg(status));
        return;
    }
    QFile::remove(m_active.path);
    if (!QFile::rename(m_active.path + QStringLiteral(".part"), m_active.path)) {
        fail(QStringLiteral("Can't finish ") + m_active.path);
        return;
    }
    if (!m_active.songId.isEmpty())
        m_songFiles.insert(m_active.songId, m_active.path);
    recount();
    emit statusChanged();
    startNext();
}

void OfflineStore::fail(const QString &message)
{
    if (m_file.isOpen())
        m_file.close();
    m_active.attempts++;
    if (m_active.attempts < MAX_ATTEMPTS) {
        // Retry this one first, after a pause that grows with each attempt.
        m_jobs.prepend(m_active);
        m_retryTimer.start(3000 * m_active.attempts);
    } else {
        m_lastError = m_active.title + QStringLiteral(": ") + message;
    }
    recount();
    emit statusChanged();
    if (!m_retryTimer.isActive())
        startNext();
}
