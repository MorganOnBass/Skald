// SPDX-License-Identifier: GPL-3.0-or-later
#include "loginstore.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QSaveFile>
#include <QStringList>

namespace {
const QStringList FIELDS = { QStringLiteral("server"), QStringLiteral("apiKey"), QStringLiteral("user"),
                             QStringLiteral("token"), QStringLiteral("salt") };
}

LoginStore::LoginStore(QObject *parent)
    : QObject(parent)
{
    QString dir = QDir::homePath() + QStringLiteral("/.local/share/net.mackechnie/skald");
    QDir().mkpath(dir);
    QFile::setPermissions(dir, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    m_path = dir + QStringLiteral("/login.json");
    QFile f(m_path);
    if (f.open(QIODevice::ReadOnly)) {
        QVariantMap stored = QJsonDocument::fromJson(f.readAll()).toVariant().toMap();
        for (const QString &k : FIELDS)
            if (stored.contains(k))
                m_values.insert(k, stored.value(k).toString());
    }
}

bool LoginStore::update(const QVariantMap &values)
{
    QVariantMap next = m_values;
    for (const QString &k : FIELDS)
        if (values.contains(k))
            next.insert(k, values.value(k).toString());

    // Written whole and renamed into place, owner-only from the start.
    QSaveFile f(m_path);
    if (!f.open(QIODevice::WriteOnly))
        return false;
    f.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    f.write(QJsonDocument::fromVariant(next).toJson(QJsonDocument::Compact));
    if (!f.commit())
        return false;
    QFile::setPermissions(m_path, QFile::ReadOwner | QFile::WriteOwner);
    m_values = next;
    emit changed();
    return true;
}
