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
 * \brief Tiny keep-alive helper for asteroid-gpxhike, started by the app on demand.
 *
 * AsteroidOS' lipstick closes the topmost application five seconds after
 * the display turns off (compositor.qml delayTimer; the timer is cancelled
 * when the display comes back on in time). While the user is navigating a
 * hike they want the app back immediately on the next wake, without digging
 * through the launcher.
 *
 * The app asks systemd for this helper when navigation starts
 * (systemctl --user start asteroid-gpxhike-keeper) and keeps a connection
 * to its local socket open for as long as it runs. That connection is the
 * "app is alive" signal - no pid polling, no sticky state:
 *
 *  - the app disconnects while the display is off -> lipstick killed it.
 *    Bring it back on the next display-on, provided the resume flag file is
 *    still there (the app removes it on pause and when the navigation page
 *    is left).
 *  - the app disconnects while the display is on -> the user closed the app
 *    (or it crashed): remove a stale resume flag and exit.
 *  - no app connects shortly after start -> nothing to keep, exit.
 *
 * Up to 1.4.1 the daemon was enabled at boot and relaunched the app on
 * every display-on with a resume flag present - including flags left behind
 * by an app the user had closed. It is therefore no longer installed as a
 * boot-time service: it only runs between "navigation started" and
 * "app ended".
 */

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDebug>
#include <QFile>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLoggingCategory>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>

#include "instancepaths.h"

#include <unistd.h>

static QString runtimeDir()
{
    QString dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (dir.isEmpty())
        dir = QStringLiteral("/run/user/") + QString::number(getuid());
    return dir;
}

static QString resumeFlagPath()
{
    return runtimeDir() + QStringLiteral("/asteroid-gpxhike.resume");
}

static QString socketPath()
{
    return runtimeDir() + QStringLiteral("/asteroid-gpxhike.keeper");
}

Q_DECLARE_LOGGING_CATEGORY(lcKeeper)

class Keeper : public QObject
{
    Q_OBJECT

public:
    enum DisplayState { DisplayUnknown, DisplayOn, DisplayOff };

    explicit Keeper(QObject *parent = nullptr)
        : QObject(parent)
    {
        // Grace period for the app's connection: the keeper is only ever
        // started by the app itself (or restarted by systemd after a crash
        // while the app reconnects). Nothing shows up -> nothing to keep.
        m_graceTimer.setSingleShot(true);
        m_graceTimer.setInterval(graceMs);
        connect(&m_graceTimer, &QTimer::timeout, this, &Keeper::onGraceTimeout);

        // Do not launch into the middle of the display transition: a window
        // created while the display is still switching on ends up with the
        // Qt client-side decoration frame (see STATUS.md, wake problem).
        m_relaunchTimer.setSingleShot(true);
        m_relaunchTimer.setInterval(relaunchDelayMs);
        connect(&m_relaunchTimer, &QTimer::timeout, this, &Keeper::onRelaunchTimeout);

        m_server = new QLocalServer(this);
        connect(m_server, &QLocalServer::newConnection, this, &Keeper::onNewConnection);
        if (!listen())
            return;

        const bool connected = QDBusConnection::systemBus().connect(
                    QStringLiteral("com.nokia.mce"),
                    QStringLiteral("/com/nokia/mce/signal"),
                    QStringLiteral("com.nokia.mce.signal"),
                    QStringLiteral("display_status_ind"),
                    this, SLOT(onDisplayStatus(QString)));
        if (!connected) {
            qCWarning(lcKeeper) << "could not subscribe to mce display_status_ind:"
                                << QDBusConnection::systemBus().lastError().message();
        }

        queryDisplayState();
        m_graceTimer.start();
        qCInfo(lcKeeper) << "gpxhike-keeper started, display ="
                         << (m_display == DisplayOn ? "on" : m_display == DisplayOff ? "off" : "unknown")
                         << ", waiting for the app on" << socketPath();
    }

public slots:
    void onDisplayStatus(const QString &state)
    {
        const DisplayState previous = m_display;
        m_display = (state == QLatin1String("on")) ? DisplayOn : DisplayOff;
        if (m_display == previous)
            return;

        qCInfo(lcKeeper) << "display" << (m_display == DisplayOn ? "on" : "off")
                         << (m_relaunchPending ? ", relaunch pending" : "");

        if (m_display == DisplayOn) {
            if (m_relaunchPending)
                m_relaunchTimer.start();
        } else {
            // Never launch onto a dark screen; stay pending until the wake.
            m_relaunchTimer.stop();
        }
    }

private slots:
    void onNewConnection()
    {
        while (m_server->hasPendingConnections()) {
            QLocalSocket *socket = m_server->nextPendingConnection();
            connect(socket, &QLocalSocket::disconnected, this, [this, socket] {
                onSocketDisconnected(socket);
            });
            m_sockets.append(socket);
        }

        if (m_relaunchPending || m_relaunchTimer.isActive()) {
            // The app is alive after all
            m_relaunchPending = false;
            m_relaunchTimer.stop();
        }
        m_graceTimer.stop();
        qCInfo(lcKeeper) << "app connected (" << m_sockets.size() << ")";
    }

    void onGraceTimeout()
    {
        if (m_sockets.isEmpty()) {
            qCInfo(lcKeeper) << "no app connected within" << graceMs << "ms - exiting";
            QCoreApplication::exit(0);
        }
    }

    void onRelaunchTimeout()
    {
        if (!m_relaunchPending || !m_sockets.isEmpty())
            return;
        if (m_display != DisplayOn) {
            m_relaunchTimer.stop();
            return;
        }
        m_relaunchPending = false;

        if (!QFile::exists(resumeFlagPath())) {
            // The app removed the flag before it died (pause) or the user
            // closed it after all: nothing to resume into.
            qCInfo(lcKeeper) << "resume flag gone - not relaunching, exiting";
            QCoreApplication::exit(0);
            return;
        }

        // Only one instance at a time (see singleinstance.cpp): the user
        // may have brought the app back themselves while we were waiting.
        QLocalSocket probe;
        probe.connectToServer(gpxhikeInstanceSocketPath());
        if (probe.waitForConnected(300)) {
            probe.abort();
            qCInfo(lcKeeper) << "an app instance is already running - not starting a second one";
            // It connects to us, or we leave after the grace period.
            m_graceTimer.start();
            return;
        }

        // Launch command of the .desktop file (invoker -> booster). The
        // new instance finds the resume flag, loads the last track and
        // reconnects to this keeper. --single-instance is a no-op on
        // AsteroidOS (see STATUS.md), hence the connection check above.
        const bool started = QProcess::startDetached(QStringLiteral("/usr/bin/asteroid-gpxhike"), {});
        if (!started) {
            qCWarning(lcKeeper) << "could not start asteroid-gpxhike";
            QCoreApplication::exit(1);
            return;
        }
        qCInfo(lcKeeper) << "display on after lipstick closed the app -> relaunched asteroid-gpxhike";
        // Wait for the new instance (track loading, GPS start) before
        // declaring the session over.
        m_graceTimer.start();
    }

private:
    bool listen()
    {
        if (m_server->listen(socketPath()))
            return true;

        // Socket file left behind by a killed keeper, or another keeper
        // is alive (systemd restarted us while the old one was exiting).
        QLocalSocket probe;
        probe.connectToServer(socketPath());
        if (probe.waitForConnected(500)) {
            probe.disconnectFromServer();
            qCInfo(lcKeeper) << "another gpxhike-keeper is already listening on" << socketPath();
            QCoreApplication::exit(0);
            return false;
        }
        QLocalServer::removeServer(socketPath());
        return m_server->listen(socketPath());
    }

    void queryDisplayState()
    {
        // Best effort (the D-Bus policy allows this one for the app user,
        // unlike most other mce requests); without an answer the state
        // stays unknown, which is handled like "display on" (never relaunch
        // blindly). States: "on", "dim", "off".
        QDBusInterface mce(QStringLiteral("com.nokia.mce"),
                           QStringLiteral("/com/nokia/mce/request"),
                           QStringLiteral("com.nokia.mce.request"),
                           QDBusConnection::systemBus());
        const QDBusReply<QString> reply = mce.call(QStringLiteral("get_display_status"), QDBus::Block, 1000);
        if (reply.isValid()) {
            m_display = (reply.value() == QLatin1String("on")) ? DisplayOn : DisplayOff;
        } else {
            qCWarning(lcKeeper) << "get_display_status failed:" << reply.error().message();
        }
    }

    void onSocketDisconnected(QLocalSocket *socket)
    {
        m_sockets.removeAll(socket);
        socket->deleteLater();
        if (!m_sockets.isEmpty())
            return;

        if (m_display == DisplayOff) {
            qCInfo(lcKeeper) << "app gone with the display off (lipstick closed it) - will relaunch on wake";
            m_relaunchPending = true;
        } else {
            qCInfo(lcKeeper) << "app ended with the display on (closed by the user)";
            endSession();
        }
    }

    void endSession()
    {
        // A flag without an app is stale (crash during shutdown): drop it,
        // otherwise the next manual app start would jump into navigation.
        QFile::remove(resumeFlagPath());
        QCoreApplication::exit(0);
    }

    static constexpr int graceMs = 10 * 1000;
    static constexpr int relaunchDelayMs = 1000;

    QLocalServer *m_server = nullptr;
    QList<QLocalSocket *> m_sockets;
    QTimer m_graceTimer;
    QTimer m_relaunchTimer;
    DisplayState m_display = DisplayUnknown;
    bool m_relaunchPending = false;
};

Q_LOGGING_CATEGORY(lcKeeper, "gpxhike.keeper")

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    Keeper keeper;

    return app.exec();
}

#include "keeper.moc"