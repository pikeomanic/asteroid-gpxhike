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

// Recording a track (2.0.0): "Track aufzeichnen" on the track list starts
// a session without a loaded track -- every GPS fix with evidence becomes
// a point of the way, at the end (stop button -> "Ja") the way is written
// as a GPX file (named after the start: date and time) into the track
// folder, and the session goes to asteroid-fitbase as a workout (main.qml,
// FitbaseBridge). Pure helpers without Qt, unit tested in
// tests/gpxtest.qml; main.qml keeps the state as a `property var` and
// REASSIGNS it (like the hike, hike.js).
//
// State (create/begin/fromRecord):
//   { ongoing, startedMs, name, dir, segs, needSeg, lastLat, lastLon, lastMs }
//   segs:    [[ { lat, lon, ele, ms }, ... ], ...]  one <trkseg> per play
//            phase; ele = metres above mean sea level (NaN without a 3D
//            fix), ms = when the fix arrived (Date.now())
//   name:    file name without extension, "yyyy-MM-dd_HHmmss" (local time
//            of the start, sorts chronologically in the list)
//   dir:     the folder the GPX goes to (GpxFileList::recordDir)
//   needSeg: the next point starts a new segment (begin, after a pause,
//            after a fix without evidence, after a GPS jump)
//   lastLat/lastLon/lastMs: the last recorded point (NaN = none): the
//            distance and pace of the next fix are measured from it
//
// Which fixes become points (onFix): only fixes with evidence
// (fixevidence.js, decided by main.qml); a point is stored when the
// position moved at least MIN_M from the last one, or when STILL_MS
// passed without moving (so that a long break shows in the time stamps
// without flooding the file -- a few dozen points an hour instead of
// thousands). A fix faster than MAX_SPEED_MPS (25 km/h) is a GPS jump:
// not recorded, the way starts anew after it. With the display off the
// fixes come every 2 s (main.qml gpsIntervalRecOffMs), i.e. every 2-3 m
// at hiking pace -- still one point per MIN_M.
//
// The record for QSettings (record/parse): everything of the state plus
// the statistics snapshot, the last position and the heart rate course
// (hr.js), so an interrupted recording (app closed by lipstick, reboot)
// is continued ("continue?" at the start) -- like the hike (hike.js).

// Displacement needed for a new point (metres)
var MIN_M = 4
// Without moving: a point this often, so the break shows in the file
var STILL_MS = 60 * 1000
// Faster than this is a GPS jump (same limit as the odometer, stats.js)
var MAX_SPEED_MPS = 7

var EARTH_RADIUS = 6371000

function create()
{
    return { ongoing: false, startedMs: 0, name: "", dir: "",
             segs: [], needSeg: true, lastLat: NaN, lastLon: NaN, lastMs: 0 }
}

function _pad2(n)
{
    return n < 10 ? "0" + n : "" + n
}

// File name (without extension) after the start: local date and time,
// "yyyy-MM-dd_HHmmss" -- e.g. 2026-12-22_130542
function fileNameFor(ms)
{
    var d = new Date(ms)
    return d.getFullYear() + "-" + _pad2(d.getMonth() + 1) + "-" + _pad2(d.getDate())
         + "_" + _pad2(d.getHours()) + _pad2(d.getMinutes()) + _pad2(d.getSeconds())
}

// Only the characters of a file name of ours (a record from the settings
// is trusted that far and no further: no path separators)
function safeName(name)
{
    return String(name).replace(/[^0-9A-Za-z_.-]/g, "")
}

// The recording starts now; the GPX will be <dir>/<name>.gpx
function begin(dir, nowMs)
{
    var rec = create()
    rec.ongoing = true
    rec.startedMs = nowMs
    rec.dir = dir ? String(dir) : ""
    rec.name = fileNameFor(nowMs)
    return rec
}

// A fix with evidence (lat, lon; ele = metres MSL, NaN without altitude;
// ms = when). Returns whether a point was recorded (see the header).
function onFix(rec, lat, lon, ele, ms)
{
    if (!rec.ongoing || !isFinite(lat) || !isFinite(lon) || !isFinite(ms))
        return false
    if (isFinite(rec.lastLat)) {
        var dy = (lat - rec.lastLat) * Math.PI / 180 * EARTH_RADIUS
        var dx = (lon - rec.lastLon) * Math.PI / 180 * EARTH_RADIUS
                 * Math.cos((rec.lastLat + lat) / 2 * Math.PI / 180)
        var d = Math.sqrt(dx * dx + dy * dy)
        var dt = (ms - rec.lastMs) / 1000
        // (dt <= 0 cannot happen with Date.now(); a clock correction is
        // no reason to drop the fix, so the pace is not checked then)
        if (dt > 0 && d / dt > MAX_SPEED_MPS) {
            lostFix(rec)
            return false
        }
        if (d < MIN_M && ms - rec.lastMs < STILL_MS)
            return false
    }
    if (rec.needSeg || rec.segs.length === 0) {
        rec.segs.push([])
        rec.needSeg = false
    }
    rec.segs[rec.segs.length - 1].push({ lat: lat, lon: lon, ele: _num(ele), ms: ms })
    rec.lastLat = lat
    rec.lastLon = lon
    rec.lastMs = ms
    return true
}

// No fix with evidence for a while (reception lost), a pause, or the
// resume after one: the next point starts a new <trkseg> and nothing
// bridges the gap (the distance is not measured across it)
function lostFix(rec)
{
    rec.needSeg = true
    rec.lastLat = NaN
    rec.lastLon = NaN
    rec.lastMs = 0
}

// Number of recorded points
function pointCount(rec)
{
    var n = 0
    if (!rec || !rec.segs)
        return 0
    for (var s = 0; s < rec.segs.length; s++)
        n += rec.segs[s].length
    return n
}

// When the last point was recorded (ms), NaN without points
function lastPointMs(rec)
{
    if (!rec || !rec.segs)
        return NaN
    for (var s = rec.segs.length - 1; s >= 0; s--) {
        var seg = rec.segs[s]
        if (seg.length > 0)
            return seg[seg.length - 1].ms
    }
    return NaN
}

// Metres between the first and the last point (as the crow flies): how
// far the way led from its start (NaN without two points)
function extentM(rec)
{
    var a = null, b = null
    if (!rec || !rec.segs)
        return NaN
    for (var s = 0; s < rec.segs.length; s++) {
        var seg = rec.segs[s]
        if (seg.length === 0)
            continue
        if (!a)
            a = seg[0]
        b = seg[seg.length - 1]
    }
    if (!a || !b || a === b)
        return NaN
    var dy = (b.lat - a.lat) * Math.PI / 180 * EARTH_RADIUS
    var dx = (b.lon - a.lon) * Math.PI / 180 * EARTH_RADIUS
             * Math.cos((a.lat + b.lat) / 2 * Math.PI / 180)
    return Math.sqrt(dx * dx + dy * dy)
}

// The way as GPX 1.1 text: one <trk> named like the file with one
// <trkseg> per play phase, every point with <ele> (when the fix carried
// an altitude) and <time> (ISO 8601, UTC, with milliseconds -- the fixes
// come with 2 Hz, whole seconds would repeat). creator: the <gpx creator>.
// Coordinates with six decimals (about 0.1 m), altitude with one. The
// app's own parser (gpx.js parseGpx) reads the result: a recorded track
// can be walked later like any other.
function toGpx(rec, creator)
{
    function esc(s)
    {
        return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }
    var name = esc(rec.name)
    var out = '<?xml version="1.0" encoding="UTF-8"?>\n'
    out += '<gpx version="1.1" creator="' + esc(creator) + '"'
         + ' xmlns="http://www.topografix.com/GPX/1/1"'
         + ' xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"'
         + ' xsi:schemaLocation="http://www.topografix.com/GPX/1/1'
         + ' http://www.topografix.com/GPX/1/1/gpx.xsd">\n'
    out += '  <metadata>\n    <name>' + name + '</name>\n    <time>'
         + new Date(rec.startedMs).toISOString() + '</time>\n  </metadata>\n'
    out += '  <trk>\n    <name>' + name + '</name>\n'
    for (var s = 0; s < rec.segs.length; s++) {
        var seg = rec.segs[s]
        if (seg.length === 0)
            continue
        out += '    <trkseg>\n'
        for (var i = 0; i < seg.length; i++) {
            var p = seg[i]
            out += '      <trkpt lat="' + p.lat.toFixed(6) + '" lon="' + p.lon.toFixed(6) + '">'
                 + (isFinite(p.ele) ? '<ele>' + p.ele.toFixed(1) + '</ele>' : '')
                 + '<time>' + new Date(p.ms).toISOString() + '</time></trkpt>\n'
        }
        out += '    </trkseg>\n'
    }
    out += '  </trk>\n</gpx>\n'
    return out
}

// Elapsed time of the recording for the display: "0:00", "12:05",
// "1:05:42" (hours only from one hour; "" without a value)
function fmtClock(ms)
{
    if (!isFinite(ms) || ms < 0)
        return ""
    var totalSec = Math.floor(ms / 1000)
    var h = Math.floor(totalSec / 3600)
    var m = Math.floor((totalSec % 3600) / 60)
    var sec = totalSec % 60
    return h > 0 ? h + ":" + _pad2(m) + ":" + _pad2(sec) : m + ":" + _pad2(sec)
}

function _num(v)
{
    // JSON turns NaN into null, and isFinite(null) is true
    return (typeof v === "number" && isFinite(v)) ? v : NaN
}

// The record for QSettings. statsSnapshot = Stats.snapshot() of the
// recording's statistics (the running play interval already included),
// so the record is restored as "paused"; hr = HR.serialize() of the
// recording's heart rate record (optional).
function record(rec, statsSnapshot, position, lastAltMsl, nowMs, hr)
{
    var r = { "startedMs": rec.startedMs, "name": rec.name, "dir": rec.dir,
              "savedAtMs": nowMs, "segs": rec.segs, "stats": statsSnapshot,
              "lastLat": position ? _num(position.lat) : NaN,
              "lastLon": position ? _num(position.lon) : NaN,
              "lastAltMsl": _num(lastAltMsl) }
    if (hr)
        r.hr = hr
    return r
}

// Raw value from QSettings (string or already an object) -> validated
// record or null. Points without usable numbers are dropped, as are
// empty segments; ele null (no altitude) becomes NaN.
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
    if (!rec || typeof rec !== "object")
        return null
    var startedMs = _num(rec.startedMs)
    if (!(startedMs > 0))
        return null
    var name = safeName(typeof rec.name === "string" ? rec.name : "")
    if (name === "")
        name = fileNameFor(startedMs)
    var segs = []
    var a = Array.isArray(rec.segs) ? rec.segs : []
    for (var s = 0; s < a.length; s++) {
        var seg = Array.isArray(a[s]) ? a[s] : []
        var pts = []
        for (var i = 0; i < seg.length; i++) {
            var p = seg[i]
            if (!p || typeof p !== "object")
                continue
            var lat = _num(p.lat), lon = _num(p.lon), ms = _num(p.ms)
            if (!isFinite(lat) || !isFinite(lon) || !isFinite(ms) || ms < 0)
                continue
            pts.push({ lat: lat, lon: lon, ele: _num(p.ele), ms: ms })
        }
        if (pts.length > 0)
            segs.push(pts)
    }
    return { startedMs: startedMs, name: name,
             dir: typeof rec.dir === "string" ? rec.dir : "",
             savedAtMs: _num(rec.savedAtMs), segs: segs,
             stats: (rec.stats && typeof rec.stats === "object") ? rec.stats : null,
             hr: rec.hr,
             lastLat: _num(rec.lastLat), lastLon: _num(rec.lastLon),
             lastAltMsl: _num(rec.lastAltMsl) }
}

// From a persisted record (app start with an unfinished recording):
// paused -- the next point starts a new segment
function fromRecord(rec)
{
    var r = create()
    r.ongoing = true
    r.startedMs = rec.startedMs
    r.name = rec.name
    r.dir = rec.dir
    r.segs = rec.segs
    r.needSeg = true
    return r
}
