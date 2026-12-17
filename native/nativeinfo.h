#ifndef SKALD_NATIVEINFO_H
#define SKALD_NATIVEINFO_H

#include <QObject>
#include <QString>

// Smoke test for the native module: proves it compiles against the phone's
// Qt and GStreamer, loads inside the sandbox, and can initialise GStreamer.
class NativeInfo : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString gstreamerVersion READ gstreamerVersion CONSTANT)

public:
    explicit NativeInfo(QObject *parent = nullptr);
    QString gstreamerVersion() const;
};

#endif
