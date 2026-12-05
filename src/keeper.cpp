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

/*!
 * \brief Tiny keep-in-foreground helper for asteroid-gpxhike.
 *
 * AsteroidOS' lipstick closes the topmost application five seconds after
 * the display turns off (compositor.qml delayTimer). While the user is
 * navigating a hike they want the app back immediately on the next wake,
 * without digging through the launcher. This daemon subscribes to MCE's
 * display_status_ind signal on the system bus and, whenever the display
 * turns on while the app has left its resume flag file behind, relaunches
 * asteroid-gpxhike. The app itself clears the flag on resume and removes it
 * whenever navigation stops or the user leaves the navigation page.
 */

#include <QCoreApplication>
#include <QDateTime>
#include <QDBusConnection>
#include <QDBusError>
#include <QDebug>
#include <QFile>
#include <QLoggingCategory>
#include <QProcess>
#include <QStandardPaths>

static QString resumeFlagPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation)
           + QStringLiteral("/asteroid-gpxhike.resume");
}

class Keeper : public QObject
{
    Q_OBJECT

public:
    using QObject::QObject;

public slots:
    void onDisplayStatus(const QString &state)
    {
        if (state != QLatin1String("on"))
            return;

        if (!QFile::exists(resumeFlagPath()))
            return;

        // Avoid double launches when several display-on signals arrive
        const QDateTime now = QDateTime::currentDateTime();
        if (m_lastLaunch.isValid() && m_lastLaunch.msecsTo(now) < 2000)
            return;
        m_lastLaunch = now;

        // invoker --single-instance: brings the still-warm instance back
        // or starts a fresh one, exactly like tapping the launcher icon.
        QProcess::startDetached(QStringLiteral("/usr/bin/asteroid-gpxhike"), {});
        qInfo() << "gpxhike-keeper: display on with resume flag -> relaunching asteroid-gpxhike";
    }

private:
    QDateTime m_lastLaunch;
};

Q_LOGGING_CATEGORY(lcKeeper, "gpxhike.keeper");
int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    Keeper keeper;

    const bool connected = QDBusConnection::systemBus().connect(
                QStringLiteral("com.nokia.mce"),
                QStringLiteral("/com/nokia/mce/signal"),
                QStringLiteral("com.nokia.mce.signal"),
                QStringLiteral("display_status_ind"),
                &keeper, SLOT(onDisplayStatus(QString)));

    if (!connected) {
        qCWarning(lcKeeper) << "could not subscribe to mce display_status_ind:"
                            << QDBusConnection::systemBus().lastError().message();
    } else {
        qCInfo(lcKeeper) << "gpxhike-keeper running, waiting for display-on +"
                            << resumeFlagPath();
    }

    return app.exec();
}

#include "keeper.moc"