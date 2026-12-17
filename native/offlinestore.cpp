// SPDX-License-Identifier: GPL-3.0-or-later
#include "offlinestore.h"

#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSet>
#include <QStorageInfo>
#include <QUrl>
#include <algorithm>

namespace {
const int MAX_ATTEMPTS = 4;

QString albumSortKey(const QVariantMap &a)
{
    return (a.value(QStringLiteral("artist")).toString() + QLatin1Char('\x01')
            + a.value(QStringLiteral("name")).toString()).toLower();
}

qint64 dirBytes(const QString &dir)
{
    qint64 total = 0;
    for (const QFileInfo &fi : QDir(dir).entryInfoList(QDir::Files))
        total += fi.size();
    return total;
}
}

OfflineStore::OfflineStore(QObject *parent)
    : QObject(parent)
{
    m_retryTimer.setSingleShot(true);
    connect(&m_retryTimer, &QTimer::timeout, this, &OfflineStore::startNext);
    // Notice a memory card being inserted or removed.
    m_mountTimer.setInterval(10000);
    connect(&m_mountTimer, &QTimer::timeout, this, &OfflineStore::checkAvailable);
    m_mountTimer.start();
    setLocation(QString());
}

OfflineStore::~OfflineStore()
{
    if (m_reply)
        m_reply->abort();
}

// ---- where the store lives ------------------------------------------------

void OfflineStore::setLocation(const QString &location)
{
    QString loc = location;
    while (loc.endsWith(QLatin1Char('/')))
        loc.chop(1);
    if (loc == m_location && !m_root.isEmpty())
        return;
    // Queued jobs point into the old place.
    clearJobs();
    m_retryTimer.stop();
    if (m_reply)
        m_reply->abort();
    m_location = loc;
    m_root = loc.isEmpty() ? QDir::homePath() + QStringLiteral("/.local/share/net.mackechnie/skald/offline")
                           : loc + QStringLiteral("/Skald");
    m_available = loc.isEmpty() || locationMounted();
    if (m_available)
        QDir().mkpath(m_root);
    load();
    emit locationChanged();
    emit statusChanged();
}

// A card's mount point is an ordinary empty directory when the card is out:
// only trust it when a filesystem is really mounted there.
bool OfflineStore::locationMounted() const
{
    if (m_location.isEmpty())
        return true;
    QStorageInfo info(m_location);
    return info.isValid() && info.isReady() && info.rootPath() == m_location;
}

void OfflineStore::checkAvailable()
{
    bool now = locationMounted();
    if (now == m_available)
        return;
    m_available = now;
    if (!now) {
        clearJobs();
        m_retryTimer.stop();
        if (m_reply)
            m_reply->abort();
    } else {
        QDir().mkpath(m_root);
    }
    load();
    emit locationChanged();
    emit statusChanged();
}

qint64 OfflineStore::bytesFree() const
{
    if (!m_available)
        return 0;
    QStorageInfo info(m_location.isEmpty() ? QDir::homePath() : m_location);
    return info.isValid() ? info.bytesAvailable() : 0;
}

QVariantList OfflineStore::volumes() const
{
    QVariantList out;
    for (const QStorageInfo &v : QStorageInfo::mountedVolumes()) {
        if (!v.isValid() || !v.isReady() || v.isReadOnly()
                || !v.rootPath().startsWith(QStringLiteral("/run/media/")))
            continue;
        QVariantMap m;
        m.insert(QStringLiteral("path"), v.rootPath());
        m.insert(QStringLiteral("name"), v.name().isEmpty() ? QFileInfo(v.rootPath()).fileName() : v.name());
        m.insert(QStringLiteral("bytesFree"), v.bytesAvailable());
        m.insert(QStringLiteral("bytesTotal"), v.bytesTotal());
        out.append(m);
    }
    return out;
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

// ---- loading and bookkeeping ----------------------------------------------

// One directory listing per album gives both which songs are there and the
// bytes used, instead of a stat per song plus a walk of the whole store.
void OfflineStore::load()
{
    m_albums.clear();
    m_songFiles.clear();
    m_songCount.clear();
    m_doneCount.clear();
    m_wanted.clear();
    m_bytesUsed = 0;
    if (m_available) {
        QFile q(m_root + QStringLiteral("/queue.json"));
        if (q.open(QIODevice::ReadOnly))
            m_wanted = QJsonDocument::fromJson(q.readAll()).toVariant().toStringList();
        QDirIterator it(m_root, QDir::Dirs | QDir::NoDotAndDotDot);
        while (it.hasNext()) {
            QString dir = it.next();
            QHash<QString, qint64> present;
            for (const QFileInfo &fi : QDir(dir).entryInfoList(QDir::Files)) {
                present.insert(fi.fileName(), fi.size());
                m_bytesUsed += fi.size();
            }
            QFile f(dir + QStringLiteral("/album.json"));
            if (!f.open(QIODevice::ReadOnly))
                continue;
            QVariantMap album = QJsonDocument::fromJson(f.readAll()).toVariant().toMap();
            QString albumId = album.value(QStringLiteral("id")).toString();
            if (albumId.isEmpty())
                continue;
            m_albums.insert(albumId, album);
            QVariantList songs = album.value(QStringLiteral("song")).toList();
            int done = 0;
            for (const QVariant &v : songs) {
                QVariantMap song = v.toMap();
                QString name = songFileName(song);
                if (present.contains(name)) {
                    m_songFiles.insert(song.value(QStringLiteral("id")).toString(), dir + QLatin1Char('/') + name);
                    done++;
                }
            }
            m_songCount.insert(albumId, songs.size());
            m_doneCount.insert(albumId, done);
        }
    }
    notify();
}

void OfflineStore::notify()
{
    m_revision++;
    emit albumsChanged();
}

void OfflineStore::pushJob(const Job &job, bool front)
{
    if (front)
        m_jobs.prepend(job);
    else
        m_jobs.append(job);
    m_queued[job.albumId]++;
}

OfflineStore::Job OfflineStore::popJob()
{
    Job job = m_jobs.takeFirst();
    if (--m_queued[job.albumId] <= 0)
        m_queued.remove(job.albumId);
    return job;
}

void OfflineStore::clearJobs()
{
    m_jobs.clear();
    m_queued.clear();
}

void OfflineStore::dropJobsFor(const QString &albumId)
{
    for (int i = m_jobs.size() - 1; i >= 0; i--)
        if (m_jobs.at(i).albumId == albumId)
            m_jobs.removeAt(i);
    m_queued.remove(albumId);
}

void OfflineStore::saveWanted()
{
    if (!m_available)
        return;
    QFile q(m_root + QStringLiteral("/queue.json"));
    if (m_wanted.isEmpty()) {
        q.remove();
        return;
    }
    if (q.open(QIODevice::WriteOnly | QIODevice::Truncate))
        q.write(QJsonDocument::fromVariant(m_wanted).toJson(QJsonDocument::Compact));
}

void OfflineStore::dropWantedIfComplete(const QString &albumId)
{
    if (m_wanted.contains(albumId) && albumState(albumId) == QLatin1String("done")) {
        m_wanted.removeAll(albumId);
        saveWanted();
    }
}

// ---- queries ----------------------------------------------------------------

QStringList OfflineStore::resumable() const
{
    QStringList out;
    for (const QString &id : m_wanted)
        if (m_albums.contains(id) && albumState(id) == QLatin1String("partial"))
            out.append(id);
    return out;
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
    return m_queued.value(albumId) > 0;
}

QString OfflineStore::albumState(const QString &albumId) const
{
    if (m_reply && m_active.albumId == albumId)
        return QStringLiteral("downloading");
    if (isQueued(albumId))
        return QStringLiteral("queued");
    if (!m_albums.contains(albumId))
        return QString();
    return m_doneCount.value(albumId) >= m_songCount.value(albumId) ? QStringLiteral("done")
                                                                    : QStringLiteral("partial");
}

QString OfflineStore::localUrl(const QString &songId) const
{
    auto it = m_songFiles.constFind(songId);
    // Checked each time: a memory card can be pulled at any moment.
    if (it == m_songFiles.constEnd() || !QFileInfo::exists(it.value()))
        return QString();
    return QUrl::fromLocalFile(it.value()).toString();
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

// ---- queueing ---------------------------------------------------------------

// Queue the cover (if missing) and every song not yet downloaded.
void OfflineStore::queueAlbum(const QString &albumId, const QVariantMap &stored,
                              const QStringList &songUrls, const QString &coverUrl)
{
    QString dir = albumDir(albumId);
    if (!coverUrl.isEmpty() && !QFileInfo::exists(dir + QStringLiteral("/cover.jpg"))) {
        Job cover;
        cover.albumId = albumId;
        cover.title = stored.value(QStringLiteral("name")).toString();
        cover.url = coverUrl;
        cover.path = dir + QStringLiteral("/cover.jpg");
        pushJob(cover);
    }
    QVariantList songs = stored.value(QStringLiteral("song")).toList();
    for (int i = 0; i < songs.size() && i < songUrls.size(); i++) {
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
        pushJob(job);
    }
}

void OfflineStore::downloadAlbum(const QVariantMap &album, const QVariantList &songs,
                                 const QStringList &songUrls, const QString &coverUrl)
{
    QString albumId = album.value(QStringLiteral("id")).toString();
    if (albumId.isEmpty() || songs.size() != songUrls.size())
        return;
    if (!m_available) {
        m_lastError = QStringLiteral("The memory card isn't inserted");
        emit statusChanged();
        return;
    }
    QString dir = albumDir(albumId);
    QDir().mkpath(dir);

    QVariantMap stored = album;
    stored.insert(QStringLiteral("song"), songs);
    QFile f(dir + QStringLiteral("/album.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write(QJsonDocument::fromVariant(stored).toJson(QJsonDocument::Compact));
    f.close();
    m_albums.insert(albumId, stored);
    int done = 0;
    for (const QVariant &v : songs)
        if (m_songFiles.contains(v.toMap().value(QStringLiteral("id")).toString()))
            done++;
    m_songCount.insert(albumId, songs.size());
    m_doneCount.insert(albumId, done);
    if (!m_wanted.contains(albumId)) {
        m_wanted.append(albumId);
        saveWanted();
    }

    dropJobsFor(albumId);   // asked again: don't queue anything twice
    queueAlbum(albumId, stored, songUrls, coverUrl);
    m_lastError.clear();
    notify();
    emit statusChanged();
    startNext();
}

void OfflineStore::resume(const QVariantMap &streamTemplates, const QString &coverTemplate)
{
    if (!m_available)
        return;
    const QString songMark = QStringLiteral("__SONGID__");
    const QString coverMark = QStringLiteral("__COVERART__");
    int albums = 0;
    for (const QString &albumId : resumable()) {
        const QVariantMap stored = m_albums.value(albumId);
        QString quality = stored.value(QStringLiteral("skaldQuality")).toString();
        if (quality.isEmpty())
            quality = QStringLiteral("raw");
        QString tmpl = streamTemplates.value(quality).toString();
        if (tmpl.isEmpty() || !tmpl.contains(songMark))
            continue;
        QStringList urls;
        for (const QVariant &v : stored.value(QStringLiteral("song")).toList()) {
            QString id = QString::fromUtf8(QUrl::toPercentEncoding(v.toMap().value(QStringLiteral("id")).toString()));
            urls.append(QString(tmpl).replace(songMark, id));
        }
        QString coverArt = stored.value(QStringLiteral("coverArt")).toString();
        QString cover = coverArt.isEmpty() || coverTemplate.isEmpty()
                ? QString()
                : QString(coverTemplate).replace(coverMark, QString::fromUtf8(QUrl::toPercentEncoding(coverArt)));
        queueAlbum(albumId, stored, urls, cover);
        albums++;
    }
    if (albums == 0)
        return;
    notify();
    emit statusChanged();
    startNext();
}

void OfflineStore::removeAlbum(const QString &albumId)
{
    dropJobsFor(albumId);
    if (m_reply && m_active.albumId == albumId)
        m_reply->abort();   // onFinished cleans up and moves on
    QString dir = albumDir(albumId);
    m_bytesUsed = qMax<qint64>(0, m_bytesUsed - dirBytes(dir));
    QDir(dir).removeRecursively();
    QVariantMap album = m_albums.take(albumId);
    for (const QVariant &v : album.value(QStringLiteral("song")).toList())
        m_songFiles.remove(v.toMap().value(QStringLiteral("id")).toString());
    m_songCount.remove(albumId);
    m_doneCount.remove(albumId);
    m_wanted.removeAll(albumId);
    saveWanted();
    notify();
    emit statusChanged();
}

void OfflineStore::removeAll()
{
    clearJobs();
    if (m_reply)
        m_reply->abort();
    if (!m_available)
        return;
    QDir(m_root).removeRecursively();
    QDir().mkpath(m_root);
    load();
    emit statusChanged();
}

void OfflineStore::cancel()
{
    // Stop means stop: don't pick these up again at the next start.
    m_wanted.clear();
    saveWanted();
    clearJobs();
    m_retryTimer.stop();
    if (m_reply)
        m_reply->abort();
    notify();
    emit statusChanged();
}

// ---- the download loop --------------------------------------------------------

void OfflineStore::startNext()
{
    if (m_reply || m_jobs.isEmpty() || m_retryTimer.isActive()) {
        if (!m_reply && m_jobs.isEmpty()) {
            m_currentTitle.clear();
            emit statusChanged();
        }
        return;
    }
    m_active = popJob();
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
    qint64 partSize = QFileInfo(m_active.path + QStringLiteral(".part")).size();
    qint64 oldSize = QFileInfo::exists(m_active.path) ? QFileInfo(m_active.path).size() : 0;
    QFile::remove(m_active.path);
    if (!QFile::rename(m_active.path + QStringLiteral(".part"), m_active.path)) {
        fail(QStringLiteral("Can't finish ") + m_active.path);
        return;
    }
    // The .part grew on disk without being counted; count the finished file.
    m_bytesUsed += partSize - oldSize;
    if (!m_active.songId.isEmpty() && !m_songFiles.contains(m_active.songId)) {
        m_songFiles.insert(m_active.songId, m_active.path);
        m_doneCount[m_active.albumId]++;
    }
    dropWantedIfComplete(m_active.albumId);
    notify();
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
        pushJob(m_active, true);
        m_retryTimer.start(3000 * m_active.attempts);
    } else {
        m_lastError = m_active.title + QStringLiteral(": ") + message;
    }
    emit statusChanged();
    if (!m_retryTimer.isActive())
        startNext();
}
