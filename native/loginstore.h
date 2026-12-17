// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef SKALD_LOGINSTORE_H
#define SKALD_LOGINSTORE_H

#include <QObject>
#include <QString>
#include <QVariantMap>

// The login: server address, API key, username, and for servers without API
// keys the Subsonic token and salt.
//
// Kept in ~/.local/share/net.mackechnie/skald/login.json (mode 0600), the
// app's own data directory, which Sailjail mounts into Skald's sandbox only.
// Not in dconf: every sandboxed app may read and write the user's dconf,
// so a key there could be read, and the server address changed to send the
// key elsewhere. Apps running outside the sandbox as the same user can still
// read this file; closing that needs Sailfish Secrets, which the Callback
// doesn't ship.
class LoginStore : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString server READ server NOTIFY changed)
    Q_PROPERTY(QString apiKey READ apiKey NOTIFY changed)
    Q_PROPERTY(QString user READ user NOTIFY changed)
    Q_PROPERTY(QString token READ token NOTIFY changed)
    Q_PROPERTY(QString salt READ salt NOTIFY changed)

public:
    explicit LoginStore(QObject *parent = nullptr);

    QString server() const { return m_values.value(QStringLiteral("server")).toString(); }
    QString apiKey() const { return m_values.value(QStringLiteral("apiKey")).toString(); }
    QString user() const { return m_values.value(QStringLiteral("user")).toString(); }
    QString token() const { return m_values.value(QStringLiteral("token")).toString(); }
    QString salt() const { return m_values.value(QStringLiteral("salt")).toString(); }

    // Change any of server/apiKey/user/token/salt at once, and save. Keys not
    // in `values` keep their value; "" clears one.
    Q_INVOKABLE bool update(const QVariantMap &values);

signals:
    void changed();

private:
    QString m_path;
    QVariantMap m_values;
};

#endif
