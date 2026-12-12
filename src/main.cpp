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
#include <QLocale>
#include <QQmlContext>
#include <QQuickView>
#include <QScopedPointer>
#include <QScreen>
#include <QTranslator>

#include <asteroidapp.h>

#include "gpxfilelist.h"
#include "singleinstance.h"

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(AsteroidApp::application(argc, argv));

    // Translations. AsteroidApp::application() installs a translator for the
    // system locale only (asteroid-gpxhike.<lang>.qm from /usr/share/
    // translations). Our strings are ID based (qsTrId), and without a catalog
    // Qt shows the raw ID ("id-stat-walked"), not the English source text --
    // on a watch set to any language without a catalog (en_GB included, it
    // was the state until 1.4.10). So, like lipstick's LocaleManager: an
    // English fallback catalog first. Translators are searched in reverse
    // order of installation, therefore the locale catalog is installed once
    // more after the fallback: locale wins where it has the ID, English fills
    // the rest, AsteroidApp's own (possibly empty) translator comes last.
    QTranslator *english = new QTranslator(app.data());
    const bool haveEnglish = english->load(QStringLiteral("asteroid-gpxhike.en"),
                                           QStringLiteral("/usr/share/translations"));
    app->installTranslator(english);
    QTranslator *locale = new QTranslator(app.data());
    const bool haveLocale = locale->load(QLocale(), QStringLiteral("asteroid-gpxhike"),
                                         QStringLiteral("."),
                                         QStringLiteral("/usr/share/translations"),
                                         QStringLiteral(".qm"));
    app->installTranslator(locale);
    qInfo() << "gpxhike: translations: locale" << QLocale().name()
            << (haveLocale ? "loaded" : "none") << "- English fallback"
            << (haveEnglish ? "loaded" : "MISSING");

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