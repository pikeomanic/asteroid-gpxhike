/*
 * Copyright (C) 2026 Heino Schneider <Pikeomanic@users.noreply.github.com>
 * Copyright (C) 2019 Florent Revest <revestflo@gmail.com>  (asteroid-helloworld template)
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

#include <QtSensors/QHrmSensor>

#include <asteroidapp.h>

#include "gpxfilelist.h"
#include "fitbasebridge.h"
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
    // AsteroidOS, so a second process can start while one is running (a tap
    // on the icon while the app is kept resident across display-off). It
    // asks the running one to quit and waits until that has happened --
    // before any window exists.
    SingleInstance instance;
    instance.acquire();

    QScopedPointer<QQuickView> view(AsteroidApp::createView());

    // Directory listing and small file reading helper for the QML side
    GpxFileList gpxFiles;
    view->rootContext()->setContextProperty("gpxFiles", &gpxFiles);

    // The bridge to asteroid-fitbase (2.0.0): its personal settings (sex,
    // age, weight -- maintained there once for every sports app), its
    // resting heart rate, and the export of finished sessions into the
    // unified workout store (~/.asteroid-workouts).
    FitbaseBridge fitbase;
    view->rootContext()->setContextProperty("fitbase", &fitbase);

    // The watch's PPG sensor for the heart rate measurement (1.7.0). It is
    // created HERE and handed to QML as the context property gpxHrSensor
    // -- not declared in QML (HrmSensor {}) -- and deliberately NEVER
    // deleted: no parent, no smart pointer.
    //
    // Destroying a QHrmSensor that has been started at least once crashes
    // on the watch, with every teardown sequence tried (active, stopped,
    // stopped long ago): the destructor runs through, then SIGSEGV inside
    // QObject::~QObject (measured 13.12.2026 with the cross-compiled
    // hrmcheck harness; Qt 6.11 + sensorfw backend; a never started sensor
    // is harmless). A QML-declared sensor is destroyed by the engine
    // teardown, i.e. at EVERY app exit after the measurement ran -- before
    // the root's Component.onDestruction (persistHike) -- so the app would
    // have died with signal 11 and lost its last save. A context property
    // object is owned by C++: the engine does not touch it, the process
    // exit reclaims it, exit code 0 (verified with the harness: leaked
    // sensor, stopped and still running, both clean).
    //
    // The QML side only binds `active` and reacts to its signals
    // (main.qml: gpxHrSensor).
    QHrmSensor *hrmSensor = new QHrmSensor;
    hrmSensor->setObjectName(QStringLiteral("hrSensor"));
    view->rootContext()->setContextProperty("gpxHrSensor", hrmSensor);

    // A newer instance asked us to make room: leave gracefully (the QML
    // side stops its positioning sources on the way out).
    QObject::connect(&instance, &SingleInstance::quitRequested, app.data(), [app = app.data()] {
        qInfo() << "gpxhike: a new instance asked me to quit - making room";
        app->quit();
    });

    view->setSource(QUrl(QStringLiteral("qrc:/Gpxhike/qml/main.qml")));
    view->resize(app->primaryScreen()->size());
    view->show();

    return app->exec();
}