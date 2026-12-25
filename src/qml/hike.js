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

.pragma library

// The hike (since 1.5.0): starts with the first Play of a track and ends
// only explicitly (stop button on the track list -> "Ja" -> summary). In
// between the app may be closed (lipstick, crash, reboot): the record
// (track, statistics, last position, heart rate course) is persisted by
// main.qml and the next start asks whether to continue the hike. Pure
// helpers without Qt, unit tested in tests/gpxtest.qml. main.qml keeps
// the state as a `property var` and REASSIGNS it (every function returns
// a new object = change signal).

// No hike. reverse (2.0.0): the track is walked the other way round (the
// "reverse" switch of the track list was set when the hike started).
function create()
{
    return { ongoing: false, path: "", name: "", startedMs: 0, reverse: false }
}

// First Play of a track. The hike is named like the start screen shows the
// track: the FILE name without extension (track.fileName), not the <name>
// from inside the GPX (1.5.1, user's wish). reverse: main.qml loaded the
// track reversed for this hike (gpx.js reverseTrack).
function begin(track, nowMs, reverse)
{
    return { ongoing: true, path: track.path, name: nameOfTrack(track), startedMs: nowMs,
             reverse: reverse === true }
}

function nameOfTrack(track)
{
    if (track.fileName)
        return "" + track.fileName
    return "" + (track.name !== undefined ? track.name : "")
}

// From a persisted record (app start with an unfinished hike)
function fromRecord(rec, nowMs)
{
    return { ongoing: true, path: rec.trackPath, name: nameOf(rec),
             startedMs: isFinite(rec.startedMs) && rec.startedMs > 0 ? rec.startedMs : nowMs,
             reverse: rec.reverse === true }
}

// Name of a record's track: always derived from the path (file name without
// extension, like the start screen) -- the stored trackName is only for the
// journal, so records of older versions (GPX <name>) show the right name too.
function nameOf(track)
{
    var p = "" + track.trackPath
    return p.substring(p.lastIndexOf("/") + 1).replace(/\.(gpx|GPX)$/, "")
}

// Finite number or NaN (JSON turns NaN into null, and isFinite(null) is true)
function num(v)
{
    return (typeof v === "number" && isFinite(v)) ? v : NaN
}

// The record for QSettings. statsSnapshot = Stats.snapshot() (the running
// play interval already included), so the record is restored as "paused".
// hr (1.7.0) = HR.serialize() of the heart rate record (one value per
// minute), optional: records of older versions simply have no "hr".
// reverse (2.0.0): whether the track was loaded reversed for this hike.
function record(h, statsSnapshot, position, lastAltMsl, nowMs, hr)
{
    var rec = { "trackPath": h.path, "trackName": h.name, "startedMs": h.startedMs,
                "savedAtMs": nowMs, "stats": statsSnapshot, "reverse": h.reverse === true,
                "lastLat": position ? num(position.lat) : NaN,
                "lastLon": position ? num(position.lon) : NaN,
                "lastAltMsl": num(lastAltMsl) }
    if (hr)
        rec.hr = hr
    return rec
}

// Raw value from QSettings (string or already an object) -> record or null.
// Normalises the optional numbers (null from JSON -> NaN). The heart
// rate record ("hr", 1.7.0) is taken over unchecked: main.qml hands it
// to HR.restore(), which validates it. Records of versions before 2.0.0
// carry no "reverse": they were walked in track order.
function parse(raw)
{
    if (raw === "" || raw === null || raw === undefined)
        return null
    var rec = raw
    if (typeof raw === "string") {
        try {
            rec = JSON.parse(raw)
        } catch (e) {
            return null
        }
    }
    if (!rec || typeof rec !== "object" || typeof rec.trackPath !== "string" || rec.trackPath === "")
        return null
    rec.startedMs = num(rec.startedMs)
    rec.lastLat = num(rec.lastLat)
    rec.lastLon = num(rec.lastLon)
    rec.lastAltMsl = num(rec.lastAltMsl)
    rec.reverse = rec.reverse === true
    return rec
}

// Duration for the summary: the play time of the statistics (as on the
// stats page) once they started, otherwise the wall time since the first
// Play (nothing was on track yet).
function durationMs(h, stats, statsElapsedMs, nowMs)
{
    if (stats.started && isFinite(statsElapsedMs))
        return statsElapsedMs
    return Math.max(0, nowMs - (isFinite(h.startedMs) ? h.startedMs : nowMs))
}
