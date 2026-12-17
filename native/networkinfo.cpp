// SPDX-License-Identifier: GPL-3.0-or-later
#include "networkinfo.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QVariantMap>

NetworkInfo::NetworkInfo(QObject *parent)
    : QObject(parent)
{
    m_timer.setInterval(5000);
    connect(&m_timer, &QTimer::timeout, this, &NetworkInfo::refresh);
    m_timer.start();
    refresh();
}

void NetworkInfo::refresh()
{
    // net.connman.Manager.GetServices returns a(oa{sv}), sorted with the
    // default route first.
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("net.connman"), QStringLiteral("/"),
                                                       QStringLiteral("net.connman.Manager"),
                                                       QStringLiteral("GetServices"));
    QDBusMessage reply = QDBusConnection::systemBus().call(call, QDBus::Block, 2000);
    QString route;
    if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
        const QDBusArgument arg = reply.arguments().first().value<QDBusArgument>();
        arg.beginArray();
        while (!arg.atEnd()) {
            QDBusObjectPath path;
            QVariantMap props;
            arg.beginStructure();
            arg >> path >> props;
            arg.endStructure();
            QString state = props.value(QStringLiteral("State")).toString();
            if (route.isEmpty() && (state == QLatin1String("online") || state == QLatin1String("ready")))
                route = props.value(QStringLiteral("Type")).toString();
        }
        arg.endArray();
    }
    if (route != m_route) {
        m_route = route;
        emit routeChanged();
    }
}
