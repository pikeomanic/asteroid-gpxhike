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

#pragma once

#include <QObject>
#include <QObject>
#include <QLocalSocket>
#include <QProcess>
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
 * Also owns the keep-alive towards the gpxhike-keeper helper: the resume
 * flag plus the "app is alive" socket connection (see setResumeFlag and
 * keeper.cpp).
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

    /*! True while the user wants to be brought back into the app on wake. */
    Q_INVOKABLE bool hasResumeFlag() const;

    /*! Absolute path of the resume flag (for diagnostics). */
    Q_INVOKABLE QString resumeFlagPath() const;

    /*! Creates/removes the resume flag read by the gpxhike-keeper helper
     *  and starts/stops the keep-alive: while the flag is set, the app
     *  holds a connection to the keeper's local socket open (that
     *  connection tells the keeper the app is alive, see keeper.cpp). */
    Q_INVOKABLE void setResumeFlag(bool active);

    /*! Application shutdown (QCoreApplication::aboutToQuit). Called for
     *  lipstick's close (swipe or 5 s after display off) as well: with the
     *  display off the flag stays (the keeper brings the app back on the
     *  next wake), with the display on the user closed the app and the
     *  flag is dropped. */
    void shutdown();

    /*! Small persisted values (QSettings) for the QML side, e.g. the hike
     *  statistics that must survive the keeper relaunching the app. */
    Q_INVOKABLE QVariant settingValue(const QString &key, const QVariant &def) const;
    Q_INVOKABLE void setSetting(const QString &key, const QVariant &value);

signals:
    void filesChanged();
    void lastTrackPathChanged();
    void batteryPercentChanged();

private slots:
    void onDisplayStatus(const QString &state);

private:
    void updateBattery();

    // keep-alive (see setResumeFlag)
    void startKeeper();
    void connectKeeper();
    void disconnectKeeper();
    void queryDisplayState();
    static QString keeperSocketPath();

    QStringList m_directories;
    QString m_hint;
    QVariantList m_files;
    QSettings m_settings;
    int m_batteryPercent = -1;
    QTimer m_batteryTimer;

    bool m_keepAlive = false;
    bool m_displayOff = false;
    bool m_displayKnown = false;   // a display_status_ind was received
    int m_keeperRetries = 0;
    QTimer m_keeperRetryTimer;
    QLocalSocket *m_keeperSocket = nullptr;
    QProcess m_systemctl;
};