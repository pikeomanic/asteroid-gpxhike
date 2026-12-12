/*
 * Copyright (C) 2026
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

#include "gpxfilelist.h"

#include <QDBusConnection>
#include <QCoreApplication>
#include <QDBusError>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcessEnvironment>
#include <QSet>
#include <QStandardPaths>

#include <unistd.h>

#include <algorithm>

namespace {
// Keeper start/connection timing (see keeper.cpp: the helper exits when
// no app connects to it).
constexpr int keeperRetryMs = 1000;
constexpr int keeperMaxRetries = 15;
}

GpxFileList::GpxFileList(QObject *parent)
    : QObject(parent)
{
    QStringList candidates;
    const QString home = qEnvironmentVariable("HOME");
    if (!home.isEmpty())
        candidates.append(QDir(home).filePath(QStringLiteral("gpx")));
    candidates.append(QStringLiteral("/home/ceres/gpx"));
    candidates.append(QStringLiteral("/home/defaultuser/gpx"));

    for (const QString &candidate : candidates) {
        if (!m_directories.contains(candidate))
            m_directories.append(candidate);
    }
    m_hint = m_directories.join(QStringLiteral(", "));

    rescan();

    // Battery charge: poll the kernel's power_supply class once a minute;
    // MCE's battery_level_ind (see NavPage) triggers an immediate refresh.
    m_batteryTimer.setInterval(60 * 1000);
    connect(&m_batteryTimer, &QTimer::timeout, this, &GpxFileList::updateBattery);
    m_batteryTimer.start();
    updateBattery();

    // Display state for the shutdown decision (see shutdown()): MCE's
    // display_status_ind on the system bus, like the keeper does it.
    const bool connected = QDBusConnection::systemBus().connect(
                QStringLiteral("com.nokia.mce"),
                QStringLiteral("/com/nokia/mce/signal"),
                QStringLiteral("com.nokia.mce.signal"),
                QStringLiteral("display_status_ind"),
                this, SLOT(onDisplayStatus(QString)));
    if (!connected) {
        qWarning() << "gpxhike: could not subscribe to mce display_status_ind:"
                   << QDBusConnection::systemBus().lastError().message();
    }

    // Keeper start via the user's systemd manager (asynchronous; the exit
    // code is only logged, the app works without the keeper).
    connect(&m_systemctl, &QProcess::finished, this, [](int exitCode, QProcess::ExitStatus status) {
        if (status != QProcess::NormalExit || exitCode != 0)
            qWarning() << "gpxhike: systemctl start asteroid-gpxhike-keeper failed, exit"
                       << exitCode << (status == QProcess::CrashExit ? "(crashed)" : "");
    });
    connect(&m_systemctl, &QProcess::errorOccurred, this, [](QProcess::ProcessError error) {
        qWarning() << "gpxhike: cannot run systemctl:" << error;
    });

    m_keeperRetryTimer.setInterval(keeperRetryMs);
    connect(&m_keeperRetryTimer, &QTimer::timeout, this, &GpxFileList::connectKeeper);
}

void GpxFileList::refreshBattery()
{
    updateBattery();
}

void GpxFileList::setBatteryPolling(bool enabled)
{
    // Called by the QML side with the MCE display state: while the display
    // is off nobody reads the label, so the periodic wake-up is wasted.
    if (enabled) {
        updateBattery();
        if (!m_batteryTimer.isActive())
            m_batteryTimer.start();
    } else {
        m_batteryTimer.stop();
    }
}

void GpxFileList::updateBattery()
{
    // Same source MCE's battery-udev module derives its level from. Reading
    // it directly works for the app user, unlike MCE's get_battery_level
    // D-Bus method, which the system-bus policy denies for the user session.
    int percent = -1;
    const QFileInfoList entries = QDir(QStringLiteral("/sys/class/power_supply"))
                                      .entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QFileInfo &info : entries) {
        QFile typeFile(info.filePath() + QStringLiteral("/type"));
        if (!typeFile.open(QIODevice::ReadOnly)
            || !typeFile.readAll().trimmed().startsWith("Battery"))
            continue;

        QFile capFile(info.filePath() + QStringLiteral("/capacity"));
        if (!capFile.open(QIODevice::ReadOnly))
            continue;
        bool ok = false;
        const int value = capFile.readAll().trimmed().toInt(&ok);
        if (ok)
            percent = qBound(0, value, 100);
        break;
    }

    if (percent != m_batteryPercent) {
        m_batteryPercent = percent;
        emit batteryPercentChanged();
    }
}

void GpxFileList::rescan()
{
    QSet<QString> seen;
    QList<QPair<QString, QVariantMap>> entries;

    for (const QString &dirPath : std::as_const(m_directories)) {
        const QDir dir(dirPath);
        if (!dir.exists())
            continue;

        const QFileInfoList infos = dir.entryInfoList(
                QStringList() << QStringLiteral("*.gpx") << QStringLiteral("*.GPX"),
                QDir::Files, QDir::Name);

        for (const QFileInfo &info : infos) {
            const QString absolute = info.absoluteFilePath();
            if (seen.contains(absolute))
                continue;
            seen.insert(absolute);

            QVariantMap entry;
            entry.insert(QStringLiteral("name"), info.completeBaseName());
            entry.insert(QStringLiteral("path"), absolute);
            entry.insert(QStringLiteral("size"), info.size());
            entries.append(qMakePair(info.completeBaseName(), entry));
        }
    }

    std::sort(entries.begin(), entries.end(),
              [](const QPair<QString, QVariantMap> &a, const QPair<QString, QVariantMap> &b) {
                  return a.first.compare(b.first, Qt::CaseInsensitive) < 0;
              });

    QVariantList files;
    files.reserve(entries.size());
    for (const auto &entry : std::as_const(entries))
        files.append(entry.second);

    if (files == m_files)
        return;

    m_files = files;
    emit filesChanged();
}

QString GpxFileList::readTextFile(const QString &path) const
{
    if (path.isEmpty())
        return QString();

    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return QString();

    // Sanity limit of 4 MiB, way beyond any sensible hiking track
    const QByteArray data = file.read(4 * 1024 * 1024);
    return QString::fromUtf8(data);
}

QString GpxFileList::lastTrackPath() const
{
    return m_settings.value(QStringLiteral("lastTrackPath")).toString();
}

void GpxFileList::setLastTrackPath(const QString &path)
{
    if (lastTrackPath() == path)
        return;

    m_settings.setValue(QStringLiteral("lastTrackPath"), path);
    m_settings.sync();
    emit lastTrackPathChanged();
}

QString GpxFileList::resumeFlagPath() const
{
    QString dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (dir.isEmpty())
        dir = QStringLiteral("/run/user/") + QString::number(getuid());
    return dir + QStringLiteral("/asteroid-gpxhike.resume");
}

bool GpxFileList::hasResumeFlag() const
{
    return QFile::exists(resumeFlagPath());
}

void GpxFileList::setResumeFlag(bool active)
{
    const QString path = resumeFlagPath();

    if (!active) {
        QFile::remove(path);
        // End of the keep-alive: the keeper notices the dropped connection
        // and exits (nothing left to keep).
        m_keepAlive = false;
        m_keeperRetryTimer.stop();
        disconnectKeeper();
        return;
    }

    QFile file(path);
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.write("resume\n");
        file.close();
    } else {
        qWarning() << "gpxhike: cannot write the resume flag" << path;
    }

    // Keep-alive: make sure the helper runs and show it we are alive.
    m_keepAlive = true;
    m_keeperRetries = 0;
    startKeeper();
    connectKeeper();
}

void GpxFileList::shutdown()
{
    // lipstick closes apps gracefully (swipe, or 5 s after display off);
    // QCoreApplication::aboutToQuit reaches us before the teardown.
    m_keepAlive = false;
    m_keeperRetryTimer.stop();
    if (!m_displayKnown)
        queryDisplayState();   // started with the display off: no signal yet
    // Replaced by a new instance (single instance guard) counts as "closed
    // by the user" whatever the display state: no resume flag -- the new
    // instance decides where to go, and the keeper must not relaunch.
    const bool replacing = QCoreApplication::instance()
            && QCoreApplication::instance()->property("gpxhikeReplacing").toBool();
    if (!m_displayOff || replacing) {
        // The user closed the app (or it crashed): no resume on the next
        // wake and no jump into navigation on the next manual start.
        QFile::remove(resumeFlagPath());
    }
    disconnectKeeper();
}

void GpxFileList::startKeeper()
{
    if (m_systemctl.state() != QProcess::NotRunning)
        return;

    // systemctl --user needs the user manager's runtime dir and bus. Both
    // are set for processes of the user session (booster, keeper); add
    // them if some environment lacks them.
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    const QString runtime = QStringLiteral("/run/user/") + QString::number(getuid());
    if (!env.contains(QStringLiteral("XDG_RUNTIME_DIR")))
        env.insert(QStringLiteral("XDG_RUNTIME_DIR"), runtime);
    if (!env.contains(QStringLiteral("DBUS_SESSION_BUS_ADDRESS")))
        env.insert(QStringLiteral("DBUS_SESSION_BUS_ADDRESS"),
                   QStringLiteral("unix:path=") + runtime + QStringLiteral("/bus"));
    m_systemctl.setProcessEnvironment(env);

    qInfo() << "gpxhike: starting asteroid-gpxhike-keeper";
    // No-op when the helper already runs (relaunch case).
    m_systemctl.start(QStringLiteral("/usr/bin/systemctl"),
                      { QStringLiteral("--user"), QStringLiteral("start"),
                        QStringLiteral("--quiet"), QStringLiteral("asteroid-gpxhike-keeper") });
}

QString GpxFileList::keeperSocketPath()
{
    QString dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (dir.isEmpty())
        dir = QStringLiteral("/run/user/") + QString::number(getuid());
    return dir + QStringLiteral("/asteroid-gpxhike.keeper");
}

void GpxFileList::connectKeeper()
{
    if (!m_keepAlive)
        return;

    if (!m_keeperSocket) {
        m_keeperSocket = new QLocalSocket(this);
        connect(m_keeperSocket, &QLocalSocket::connected, this, [] {
            qDebug() << "gpxhike: connected to gpxhike-keeper";
        });
        connect(m_keeperSocket, &QLocalSocket::disconnected, this, [this] {
            if (!m_keepAlive)
                return;
            // Keeper died (systemd restarts it): try to get back in.
            qDebug() << "gpxhike: gpxhike-keeper connection lost, reconnecting";
            m_keeperRetries = 0;
            m_keeperRetryTimer.start();
        });
        connect(m_keeperSocket, &QLocalSocket::errorOccurred, this, [this](QLocalSocket::LocalSocketError error) {
            if (!m_keepAlive)
                return;
            // ConnectionRefused/ServerNotFound right after systemctl start:
            // the helper is still starting up.
            if (m_keeperRetries++ < keeperMaxRetries)
                m_keeperRetryTimer.start();
            else
                qWarning() << "gpxhike: gpxhike-keeper not reachable, giving up:" << error;
        });
    }

    if (m_keeperSocket->state() == QLocalSocket::ConnectedState)
        return;

    m_keeperRetryTimer.stop();
    m_keeperSocket->abort();
    m_keeperSocket->connectToServer(keeperSocketPath());
}

void GpxFileList::disconnectKeeper()
{
    if (m_keeperSocket && m_keeperSocket->state() != QLocalSocket::UnconnectedState)
        m_keeperSocket->abort();
}

void GpxFileList::queryDisplayState()
{
    // Only used at shutdown when no display_status_ind has arrived yet
    // (app started with the display off). get_display_status is the one
    // mce request the D-Bus policy allows for the app user; unknown = on.
    QDBusInterface mce(QStringLiteral("com.nokia.mce"),
                       QStringLiteral("/com/nokia/mce/request"),
                       QStringLiteral("com.nokia.mce.request"),
                       QDBusConnection::systemBus());
    const QDBusReply<QString> reply = mce.call(QStringLiteral("get_display_status"), QDBus::Block, 1000);
    if (reply.isValid())
        m_displayOff = (reply.value() != QLatin1String("on"));
    qDebug() << "gpxhike: display status at shutdown" << (m_displayOff ? "off" : "on");
}

void GpxFileList::onDisplayStatus(const QString &state)
{
    m_displayKnown = true;
    m_displayOff = (state != QLatin1String("on"));
    qDebug() << "gpxhike: display" << (m_displayOff ? "off" : "on") << "(keep-alive)";
}

QVariant GpxFileList::settingValue(const QString &key, const QVariant &def) const
{
    return m_settings.value(key, def);
}

void GpxFileList::setSetting(const QString &key, const QVariant &value)
{
    m_settings.setValue(key, value);
    m_settings.sync();
}