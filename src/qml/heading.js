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

// Course over ground for the course-up map (TrackCanvas.rotationDeg).
// Pure state, no Qt -- unit tested in tests/gpxtest.qml like offtrack.js,
// stats.js and fixevidence.js.
//
// Two sources, in this order (see onFix):
//  1. The receiver's course (RMC course over ground). It reaches the app:
//     the Qt geoclue plugin subscribes to the PROVIDER's Position and
//     Velocity interfaces directly (service/path from the master's
//     positionProviderChanged); the geoclue master client itself implements
//     no Velocity, but it is bypassed for the data. Journal 13.12.:
//     `receiver course = 100 deg` on nearly every position line. It comes
//     with every fix, so it is smoothed per sample (RECEIVER_SMOOTH).
//     Its speed figure is NOT used as a gate: the Pike's reads 0.0 m/s for
//     minutes while walking slowly and the course was right every time
//     (1.4.14 gated at 0.5 m/s and the map stayed wrong for 2.5 minutes).
//     (1.4.13 wrongly assumed the course never arrives and used positions
//     only -- a walk of about 10 m across a terrace stayed under the
//     threshold and the map never turned.)
//  2. Fallback, while the receiver reports no course: the way covered
//     between fixes. A course step needs a displacement from an anchor
//     (MIN_DIST_M, scaled with the fix accuracy up to MAX_DIST_M): the
//     position jitters by metres, a bearing over a few metres is noise.
//
// Common rules: a new course within TURN_DEG of the current one is smoothed
// in; a larger deviation is either a turn or an outlier and is only
// accepted once the NEXT sample points the same way (within CONFIRM_DEG) --
// one bad sample never rotates the map. A confirmed
// turn is taken as it is (no blending: at ~180 degrees the short way round
// is ambiguous, and the following samples smooth anyway). Fixes without
// evidence (fixevidence.js) only re-anchor. Course in degrees clockwise
// from north (0 = north, 90 = east), NaN until the first accepted sample.
// The map is north-up while it is NaN.

var MIN_DIST_M = 8
var MAX_DIST_M = 30
// Only for the position fallback (way covered): below this speed over the
// displacement the user is standing (or the position drifts). NOT applied to
// the receiver's course: on the Pike its speed figure reads 0.0 m/s for
// minutes while walking slowly, and the course was right every time
// (journal 13.12. 09:25-09:28: 136, 88, 112 deg at 0.0 m/s) -- gating on it
// kept the map pointing the wrong way for 2.5 minutes.
var MIN_SPEED_MPS = 0.5
// Share of a new receiver course within TURN_DEG (comes with every fix,
// 2 Hz): 0.3 = time constant of about one second
var RECEIVER_SMOOTH = 0.3
// Share of a new position bearing (only every MIN_DIST_M metres)
var POS_SMOOTH = 0.5
var TURN_DEG = 50
var CONFIRM_DEG = 50
// The displayed course only changes by at least this much (no repaints
// for sub-degree noise; the difference accumulates against the shown value)
var QUANTUM_DEG = 1

function create()
{
    return { course: NaN, pending: NaN, anchorLat: NaN, anchorLon: NaN, anchorMs: 0,
             source: "none", receiver: NaN }
}

// Forgets the anchor (the next fix starts a new segment), keeps the course
function reanchor(h)
{
    resetAnchor(h)
    h.pending = NaN
}

function resetAnchor(h)
{
    h.anchorLat = NaN
    h.anchorLon = NaN
    h.anchorMs = 0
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

// fix: { lat, lon, ms, accuracy, reliable, course, speed }, ms = receive
// time in ms; course = the receiver's course in degrees (NaN if it reports
// none), speed in m/s (NaN if none). Returns the course (NaN = none so far).
// h.source names the source of the current course ("receiver" or
// "positions"), h.receiver the last receiver sample (for the journal).
function onFix(h, fix)
{
    if (!fix.reliable) {
        reanchor(h)                // no segment across a phase without evidence
        return h.course
    }
    // 1) The receiver's course -- whatever its speed figure says (see
    //    MIN_SPEED_MPS). Standing garbage is caught by the turn
    //    confirmation (two samples agreeing), not by the speed. The anchor
    //    of the fallback is dropped (it would measure from a stale point),
    //    pending stays: a turn may be waiting for its confirmation.
    if (isFinite(fix.course)) {
        h.receiver = fix.course
        if (accept(h, fix.course, RECEIVER_SMOOTH))
            h.source = "receiver"
        resetAnchor(h)
        return h.course
    }
    // 2) Fallback: the way covered since the anchor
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
    if (accept(h, b, POS_SMOOTH))
        h.source = "positions"
    setAnchor(h, fix)
    return h.course
}

// Folds a new course sample b into the state (rules in the header):
// first sample taken as is; within TURN_DEG smoothed with `smooth`; a
// larger deviation only after the next sample confirms it (within
// CONFIRM_DEG), then taken as it is.
// Returns true if the course changed.
function accept(h, b, smooth)
{
    if (!isFinite(h.course)) {
        h.course = b               // first course: taken as is
        h.pending = NaN
        return true
    }
    var diff = angDiff(b, h.course)
    if (Math.abs(diff) <= TURN_DEG) {
        h.course = (h.course + smooth * diff + 360) % 360
        h.pending = NaN
        return true
    }
    if (isFinite(h.pending)) {
        var confirmed = Math.abs(angDiff(b, h.pending)) <= CONFIRM_DEG
        if (confirmed)             // the hiker really turned
            h.course = b
        h.pending = NaN            // else: a single outlier, course unchanged
        return confirmed
    }
    h.pending = b                  // turn or outlier? the next sample decides
    return false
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

// Whether the shown course has to change. NaN aware: NaN === NaN is false
// in JS, so assigning NaN to a NaN property counts as a change for QML
// (1.4.13 logged a "course" line on every fix because of that).
function differs(shown, course)
{
    if (isNaN(shown) || isNaN(course))
        return isNaN(shown) !== isNaN(course)
    return shown !== course
}
