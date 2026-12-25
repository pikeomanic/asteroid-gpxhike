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

#include "singleinstance.h"
#include "instancepaths.h"

#include <QDebug>
#include <QFile>
#include <QLocalSocket>
#include <QThread>

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/file.h>
#include <unistd.h>

// How long the other instance gets: asked to quit, after 3 s SIGTERM,
// after 5 s we go on regardless (it is being torn down by then).
static const int AcquireRetries = 50;           // x 100 ms
static const int AcquireRetryMs = 100;
static const int SigtermAfterRetries = 30;

SingleInstance::SingleInstance(QObject *parent)
    : QObject(parent)
{
    connect(&m_server, &QLocalServer::newConnection, this, &SingleInstance::onNewConnection);
}

bool SingleInstance::acquire()
{
    const QByteArray lockPath = gpxhikeInstanceLockPath().toLocal8Bit();
    m_lockFd = open(lockPath.constData(), O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (m_lockFd < 0) {
        qWarning() << "gpxhike: cannot open the instance lock" << lockPath << strerror(errno)
                   << "- continuing without the single instance guard";
        return true;
    }

    int tries = 0;
    bool asked = false;
    bool signalled = false;
    qint64 otherPid = 0;
    while (flock(m_lockFd, LOCK_EX | LOCK_NB) != 0) {
        if (errno != EWOULDBLOCK) {
            qWarning() << "gpxhike: cannot lock the instance lock" << strerror(errno)
                       << "- continuing without the single instance guard";
            return true;
        }
        if (!asked) {
            asked = true;
            otherPid = readOtherPid();
            qInfo() << "gpxhike: another instance is running (pid" << otherPid << ") - asking it to quit";
            QLocalSocket socket;
            socket.connectToServer(gpxhikeInstanceSocketPath());
            if (socket.waitForConnected(500)) {
                socket.write("quit\n");
                socket.waitForBytesWritten(500);
                socket.disconnectFromServer();
                if (socket.state() != QLocalSocket::UnconnectedState)
                    socket.waitForDisconnected(500);
            } else {
                qInfo() << "gpxhike: the other instance does not answer on"
                        << gpxhikeInstanceSocketPath();
            }
        }
        ++tries;
        if (tries == SigtermAfterRetries && !signalled && otherPid > 1) {
            signalled = true;
            qWarning() << "gpxhike: the other instance is still alive after 3 s - sending SIGTERM to" << otherPid;
            kill(static_cast<pid_t>(otherPid), SIGTERM);
        }
        if (tries >= AcquireRetries) {
            qWarning() << "gpxhike: the other instance did not leave - continuing anyway";
            break;
        }
        QThread::msleep(AcquireRetryMs);
    }

    // We hold the lock (or gave up waiting): from now on it names us.
    if (ftruncate(m_lockFd, 0) == 0) {
        const QByteArray pid = QByteArray::number(getpid()) + "\n";
        if (write(m_lockFd, pid.constData(), static_cast<size_t>(pid.size())) < 0)
            qWarning() << "gpxhike: cannot write the instance pid";
    }
    // The lock file descriptor stays open for the life of the process: the
    // kernel releases the flock when we exit, however we exit.

    // Listen for the next instance's request. The socket file of a dead
    // instance may still be there.
    QLocalServer::removeServer(gpxhikeInstanceSocketPath());
    if (!m_server.listen(gpxhikeInstanceSocketPath()))
        qWarning() << "gpxhike: cannot listen for other instances:" << m_server.errorString();
    return true;
}

qint64 SingleInstance::readOtherPid()
{
    QFile file(gpxhikeInstanceLockPath());
    if (!file.open(QIODevice::ReadOnly))
        return 0;
    return file.readAll().trimmed().toLongLong();
}

void SingleInstance::onNewConnection()
{
    while (m_server.hasPendingConnections()) {
        QLocalSocket *socket = m_server.nextPendingConnection();
        // The other side writes its request and hangs up at once; read
        // everything when the connection ends.
        connect(socket, &QLocalSocket::disconnected, this, [this, socket] {
            if (socket->readAll().contains("quit"))
                emit quitRequested();
            socket->deleteLater();
        });
    }
}
