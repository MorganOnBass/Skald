// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SKALD_OFFLINESTORE_H
#define SKALD_OFFLINESTORE_H

#include <QFile>
#include <QHash>
#include <QList>
#include <QNetworkAccessManager>

#include "useragent.h"
#include <QNetworkReply>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QTimer>
#include <QVariant>



// Albums downloaded for offline listening.
//
// `location` picks where: "" for the phone, under
// ~/.local/share/net.mackechnie/skald/offline (the data directory Sailjail
// gives the app), or the mount point of a memory card, under <card>/Skald
// (needs the RemovableMedia permission). Layout either way:
//   <albumId>/album.json        album and song metadata as the server gave it
//   <albumId>/<songId>.<ext>    the original audio file
//   <albumId>/cover.jpg         cover art
//   queue.json                  ids of albums asked for and not yet complete,
//                               so downloads resume after a restart
// A file is written as <name>.part and renamed when complete, so a file
// without .part is always whole. Download URLs carry the login token; they
// are only kept in memory, never written to disk.
class OfflineStore : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString location READ location WRITE setLocation NOTIFY locationChanged)
    Q_PROPERTY(bool available READ available NOTIFY locationChanged)
    Q_PROPERTY(qint64 bytesFree READ bytesFree NOTIFY albumsChanged)
    Q_PROPERTY(QVariantList albums READ albums NOTIFY albumsChanged)
    Q_PROPERTY(int revision READ revision NOTIFY albumsChanged)
    Q_PROPERTY(qint64 bytesUsed READ bytesUsed NOTIFY albumsChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY statusChanged)
    Q_PROPERTY(int pendingSongs READ pendingSongs NOTIFY statusChanged)
    Q_PROPERTY(QString currentTitle READ currentTitle NOTIFY statusChanged)
    Q_PROPERTY(qreal currentProgress READ currentProgress NOTIFY progressChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY statusChanged)
    // Albums asked for, not complete, and not queued right now: the app
    // re-requests these (it has the login needed to build their URLs).
    Q_PROPERTY(QStringList resumable READ resumable NOTIFY statusChanged)

public:
    explicit OfflineStore(QObject *parent = nullptr);
    ~OfflineStore() override;

    QString location() const { return m_location; }
    void setLocation(const QString &location);
    // False when `location` is a memory card that isn't mounted.
    bool available() const { return m_available; }
    qint64 bytesFree() const;
    // Mounted memory cards and USB sticks: [{path, name, bytesFree, bytesTotal}].
    Q_INVOKABLE QVariantList volumes() const;

    QVariantList albums() const;
    int revision() const { return m_revision; }
    qint64 bytesUsed() const { return m_bytesUsed; }
    bool busy() const { return m_reply != nullptr || !m_jobs.isEmpty(); }
    int pendingSongs() const;
    QString currentTitle() const { return m_currentTitle; }
    qreal currentProgress() const { return m_progress; }
    QString lastError() const { return m_lastError; }
    QStringList resumable() const;

    // `album` and `songs` are the server's getAlbum objects; `songUrls` are
    // the stream URLs for `songs`, in the same order.
    Q_INVOKABLE void downloadAlbum(const QVariantMap &album, const QVariantList &songs,
                                   const QStringList &songUrls, const QString &coverUrl);
    // Re-queue every album asked for and not finished, in one go. URLs are
    // built from templates: `streamTemplates` maps a quality ("raw",
    // "opus160", ...) to a stream URL containing __SONGID__, and
    // `coverTemplate` contains __COVERART__. They carry the login, so they
    // are only kept in memory, like every download URL.
    Q_INVOKABLE void resume(const QVariantMap &streamTemplates, const QString &coverTemplate);
    Q_INVOKABLE void removeAlbum(const QString &albumId);
    Q_INVOKABLE void removeAll();
    Q_INVOKABLE void cancel();

    // "" (not downloaded), "queued", "downloading", "partial" or "done".
    Q_INVOKABLE QString albumState(const QString &albumId) const;
    // file:// URL of the downloaded song, or "".
    Q_INVOKABLE QString localUrl(const QString &songId) const;
    Q_INVOKABLE QString coverUrl(const QString &albumId) const;
    // The stored album object, with its songs under "song", or {}.
    Q_INVOKABLE QVariantMap album(const QString &albumId) const;

signals:
    void locationChanged();
    void albumsChanged();
    void statusChanged();
    void progressChanged();

private:
    struct Job {
        QString albumId;
        QString songId;     // empty for the cover
        QString title;
        QString url;
        QString path;
        int attempts = 0;
    };

    void load();
    void notify();
    void pushJob(const Job &job, bool front = false);
    Job popJob();
    void clearJobs();
    void dropJobsFor(const QString &albumId);
    void queueAlbum(const QString &albumId, const QVariantMap &stored, const QStringList &songUrls,
                    const QString &coverUrl);
    void saveWanted();
    void dropWantedIfComplete(const QString &albumId);
    void checkAvailable();
    bool locationMounted() const;

    void startNext();
    void onReadyRead();
    void onFinished();
    void fail(const QString &message);
    bool isQueued(const QString &albumId) const;
    QString albumDir(const QString &albumId) const;
    static QString songFileName(const QVariantMap &song);

    QString m_location;
    QString m_root;
    bool m_available = true;
    QTimer m_mountTimer;
    SkaldNetworkAccessManager m_net;
    QHash<QString, QVariantMap> m_albums;      // albumId -> album (+ "song" list)
    QHash<QString, QString> m_songFiles;       // songId -> complete file
    // Kept up to date as things happen, so nothing has to rescan the card or
    // walk the queue to answer "what state is this album in".
    QHash<QString, int> m_songCount;           // albumId -> songs in album
    QHash<QString, int> m_doneCount;           // albumId -> songs downloaded
    QHash<QString, int> m_queued;              // albumId -> jobs waiting
    QList<Job> m_jobs;
    QStringList m_wanted;
    Job m_active;
    QPointer<QNetworkReply> m_reply;
    QFile m_file;
    qint64 m_resumeFrom = 0;
    bool m_checkedResponse = false;
    QString m_abortReason;      // set when we abort a reply ourselves
    QTimer m_retryTimer;

    int m_revision = 0;
    qint64 m_bytesUsed = 0;
    QString m_currentTitle;
    qreal m_progress = 0;
    QString m_lastError;
};

#endif
