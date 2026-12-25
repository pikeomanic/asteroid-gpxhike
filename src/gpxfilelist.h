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

#pragma once

#include <QObject>
#include <QSettings>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariant>
#include <QVariantList>

/*!
 * \brief Scans the watch for user-provided GPX track files.
 *
 * The files are expected in a "gpx" folder below the home directory of
 * the app user (ceres on current nightlies). A couple of fallback
 * locations are scanned as well so the app also works on images that
 * still use the old "defaultuser".
 *
 * Also reads the battery charge from the kernel (once a minute while the
 * display is on) and keeps a few small persisted values (QSettings) for
 * the QML side.
 *
 * The object is exposed to QML as the "gpxFiles" context property.
 */
class GpxFileList : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList files READ files NOTIFY filesChanged)
    Q_PROPERTY(QString searchPathsHint READ searchPathsHint CONSTANT)
    Q_PROPERTY(QString lastTrackPath READ lastTrackPath WRITE setLastTrackPath NOTIFY lastTrackPathChanged)
    Q_PROPERTY(int batteryPercent READ batteryPercent NOTIFY batteryPercentChanged)

public:
    explicit GpxFileList(QObject *parent = nullptr);

    QVariantList files() const { return m_files; }
    QString searchPathsHint() const { return m_hint; }

    QString lastTrackPath() const;
    void setLastTrackPath(const QString &path);

    /*! Battery charge in percent (kernel power_supply class), -1 if unknown. */
    int batteryPercent() const { return m_batteryPercent; }

    /*! Re-reads the battery charge right away (e.g. when MCE reports a change). */
    Q_INVOKABLE void refreshBattery();

    /*! Starts/stops the once-a-minute battery poll (display on/off). */
    Q_INVOKABLE void setBatteryPolling(bool enabled);

    Q_INVOKABLE void rescan();

    /*! Reads a file as UTF-8 text. Returns a null string on error. */
    Q_INVOKABLE QString readTextFile(const QString &path) const;

    /*! Deletes a track file (2.0.0: the trash icon of the track list, after
     *  the question). Only regular files named *.gpx/*.GPX that lie
     *  DIRECTLY inside one of the search directories are removed --
     *  anything else (other folder, other extension) is refused. The list
     *  is rescanned. Returns whether the file was removed. */
    Q_INVOKABLE bool deleteTrack(const QString &path);

    /*! Writes a text file atomically (QSaveFile; 2.0.0: the GPX of a
     *  recorded track). Returns false when it could not be written. */
    Q_INVOKABLE bool writeTextFile(const QString &path, const QString &text) const;

    /*! The folder a recorded track is saved to (2.0.0): the first of the
     *  search directories that exists, otherwise $HOME/gpx (created on
     *  demand); empty without a candidate. */
    Q_INVOKABLE QString recordDir() const;

    /*! Small persisted values (QSettings) for the QML side, e.g. the hike
     *  statistics that must survive the app being closed by lipstick
     *  (stock launcher without the keep-resident patch) or a crash. */
    Q_INVOKABLE QVariant settingValue(const QString &key, const QVariant &def) const;
    Q_INVOKABLE void setSetting(const QString &key, const QVariant &value);

signals:
    void filesChanged();
    void lastTrackPathChanged();
    void batteryPercentChanged();

private:
    void updateBattery();

    QStringList m_directories;
    QString m_hint;
    QVariantList m_files;
    QSettings m_settings;
    int m_batteryPercent = -1;
    QTimer m_batteryTimer;
};