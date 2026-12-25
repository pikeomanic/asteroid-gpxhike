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

#include "fitbasebridge.h"

#include <QDebug>
#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLibraryInfo>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>

// Same limits as asteroid-fitbase (PersonalSettings / TrainingMath)
static const int AGE_MIN = 10;
static const int AGE_MAX = 100;
static const int AGE_DEFAULT = 40;
static const int WEIGHT_MIN = 20;
static const int WEIGHT_MAX = 200;
static const int WEIGHT_DEFAULT = 75;
static const int MAX_BPM = 250;

FitbaseBridge::FitbaseBridge(QObject *parent)
    : QObject(parent)
{
}

bool FitbaseBridge::fitbaseInstalled() const
{
    // The launcher entry (asteroid-generate-desktop installs it into
    // /usr/share/applications) or the app library the invoker loads
    // (/usr/lib/asteroid-fitbase.so) -- either one means fitbase is on
    // the watch. Resolved on every call (cheap; nothing is cached).
    if (!QStandardPaths::locate(QStandardPaths::ApplicationsLocation,
                                QStringLiteral("asteroid-fitbase.desktop")).isEmpty()) {
        return true;
    }
    return QFile::exists(QLibraryInfo::path(QLibraryInfo::LibrariesPath)
                         + QStringLiteral("/asteroid-fitbase.so"));
}

QVariantMap FitbaseBridge::fitbasePersonal() const
{
    // asteroid-fitbase's personal settings (common/personalsettings.cpp),
    // validated exactly like fitbase does it
    QSettings fitbase(QStringLiteral("asteroid"), QStringLiteral("fitbase"));
    QVariantMap p;
    const QString sex = fitbase.value(QStringLiteral("personal/sex"),
                                      QStringLiteral("male")).toString();
    p.insert(QStringLiteral("sex"),
             sex == QStringLiteral("female") ? QStringLiteral("female")
                                             : QStringLiteral("male"));
    bool ok = false;
    const int age = fitbase.value(QStringLiteral("personal/age"), AGE_DEFAULT).toInt(&ok);
    p.insert(QStringLiteral("age"), ok ? qBound(AGE_MIN, age, AGE_MAX) : AGE_DEFAULT);
    const int weight = fitbase.value(QStringLiteral("personal/weight"), WEIGHT_DEFAULT).toInt(&ok);
    p.insert(QStringLiteral("weight"), ok ? qBound(WEIGHT_MIN, weight, WEIGHT_MAX) : WEIGHT_DEFAULT);
    return p;
}

int FitbaseBridge::restingHrBpm() const
{
    // asteroid-fitbase's resting heart rate table (common/restinghr.cpp):
    // { "version": 1, "days": [ { "date": "yyyy-MM-dd", "bpm": 52 }, ... ] }
    const QString path = QStandardPaths::writableLocation(QStandardPaths::HomeLocation)
                         + QStringLiteral("/.asteroid-fitbase/restinghr.json");
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        qInfo() << "gpxhike: no resting heart rate table of asteroid-fitbase"
                << path << "- the default is used";
        return 0;
    }
    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject())
        return 0;

    const QDate today = QDate::currentDate();
    QDate bestDate, lastDate;
    int best = 0, last = 0;
    const QJsonArray days = doc.object().value(QStringLiteral("days")).toArray();
    for (int i = 0; i < days.size(); i++) {
        const QJsonObject o = days.at(i).toObject();
        const QDate d = QDate::fromString(o.value(QStringLiteral("date")).toString(),
                                           QStringLiteral("yyyy-MM-dd"));
        const int bpm = o.value(QStringLiteral("bpm")).toInt();
        if (!d.isValid() || bpm <= 0 || bpm > MAX_BPM)
            continue;
        // the table is ascending; take the last valid entry anyway
        if (!lastDate.isValid() || d >= lastDate) {
            lastDate = d;
            last = bpm;
        }
        // the most recent entry that is not from the future
        if (d <= today && (!bestDate.isValid() || d >= bestDate)) {
            bestDate = d;
            best = bpm;
        }
    }
    const int result = best > 0 ? best : last;
    if (result > 0)
        qInfo() << "gpxhike: resting heart rate from asteroid-fitbase's table:"
                << result << "bpm (" << (best > 0 ? bestDate.toString(Qt::ISODate)
                                                   : lastDate.toString(Qt::ISODate) + ", from the future") << ")";
    return result;
}

QString FitbaseBridge::writeWorkout(qint64 startMs, qint64 endMs, double durationS,
                                      double distanceM, double kcal, double trimp,
                                      int hrAvg, int hrMax, const QVariantList &hr)
{
    if (startMs <= 0 || endMs < startMs) {
        qWarning() << "gpxhike: workout not written - invalid times" << startMs << endMs;
        return QString();
    }

    // The document of the unified format, version 1 -- field for field as
    // asteroid-fitbase's WorkoutRecord::toJson (common/workouts.cpp), so
    // its reader (WorkoutsPage, daily activity) finds everything where it
    // looks. Unknown values are null.
    QJsonObject root;
    root.insert(QStringLiteral("format"), QStringLiteral("asteroid-workout"));
    root.insert(QStringLiteral("version"), 1);
    root.insert(QStringLiteral("app"), QStringLiteral("asteroid-gpxhike"));
    root.insert(QStringLiteral("type"), QStringLiteral("hike"));
    root.insert(QStringLiteral("startMs"), static_cast<double>(startMs));
    root.insert(QStringLiteral("endMs"), static_cast<double>(endMs));
    root.insert(QStringLiteral("durationS"), durationS);
    root.insert(QStringLiteral("distanceM"), distanceM >= 0.0
                                             ? QJsonValue(distanceM) : QJsonValue::Null);
    root.insert(QStringLiteral("kcal"), kcal >= 0.0
                                           ? QJsonValue(kcal) : QJsonValue::Null);
    root.insert(QStringLiteral("trimp"), trimp >= 0.0
                                            ? QJsonValue(qRound(trimp)) : QJsonValue::Null);
    root.insert(QStringLiteral("hrAvg"), hrAvg > 0 ? QJsonValue(hrAvg) : QJsonValue::Null);
    root.insert(QStringLiteral("hrMax"), hrMax > 0 ? QJsonValue(hrMax) : QJsonValue::Null);

    // Heart rate course: one value per minute, t = seconds since startMs
    QJsonArray hrArr;
    for (int i = 0; i < hr.size(); i++) {
        const QVariantMap s = hr.at(i).toMap();
        bool okT = false, okB = false;
        const double t = s.value(QStringLiteral("t")).toDouble(&okT);
        const int bpm = s.value(QStringLiteral("bpm")).toInt(&okB);
        if (!okT || !okB || !(t >= 0.0) || bpm <= 0 || bpm > MAX_BPM)
            continue;
        QJsonObject o;
        o.insert(QStringLiteral("t"), t);
        o.insert(QStringLiteral("bpm"), bpm);
        hrArr.append(o);
    }
    root.insert(QStringLiteral("hr"), hrArr);

    const QString dirPath = QStandardPaths::writableLocation(QStandardPaths::HomeLocation)
                            + QStringLiteral("/.asteroid-workouts/");
    QDir dir(dirPath);
    if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
        qWarning() << "gpxhike: cannot create" << dir.absolutePath();
        return QString();
    }

    // File name after the start of the session (local time), as
    // asteroid-fitbase's WorkoutRecord::fileName
    const QString name = QDateTime::fromMSecsSinceEpoch(startMs)
                             .toString(QStringLiteral("yyyy-MM-dd-HHmmss"))
                         + QStringLiteral("-hike.json");
    const QString path = dir.filePath(name);

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        qWarning() << "gpxhike: cannot write" << path << file.errorString();
        return QString();
    }
    const QByteArray data = QJsonDocument(root).toJson(QJsonDocument::Indented);
    if (file.write(data) != data.size()) {
        qWarning() << "gpxhike: short write to" << path << file.errorString();
        file.cancelWriting();
        return QString();
    }
    if (!file.commit()) {
        qWarning() << "gpxhike: cannot commit" << path << file.errorString();
        return QString();
    }
    qInfo() << "gpxhike: workout written:" << path;
    return path;
}

