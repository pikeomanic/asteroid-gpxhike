/*
 * Copyright (C) 2026 Heino Schneider <Pikeomanic@users.noreply.github.com>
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

#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QSet>

#include <algorithm>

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
    // The QML side switches the poll with the display state (setBatteryPolling):
    // while the display is off nobody reads the label.
    m_batteryTimer.setInterval(60 * 1000);
    connect(&m_batteryTimer, &QTimer::timeout, this, &GpxFileList::updateBattery);
    m_batteryTimer.start();
    updateBattery();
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

bool GpxFileList::deleteTrack(const QString &path)
{
    // A defensive no-op for everything that is not one of OUR track
    // files: the QML side only hands over entries of the list, but a
    // delete call must never remove anything else.
    const QFileInfo info(path);
    if (path.isEmpty() || !info.isFile())
        return false;
    if (info.suffix().compare(QStringLiteral("gpx"), Qt::CaseInsensitive) != 0)
        return false;
    bool inside = false;
    const QString parent = info.absolutePath();
    for (const QString &dirPath : std::as_const(m_directories)) {
        if (parent == QDir(dirPath).absolutePath()) {
            inside = true;
            break;
        }
    }
    if (!inside) {
        qWarning() << "gpxhike: deleteTrack refused, not a track folder:" << path;
        return false;
    }
    if (!QFile::remove(path)) {
        qWarning() << "gpxhike: deleteTrack failed:" << path;
        return false;
    }
    qInfo() << "gpxhike: track deleted:" << path;
    rescan();
    return true;
}

bool GpxFileList::writeTextFile(const QString &path, const QString &text) const
{
    if (path.isEmpty())
        return false;
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        qWarning() << "gpxhike: cannot write" << path << file.errorString();
        return false;
    }
    const QByteArray data = text.toUtf8();
    if (file.write(data) != data.size()) {
        qWarning() << "gpxhike: short write to" << path << file.errorString();
        file.cancelWriting();
        return false;
    }
    if (!file.commit()) {
        qWarning() << "gpxhike: cannot commit" << path << file.errorString();
        return false;
    }
    qInfo() << "gpxhike: written" << path << data.size() << "bytes";
    return true;
}

QString GpxFileList::recordDir() const
{
    for (const QString &dirPath : std::as_const(m_directories)) {
        const QFileInfo info(dirPath);
        if (info.isDir() && info.isWritable())
            return info.absoluteFilePath();
    }
    // No track folder yet: the usual one under HOME (created on demand)
    const QString home = qEnvironmentVariable("HOME");
    if (home.isEmpty())
        return QString();
    const QString path = QDir(home).filePath(QStringLiteral("gpx"));
    if (!QDir().mkpath(path)) {
        qWarning() << "gpxhike: cannot create the track folder" << path;
        return QString();
    }
    return path;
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

QVariant GpxFileList::settingValue(const QString &key, const QVariant &def) const
{
    return m_settings.value(key, def);
}

void GpxFileList::setSetting(const QString &key, const QVariant &value)
{
    m_settings.setValue(key, value);
    m_settings.sync();
}