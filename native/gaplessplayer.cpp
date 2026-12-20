// SPDX-License-Identifier: GPL-3.0-or-later
#include "gaplessplayer.h"

#include <QDateTime>
#include <QDir>
#include <QFile>

#include <gst/gst.h>

#include "useragent.h"

namespace {
// playbin's GstPlayFlags, without pulling in the plugins-base headers.
const guint PLAY_FLAG_AUDIO = 1 << 1;
const guint PLAY_FLAG_SOFT_VOLUME = 1 << 4;

const qint64 NS_PER_MS = 1000000;

// playbin makes a new source element (souphttpsrc for streams) for every
// track, the gapless next one included: give each Skald's User-Agent.
void setupSource(GstElement *, GstElement *source, gpointer)
{
    if (g_object_class_find_property(G_OBJECT_GET_CLASS(source), "user-agent"))
        g_object_set(source, "user-agent", skaldUserAgent().constData(), nullptr);
}

// Skald can't read the system journal, so the player keeps its own short log
// in its sandbox-writable cache dir: ~/.cache/net.mackechnie/skald/player.log
// (trimmed when it passes 256 KiB). Track URLs carry a login token, so only
// the song id is logged.
void playerLog(const QString &line)
{
    static QMutex mutex;
    QMutexLocker lock(&mutex);
    QString dir = QDir::homePath() + QStringLiteral("/.cache/net.mackechnie/skald");
    QDir().mkpath(dir);
    QFile f(dir + QStringLiteral("/player.log"));
    if (f.size() > 256 * 1024)
        f.remove();
    if (f.open(QIODevice::Append | QIODevice::Text))
        f.write((QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss.zzz "))
                 + line + QLatin1Char('\n')).toUtf8());
}

QString songId(const QString &url)
{
    int i = url.indexOf(QStringLiteral("&id="));
    if (i < 0)
        i = url.indexOf(QStringLiteral("?id="));
    return i < 0 ? QStringLiteral("?") : url.mid(i + 4).section(QLatin1Char('&'), 0, 0);
}
}

GaplessPlayer::GaplessPlayer(QObject *parent)
    : QObject(parent)
{
    gst_init(nullptr, nullptr);

    m_playbin = gst_element_factory_make("playbin", "skald-playbin");
    if (!m_playbin) {
        m_error = QStringLiteral("GStreamer playbin is missing");
        return;
    }
    g_object_ref_sink(m_playbin);
    g_object_set(m_playbin, "flags", PLAY_FLAG_AUDIO | PLAY_FLAG_SOFT_VOLUME, nullptr);

    // Tag the stream as media so the phone's audio policy, main volume (the
    // volume keys) and call handling treat it like any music player.
    GstElement *sink = gst_element_factory_make("pulsesink", "skald-sink");
    if (sink) {
        GstStructure *props = gst_structure_new("props",
                                                "media.role", G_TYPE_STRING, "x-maemo",
                                                "application.name", G_TYPE_STRING, "Skald",
                                                nullptr);
        g_object_set(sink, "stream-properties", props, "client-name", "Skald", nullptr);
        gst_structure_free(props);
        g_object_set(m_playbin, "audio-sink", sink, nullptr);
    }

    g_signal_connect(m_playbin, "source-setup", G_CALLBACK(setupSource), nullptr);
    g_signal_connect(m_playbin, "about-to-finish", G_CALLBACK(&GaplessPlayer::aboutToFinish), this);

    m_busTimer.setInterval(50);
    connect(&m_busTimer, &QTimer::timeout, this, &GaplessPlayer::pollBus);
    m_busTimer.start();

    m_positionTimer.setInterval(250);
    connect(&m_positionTimer, &QTimer::timeout, this, &GaplessPlayer::updatePosition);
}

GaplessPlayer::~GaplessPlayer()
{
    if (m_playbin) {
        gst_element_set_state(m_playbin, GST_STATE_NULL);
        gst_object_unref(m_playbin);
    }
}

QString GaplessPlayer::nextSource() const
{
    QMutexLocker lock(&m_mutex);
    return m_next;
}

void GaplessPlayer::setNextSource(const QString &url)
{
    {
        QMutexLocker lock(&m_mutex);
        if (m_next == url)
            return;
        m_next = url;
    }
    emit nextSourceChanged();
}

// Streaming thread. Handing playbin the next URI here is what makes the
// change gapless; everything else waits for STREAM_START on the bus.
void GaplessPlayer::aboutToFinish(GstElement *playbin, void *self)
{
    GaplessPlayer *p = static_cast<GaplessPlayer *>(self);
    QMutexLocker lock(&p->m_mutex);
    if (p->m_next.isEmpty()) {
        playerLog(QStringLiteral("about-to-finish: nothing queued"));
        return;
    }
    QByteArray uri = p->m_next.toUtf8();
    g_object_set(playbin, "uri", uri.constData(), nullptr);
    p->m_pending = p->m_next;
    playerLog(QStringLiteral("about-to-finish: queued ") + songId(p->m_next));
}

void GaplessPlayer::play(const QString &url, qint64 startMs)
{
    if (!m_playbin)
        return;
    gst_element_set_state(m_playbin, GST_STATE_READY);
    {
        QMutexLocker lock(&m_mutex);
        m_pending.clear();
    }
    m_current = url;
    m_error.clear();
    playerLog(QStringLiteral("play %1 from %2 ms").arg(songId(url)).arg(startMs));
    m_seekOnReady = startMs > 0 ? startMs : -1;
    m_position = startMs > 0 ? startMs : 0;
    m_duration = 0;
    emit positionChanged();
    emit durationChanged();

    QByteArray uri = url.toUtf8();
    g_object_set(m_playbin, "uri", uri.constData(), nullptr);
    m_wantPlaying = true;
    setLoading(true);
    // With a pending seek, preroll paused first, so the start of the track
    // isn't heard before jumping.
    gst_element_set_state(m_playbin, m_seekOnReady >= 0 ? GST_STATE_PAUSED : GST_STATE_PLAYING);
}

void GaplessPlayer::pause()
{
    m_wantPlaying = false;
    if (m_playbin)
        gst_element_set_state(m_playbin, GST_STATE_PAUSED);
}

void GaplessPlayer::resume()
{
    if (!m_playbin || m_current.isEmpty())
        return;
    m_wantPlaying = true;
    gst_element_set_state(m_playbin, GST_STATE_PLAYING);
}

void GaplessPlayer::stop()
{
    m_wantPlaying = false;
    if (m_playbin)
        gst_element_set_state(m_playbin, GST_STATE_NULL);
    setPlaying(false);
    setLoading(false);
}

void GaplessPlayer::seek(qint64 ms)
{
    if (!m_playbin)
        return;
    gst_element_seek_simple(m_playbin, GST_FORMAT_TIME,
                            GstSeekFlags(GST_SEEK_FLAG_FLUSH | GST_SEEK_FLAG_ACCURATE),
                            ms * NS_PER_MS);
    m_position = ms;
    emit positionChanged();
}

void GaplessPlayer::pollBus()
{
    if (!m_playbin)
        return;
    GstBus *bus = gst_element_get_bus(m_playbin);
    GstMessage *msg;
    while ((msg = gst_bus_pop(bus))) {
        handleMessage(msg);
        gst_message_unref(msg);
    }
    gst_object_unref(bus);
}

void GaplessPlayer::handleMessage(GstMessage *msg)
{
    switch (GST_MESSAGE_TYPE(msg)) {
    case GST_MESSAGE_ERROR: {
        GError *err = nullptr;
        gchar *debug = nullptr;
        gst_message_parse_error(msg, &err, &debug);
        m_error = QString::fromUtf8(err ? err->message : "playback error");
        if (err)
            g_error_free(err);
        g_free(debug);
        m_wantPlaying = false;
        gst_element_set_state(m_playbin, GST_STATE_READY);
        setPlaying(false);
        setLoading(false);
        playerLog(QStringLiteral("error at %1 ms: ").arg(m_position) + m_error);
        emit errorOccurred(m_error);
        break;
    }
    case GST_MESSAGE_EOS:
        playerLog(QStringLiteral("end of stream at %1 ms").arg(m_position));
        m_wantPlaying = false;
        gst_element_set_state(m_playbin, GST_STATE_READY);
        setPlaying(false);
        setLoading(false);
        emit endOfStream();
        break;
    case GST_MESSAGE_STREAM_START: {
        QString started;
        {
            QMutexLocker lock(&m_mutex);
            if (!m_pending.isEmpty()) {
                started = m_pending;
                m_pending.clear();
            }
        }
        playerLog(started.isEmpty() ? QStringLiteral("stream start ") + songId(m_current)
                                    : QStringLiteral("gapless change to %1 after %2 ms")
                                          .arg(songId(started)).arg(m_position));
        if (!started.isEmpty()) {
            // A gapless change: the next track is playing now.
            m_current = started;
            m_position = 0;
            m_duration = 0;
            emit positionChanged();
            emit durationChanged();
        }
        queryDuration();
        emit trackStarted(m_current);
        break;
    }
    case GST_MESSAGE_ASYNC_DONE:
        if (m_seekOnReady >= 0) {
            qint64 at = m_seekOnReady;
            m_seekOnReady = -1;
            seek(at);
            if (m_wantPlaying)
                gst_element_set_state(m_playbin, GST_STATE_PLAYING);
        }
        queryDuration();
        break;
    case GST_MESSAGE_DURATION_CHANGED:
        queryDuration();
        break;
    case GST_MESSAGE_STATE_CHANGED:
        if (GST_MESSAGE_SRC(msg) == GST_OBJECT(m_playbin)) {
            GstState oldState, newState, pending;
            gst_message_parse_state_changed(msg, &oldState, &newState, &pending);
            setPlaying(newState == GST_STATE_PLAYING);
            if (newState == GST_STATE_PLAYING || (newState == GST_STATE_PAUSED && !m_wantPlaying))
                setLoading(false);
        }
        break;
    default:
        break;
    }
}

void GaplessPlayer::updatePosition()
{
    gint64 pos = 0;
    if (m_playbin && gst_element_query_position(m_playbin, GST_FORMAT_TIME, &pos) && pos >= 0) {
        qint64 ms = pos / NS_PER_MS;
        if (ms != m_position) {
            m_position = ms;
            emit positionChanged();
        }
    }
}

void GaplessPlayer::queryDuration()
{
    gint64 dur = 0;
    if (m_playbin && gst_element_query_duration(m_playbin, GST_FORMAT_TIME, &dur) && dur > 0) {
        qint64 ms = dur / NS_PER_MS;
        if (ms != m_duration) {
            m_duration = ms;
            emit durationChanged();
        }
    }
}

void GaplessPlayer::setPlaying(bool playing)
{
    if (m_playing == playing)
        return;
    m_playing = playing;
    if (playing)
        m_positionTimer.start();
    else
        m_positionTimer.stop();
    emit playingChanged();
}

void GaplessPlayer::setLoading(bool loading)
{
    if (m_loading == loading)
        return;
    m_loading = loading;
    emit loadingChanged();
}
