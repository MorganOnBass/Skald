// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SKALD_NETWORKINFO_H
#define SKALD_NETWORKINFO_H

#include <QObject>
#include <QString>
#include <QTimer>

// How the phone reaches the internet right now: the Type of Connman's
// default route (its first connected service): "wifi", "cellular",
// "ethernet", ... or "" when offline. Polled, every few seconds.
class NetworkInfo : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString route READ route NOTIFY routeChanged)

public:
    explicit NetworkInfo(QObject *parent = nullptr);
    QString route() const { return m_route; }
    Q_INVOKABLE void refresh();

signals:
    void routeChanged();

private:
    QString m_route;
    QTimer m_timer;
};

#endif
