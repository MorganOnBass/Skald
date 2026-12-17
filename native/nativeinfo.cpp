#include "nativeinfo.h"

#include <gst/gst.h>

NativeInfo::NativeInfo(QObject *parent)
    : QObject(parent)
{
}

QString NativeInfo::gstreamerVersion() const
{
    GError *error = nullptr;
    if (!gst_init_check(nullptr, nullptr, &error)) {
        QString message = QStringLiteral("gst_init failed: ") + QString::fromUtf8(error ? error->message : "?");
        if (error)
            g_error_free(error);
        return message;
    }
    gchar *version = gst_version_string();
    QString result = QString::fromUtf8(version);
    g_free(version);
    return result;
}
