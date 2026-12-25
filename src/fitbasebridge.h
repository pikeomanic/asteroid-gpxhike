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

#pragma once

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QVariantList>

/*!
 * \brief The bridge to asteroid-fitbase for the QML side (2.0.0).
 *
 * The pattern of asteroid-workout (its WorkoutSupport):
 *  * Whether asteroid-fitbase is installed (launcher entry or app
 *    library). Then the personal data -- sex, age, body weight -- come
 *    from fitbase's settings, maintained there once for every sports app
 *    (user's wish: not in every app separately); this app's settings
 *    page then only keeps what is its own (units, heart rate measurement
 *    and rate, backpack weight).
 *  * The resting heart rate of fitbase's table for the TRIMP.
 *  * The export of a finished session (a hike on a track or a recorded
 *    track) in the UNIFIED workout data format of the AsteroidOS sports
 *    apps (asteroid-fitbase's common/workouts.h):
 *    ~/.asteroid-workouts/<yyyy-MM-dd>-<HHmmss>-hike.json -- fitbase's
 *    list of workouts and its daily activity read exactly these files.
 *
 * The object is exposed to QML as the "fitbase" context property.
 */
class FitbaseBridge : public QObject
{
    Q_OBJECT

public:
    explicit FitbaseBridge(QObject *parent = nullptr);

    /*! Whether asteroid-fitbase is installed on the watch: its launcher
     *  entry (asteroid-fitbase.desktop in the applications directory) or
     *  its app library (<libdir>/asteroid-fitbase.so) exists. */
    Q_INVOKABLE bool fitbaseInstalled() const;

    /*! Sex, age and body weight from asteroid-fitbase's personal
     *  settings (its common/personalsettings.cpp): QSettings
     *  asteroid/fitbase, keys personal/sex, personal/age,
     *  personal/weight, validated the same way -- sex "female" only when
     *  stored so, otherwise "male"; age 10..100, default 40; weight
     *  20..200, default 75. Returns { "sex": "male"|"female",
     *  "age": int, "weight": int }. */
    Q_INVOKABLE QVariantMap fitbasePersonal() const;

    /*! Resting heart rate (bpm) from asteroid-fitbase's resting heart
     *  rate table (~/.asteroid-fitbase/restinghr.json): the most recent
     *  entry up to today (or the last one when all lie in the future).
     *  0 without a table -- the QML side then uses its default
     *  (hr.js DEFAULT_REST_BPM). */
    Q_INVOKABLE int restingHrBpm() const;

    /*! Writes a finished session in the unified format (format
     *  "asteroid-workout", version 1, app "asteroid-gpxhike", type
     *  "hike") atomically (QSaveFile) into ~/.asteroid-workouts/ (the
     *  directory is created on demand). distanceM < 0, kcal/trimp < 0
     *  and hrAvg/hrMax <= 0 mean "unknown" (null in the document); hr is
     *  a list of { t: seconds since startMs, bpm } maps. Returns the
     *  absolute path of the file, or an empty string on error. */
    Q_INVOKABLE QString writeWorkout(qint64 startMs, qint64 endMs, double durationS,
                                      double distanceM, double kcal, double trimp,
                                      int hrAvg, int hrMax, const QVariantList &hr);
};
