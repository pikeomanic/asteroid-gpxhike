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

.pragma library

// Course over ground from successive GPS positions, for the course-up map
// (TrackCanvas.rotationDeg). Pure state, no Qt -- unit tested in
// tests/gpxtest.qml like offtrack.js, stats.js and fixevidence.js.
//
// Why from positions: the MTK HAL delivers the RMC course
// (GPS_LOCATION_HAS_BEARING) and the hybris provider forwards it as
// VelocityChanged, but the geoclue 0.12 master client does not implement
// the Velocity interface ("TODO: implement velocity" in master-provider.c),
// so position.directionValid never becomes true in the app (Qt plugin log
// 12.12.: HorizontalAccuracy/VerticalAccuracy only, no Direction). The
// course is therefore derived from the way covered between fixes.
//
// Rules (see onFix):
//  * A course step needs a minimum displacement from the anchor point
//    (MIN_DIST_M, scaled with the fix accuracy up to MAX_DIST_M): the
//    position jitters by metres, a bearing over a few metres is noise.
//  * Below MIN_SPEED_MPS over that displacement the user is standing (or
//    the position drifts): no course change, new anchor.
//  * A new bearing within TURN_DEG of the current course is smoothed in
//    (SMOOTH share of the difference). A larger deviation is either a turn
//    or an outlier: it is only accepted once the NEXT segment points the
//    same way (within CONFIRM_DEG) -- one bad fix never rotates the map.
//  * Fixes without evidence (fixevidence.js) only re-anchor, so that no
//    segment spans a phase of fake fixes.
// Course in degrees clockwise from north (0 = north, 90 = east); NaN until
// the first accepted displacement. The map is north-up while it is NaN.

var MIN_DIST_M = 10
var MAX_DIST_M = 30
var MIN_SPEED_MPS = 0.5
var SMOOTH = 0.5
var TURN_DEG = 60
var CONFIRM_DEG = 45
// The displayed course only changes by at least this much (no repaints
// for sub-degree noise; the difference accumulates against the shown value)
var QUANTUM_DEG = 2

function create()
{
    return { course: NaN, pending: NaN, anchorLat: NaN, anchorLon: NaN, anchorMs: 0 }
}

// Forgets the anchor (the next fix starts a new segment), keeps the course
function reanchor(h)
{
    h.anchorLat = NaN
    h.anchorLon = NaN
    h.anchorMs = 0
    h.pending = NaN
}

// Difference a - b wrapped to -180..180
function angDiff(a, b)
{
    return ((a - b + 540) % 360) - 180
}

// Bearing from (lat1, lon1) to (lat2, lon2) in degrees clockwise from
// north, in the same local equirectangular picture the map uses
function bearingDeg(lat1, lon1, lat2, lon2)
{
    var dy = (lat2 - lat1) * Math.PI / 180 * 6371000
    var dx = (lon2 - lon1) * Math.PI / 180 * 6371000
             * Math.cos((lat1 + lat2) / 2 * Math.PI / 180)
    return (Math.atan2(dx, dy) * 180 / Math.PI + 360) % 360
}

// Displacement needed for one course step: MIN_DIST_M, with a coarse fix
// up to MAX_DIST_M (two and a half times the accuracy)
function minDistM(accuracy)
{
    if (!isFinite(accuracy) || accuracy <= 0)
        return MIN_DIST_M
    return Math.max(MIN_DIST_M, Math.min(MAX_DIST_M, 2.5 * accuracy))
}

function setAnchor(h, fix)
{
    h.anchorLat = fix.lat
    h.anchorLon = fix.lon
    h.anchorMs = fix.ms
}

// fix: { lat, lon, ms, accuracy, reliable }, ms = receive time in ms.
// Returns the course (NaN = none so far).
function onFix(h, fix)
{
    if (!fix.reliable) {
        reanchor(h)                // no segment across a phase without evidence
        return h.course
    }
    if (!isFinite(h.anchorLat)) {
        setAnchor(h, fix)          // first trusted fix: start of the first segment
        return h.course
    }
    var dy = (fix.lat - h.anchorLat) * Math.PI / 180 * 6371000
    var dx = (fix.lon - h.anchorLon) * Math.PI / 180 * 6371000
             * Math.cos((h.anchorLat + fix.lat) / 2 * Math.PI / 180)
    var d = Math.sqrt(dx * dx + dy * dy)
    if (d < minDistM(fix.accuracy))
        return h.course            // not enough way yet: the anchor stays

    var dt = (fix.ms - h.anchorMs) / 1000
    if (isFinite(dt) && dt > 0 && d / dt < MIN_SPEED_MPS) {
        setAnchor(h, fix)          // standing: drift inside the error circle
        h.pending = NaN
        return h.course
    }

    var b = (Math.atan2(dx, dy) * 180 / Math.PI + 360) % 360
    if (!isFinite(h.course)) {
        h.course = b               // first course: taken as is
        h.pending = NaN
    } else if (Math.abs(angDiff(b, h.course)) <= TURN_DEG) {
        h.course = (h.course + SMOOTH * angDiff(b, h.course) + 360) % 360
        h.pending = NaN
    } else if (isFinite(h.pending)) {
        if (Math.abs(angDiff(b, h.pending)) <= CONFIRM_DEG)
            h.course = b           // confirmed: the hiker really turned
        h.pending = NaN            // else: a single outlier, course unchanged
    } else {
        h.pending = b              // turn or outlier? the next segment decides
    }
    setAnchor(h, fix)
    return h.course
}

// The course to display: `shown` (the value the map currently uses) unless
// the new course is missing or differs from it by at least QUANTUM_DEG.
function display(shown, course)
{
    if (isNaN(course))
        return NaN
    if (isNaN(shown) || Math.abs(angDiff(course, shown)) >= QUANTUM_DEG)
        return course
    return shown
}
