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

#ifndef GPXHIKE_INSTANCEPATHS_H
#define GPXHIKE_INSTANCEPATHS_H

#include <QString>
#include <QStandardPaths>

#include <unistd.h>

// Paths of the single instance guard of the app.
// "invoker --single-instance" is a no-op on AsteroidOS: the launcher starts
// a second app process even if one is already running (a tap on the icon
// while the app is kept resident across display-off), and lipstick then
// closes the old one in the middle of its GPS work. Hence our own guard.
inline QString gpxhikeRuntimeDir()
{
    QString dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (dir.isEmpty())
        dir = QStringLiteral("/run/user/") + QString::number(getuid());
    return dir;
}

// Local socket of the running app instance: it answers "quit" by leaving
inline QString gpxhikeInstanceSocketPath()
{
    return gpxhikeRuntimeDir() + QStringLiteral("/asteroid-gpxhike.instance");
}

// Lock file held (flock) by the running app instance for its whole life;
// contains its pid
inline QString gpxhikeInstanceLockPath()
{
    return gpxhikeRuntimeDir() + QStringLiteral("/asteroid-gpxhike.instance.lock");
}

#endif