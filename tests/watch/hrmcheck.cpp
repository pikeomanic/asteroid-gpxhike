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

// HRM chain check for the watch (asteroid-gpxhike 1.7.0, STATUS pitfall 37
// style cross-compile): reads the heart rate sensor through QtSensors --
// the same path the app takes (QHrmSensor -> libqtsensors_sensorfw.so ->
// sensorfwd -> hybris hrm) -- and prints every reading, so it shows
// whether the PPG sensor delivers data at all. Runs without a display.
//
//   hrmcheck [seconds] [mode]      default 20 s
//     mode (none)  start, stop, quit -- the sensor object is leaked (the
//                 way the app does it since 1.7.0-r2)
//     d            start, stop, deleteLater at once
//     a            start, deleteLater while still active
//     w            start, stop, 2 s later deleteLater
//     l            start, quit while still running, object leaked
//     n            never started, deleteLater
//
// A SIGSEGV handler prints module + offset for every frame (dladdr);
// unknown frames are resolved offline against the unstripped libraries
// of the build tree (addr2line), the watch has no debugger.
//
// Build (WSL, SDK):
//   cd /tmp/hrmcheck && cp <repo>/tests/watch/hrmcheck.cpp . && bash -c '
//     . /usr/local/oecore-x86_64/environment-setup-armv7vehf-neon-oe-linux-gnueabi
//     $CXX $CXXFLAGS $LDFLAGS -std=c++17 -rdynamic -o hrmcheck hrmcheck.cpp \
//       -I$SDKTARGETSYSROOT/usr/include -I$SDKTARGETSYSROOT/usr/include/QtCore \
//       -I$SDKTARGETSYSROOT/usr/include/QtSensors -lQt6Sensors -lQt6Core'
// Run on the watch (adb.exe from WSL only with Windows paths: copy the
// binary to /mnt/c/... first):
//   adb push hrmcheck /tmp/hrmcheck && adb shell 'chmod 755 /tmp/hrmcheck;
//     printf "#!/bin/sh\n/tmp/hrmcheck 20 l > /tmp/hrmcheck.log 2>&1\n" > /tmp/hrmcheck.sh;
//     chmod 755 /tmp/hrmcheck.sh;
//     su ceres -c "export XDG_RUNTIME_DIR=/run/user/1000
//     DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus;
//     systemd-run --user --unit=hrm-check --collect /bin/sh /tmp/hrmcheck.sh"'
//   -> adb shell cat /tmp/hrmcheck.log
//
// Measured 13.12.2026 on the Polar M600 ("pike"): sensorfw.hrmsensor is
// found and starts with error 0; a cold sensor reports bpm 0 at +0 s and
// +10 s, the first usable value after 13.4-16.3 s (then every ~2 s, on
// the wrist 95-100 bpm, accuracy Low -> Medium -> High); warm (shortly
// after it ran) the first value comes within 1 s. Destroying a started
// sensor crashes (modes d/a/w: destructor through, then SIGSEGV at the
// `delete d` at the end of QObject::~QObject); never started (n) and never
// destroyed (default, l) exit 0 -- hence the leak in main.cpp.

#include <QCoreApplication>
#include <QDebug>
#include <QElapsedTimer>
#include <QTimer>
#include <QtSensors/qhrmsensor.h>
#include <QtSensors/qsensor.h>

#include <cxxabi.h>
#include <dlfcn.h>
#include <execinfo.h>
#include <cstdio>
#include <signal.h>
#include <unistd.h>

// Where did it crash? Module + offset for every frame (the watch has no
// debugger); exported symbols are named by dladdr, the rest is resolved
// offline against the unstripped libraries of the build tree.
static void crashHandler(int sig)
{
    void *bt[40];
    int n = backtrace(bt, 40);
    fprintf(stderr, "\n*** signal %d, backtrace (%d frames) ***\n", sig, n);
    for (int i = 0; i < n; ++i) {
        Dl_info info;
        if (dladdr(bt[i], &info) && info.dli_fname) {
            fprintf(stderr, "#%02d %s+0x%lx %s+0x%lx\n", i, info.dli_fname,
                    (unsigned long)((char *)bt[i] - (char *)info.dli_fbase),
                    info.dli_sname ? info.dli_sname : "?",
                    (unsigned long)(info.dli_saddr ? (char *)bt[i] - (char *)info.dli_saddr : 0));
        } else {
            fprintf(stderr, "#%02d %p\n", i, bt[i]);
        }
    }
    fflush(stderr);
    _exit(128 + sig);
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    signal(SIGSEGV, crashHandler);
    signal(SIGABRT, crashHandler);
    signal(SIGBUS, crashHandler);
    const QByteArray type(QHrmSensor::sensorType);
    // 2nd argument "d": destroy the sensor inside the running event loop
    // (deleteLater) before quitting -- tells a destructor crash from one at
    // process exit
    const bool teardown = argc > 2 && QByteArray(argv[2]) == "d";
    qDebug().noquote() << "hrmcheck: sensors for" << type << "=" << QSensor::sensorsForType(type)
                       << "| default =" << QSensor::defaultSensorForType(type)
                       << "| teardown =" << teardown;

    QHrmSensor *sensor = new QHrmSensor;
    int n = 0;
    // Milliseconds since start() for every reading (lock-on latency)
    QElapsedTimer clock;
    QObject::connect(sensor, &QSensor::readingChanged, sensor, [&, sensor]() {
        ++n;
        qDebug() << "reading #" << n << "at +" << clock.elapsed() << "ms bpm =" << sensor->reading()->bpm()
                 << "status(int) =" << int(sensor->status());
    });
    QObject::connect(sensor, &QHrmSensor::statusChanged, sensor, [](QHrmSensor::Status s) {
        qDebug() << "status changed (int) =" << int(s) << "(0 NoContact, 1 Unreliable, 2 Low, 3 Medium, 4 High)";
    });
    QObject::connect(sensor, &QSensor::activeChanged, sensor, [sensor]() {
        qDebug() << "active =" << sensor->isActive() << "error =" << sensor->error();
    });
    QObject::connect(sensor, &QObject::destroyed, &app, []() {
        qDebug() << "sensor destroyed -- the destructor came through";
    });

    // Teardown modes (2nd argument): which sequence crashes?
    //   (none) start, stop, quit -- sensor leaked (never destroyed)
    //   d  start, stop, deleteLater at once
    //   a  start, deleteLater while still active
    //   w  start, stop, 2 s later deleteLater
    //   n  never started, deleteLater
    const QByteArray mode = argc > 2 ? QByteArray(argv[2]) : "";
    const int secs = argc > 1 ? QByteArray(argv[1]).toInt() : 20;
    auto quitSoon = [&app, mode]() {
        QTimer::singleShot(500, &app, [mode]() {
            qDebug() << "event loop alive 500 ms after deleteLater -> quitting (mode" << mode << ")";
            QCoreApplication::quit();
        });
    };
    if (mode == "n") {
        QTimer::singleShot(1000, &app, [sensor, quitSoon]() {
            qDebug() << "never started: deleteLater()";
            sensor->deleteLater();
            quitSoon();
        });
    } else if (mode == "a") {
        sensor->start();
        clock.start();
        QTimer::singleShot(secs * 1000, &app, [sensor, quitSoon, secs]() {
            qDebug() << "after" << secs << "s active =" << sensor->isActive() << ": deleteLater() while active";
            sensor->deleteLater();
            quitSoon();
        });
    } else if (mode == "w") {
        sensor->start();
        clock.start();
        QTimer::singleShot(secs * 1000, &app, [sensor, secs, n]() {
            sensor->stop();
            qDebug() << "after" << secs << "s stopped: active =" << sensor->isActive() << "readings =" << n;
        });
        QTimer::singleShot(secs * 1000 + 2000, &app, [sensor, quitSoon]() {
            qDebug() << "2 s after stop: deleteLater()";
            sensor->deleteLater();
            quitSoon();
        });
    } else if (mode == "d") {
        sensor->start();
        clock.start();
        qDebug() << "started: active =" << sensor->isActive() << "error =" << sensor->error();
        QTimer::singleShot(secs * 1000, &app, [sensor, quitSoon, secs, n]() {
            sensor->stop();
            qDebug() << "stopped after" << secs << "s: readings =" << n << "active =" << sensor->isActive()
                     << "-> deleteLater() at once";
            sensor->deleteLater();
            quitSoon();
        });
    } else if (mode == "l") {
        // never destroyed, still running at exit (the leak workaround);
        // Qt 6.11 has no disconnectFromBackend() any more, so "disconnect,
        // then destroy" cannot even be tried
        sensor->start();
        clock.start();
        QTimer::singleShot(secs * 1000, &app, [sensor, secs, n]() {
            qDebug() << "after" << secs << "s: quit with the sensor still active =" << sensor->isActive()
                     << "readings =" << n << "-> object leaked, never destroyed";
            QCoreApplication::quit();
        });
    } else {
        sensor->start();
        clock.start();
        qDebug() << "started: active =" << sensor->isActive() << "error =" << sensor->error();
        QTimer::singleShot(secs * 1000, &app, [sensor, secs, n]() {
            sensor->stop();
            qDebug() << "stopped after" << secs << "s: readings =" << n << "active =" << sensor->isActive()
                     << "-> quit, sensor object leaked (never destroyed)";
            QCoreApplication::quit();
        });
    }
    return app.exec();
}
