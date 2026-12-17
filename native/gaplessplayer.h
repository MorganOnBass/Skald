// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SKALD_GAPLESSPLAYER_H
#define SKALD_GAPLESSPLAYER_H

#include <QMutex>
#include <QObject>
#include <QString>
#include <QTimer>

typedef struct _GstElement GstElement;
typedef struct _GstMessage GstMessage;

// Audio player on GStreamer's playbin with gapless track changes.
//
// QML keeps `nextSource` pointing at the track after the current one. When
// playbin is about to run out of the current track (`about-to-finish`, on a
// streaming thread) it is handed nextSource, and the next track carries on
// through the same audio output: no gap, and no pop from the output closing
// and reopening. `trackStarted(url)` tells QML when each track actually
// starts playing, so it can move its queue along.
class GaplessPlayer : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString source READ source NOTIFY trackStarted)
    Q_PROPERTY(QString nextSource READ nextSource WRITE setNextSource NOTIFY nextSourceChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(qint64 position READ position NOTIFY positionChanged)
    Q_PROPERTY(qint64 duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(QString errorString READ errorString NOTIFY errorOccurred)

public:
    explicit GaplessPlayer(QObject *parent = nullptr);
    ~GaplessPlayer() override;

    QString source() const { return m_current; }
    QString nextSource() const;
    void setNextSource(const QString &url);
    bool playing() const { return m_playing; }
    bool loading() const { return m_loading; }
    qint64 position() const { return m_position; }
    qint64 duration() const { return m_duration; }
    QString errorString() const { return m_error; }

    // Start `url` now, from `startMs` (0 = the beginning), dropping whatever
    // was playing.
    Q_INVOKABLE void play(const QString &url, qint64 startMs = 0);
    Q_INVOKABLE void pause();
    Q_INVOKABLE void resume();
    Q_INVOKABLE void stop();
    Q_INVOKABLE void seek(qint64 ms);

signals:
    void nextSourceChanged();
    void playingChanged();
    void loadingChanged();
    void positionChanged();
    void durationChanged();
    void trackStarted(const QString &url);
    void endOfStream();
    void errorOccurred(const QString &message);

private:
    static void aboutToFinish(GstElement *playbin, void *self);
    void pollBus();
    void handleMessage(GstMessage *msg);
    void updatePosition();
    void queryDuration();
    void setPlaying(bool playing);
    void setLoading(bool loading);

    GstElement *m_playbin = nullptr;
    QTimer m_busTimer;
    QTimer m_positionTimer;

    mutable QMutex m_mutex;     // guards m_next and m_pending (streaming thread)
    QString m_next;
    QString m_pending;          // handed to playbin, not started yet

    QString m_current;
    qint64 m_seekOnReady = -1;
    bool m_wantPlaying = false;
    bool m_playing = false;
    bool m_loading = false;
    qint64 m_position = 0;
    qint64 m_duration = 0;
    QString m_error;
};

#endif
