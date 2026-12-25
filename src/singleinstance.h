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

#ifndef GPXHIKE_SINGLEINSTANCE_H
#define GPXHIKE_SINGLEINSTANCE_H

#include <QLocalServer>
#include <QObject>

// Only one instance of the app at a time. The running instance holds an
// flock on the lock file and listens on a local socket; a second instance
// asks it to quit ("quit"), waits for it to leave (3 s, then SIGTERM, 2 s
// more) and only then continues -- so a new instance never appears before
// the old one is gone, and GPS state is handed over cleanly.
class SingleInstance : public QObject
{
    Q_OBJECT

public:
    explicit SingleInstance(QObject *parent = nullptr);

    // Takes the lock (see above). Call before the window is created.
    // Returns false only if the lock could not be taken at all.
    bool acquire();

signals:
    // Another instance asked us to make room: shut down gracefully.
    void quitRequested();

private slots:
    void onNewConnection();

private:
    static qint64 readOtherPid();

    QLocalServer m_server;
    int m_lockFd = -1;
};

#endif