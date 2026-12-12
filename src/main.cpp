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

#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickView>
#include <QScopedPointer>
#include <QScreen>

#include <asteroidapp.h>

#include "gpxfilelist.h"
#include "singleinstance.h"

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(AsteroidApp::application(argc, argv));

    // Only one instance at a time: "invoker --single-instance" is a no-op on
    // AsteroidOS, so a second process can start while one is running (keeper
    // relaunch plus a tap on the icon). It asks the running one to quit and
    // waits until that has happened -- before any window exists.
    SingleInstance instance;
    instance.acquire();

    QScopedPointer<QQuickView> view(AsteroidApp::createView());

    // Directory listing and small file reading helper for the QML side
    GpxFileList gpxFiles;
    view->rootContext()->setContextProperty("gpxFiles", &gpxFiles);

    // lipstick closes apps gracefully (swipe, or 5 s after display off):
    // drop the keeper resume flag when the user closed the app.
    QObject::connect(app.data(), &QCoreApplication::aboutToQuit, &gpxFiles, &GpxFileList::shutdown);

    // A newer instance asked us to make room: leave the same graceful way.
    QObject::connect(&instance, &SingleInstance::quitRequested, app.data(), [app = app.data()] {
        qInfo() << "gpxhike: a new instance asked me to quit - making room";
        app->setProperty("gpxhikeReplacing", true);
        app->quit();
    });

    view->setSource(QUrl(QStringLiteral("qrc:/Gpxhike/qml/main.qml")));
    view->resize(app->primaryScreen()->size());
    view->show();

    return app->exec();
}