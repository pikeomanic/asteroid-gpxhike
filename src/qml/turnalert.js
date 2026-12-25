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

// Turn alert (1.9.0): a short vibration shortly before a marked change of
// the track's main direction -- presumably a junction where the wrong
// path could be taken. Pure functions without Qt, unit tested in
// tests/gpxtest.qml like offtrack.js. main.qml computes the turn points
// ONCE per track (create/findTurns) and asks onFix() with the projected
// position of every fix with evidence.
//
// What is a "marked" change of the main direction (user's words):
//  * The direction BEFORE and AFTER a track point is measured as the
//    bearing over SUSTAIN_M metres of track on either side (a chord), not
//    between neighbouring points. A narrow, winding nature path changes
//    its direction constantly, but its main direction -- the chord over
//    30 m -- stays roughly the same: the windings cancel out. A junction
//    turns the chord in front of and behind it by more than TURN_DEG
//    towards each other: that is a change with staying power.
//  * Neighbouring points around one junction give one turn point (the
//    point with the largest angle), junctions closer than MIN_SEP_M count
//    as one decision.
//  * Turns within SUSTAIN_M of the start or the end of the track are not
//    reported (nothing to sustain there).
// The turn points are sorted by their position along the track.
//
// Alert rule (onFix): the hiker must be on track (<= ON_TRACK_M, see
// offtrack.js -- the caller passes it). A turn point triggers when it
// lies at most AHEAD_M ahead of the position, or was passed between two
// fixes (with the display off a fix comes every 10 s, i.e. every 12-15
// m: the alert then follows a little late, but comes). Each turn point
// alerts once; it re-arms once the hiker is more than REARM_M away from
// it and the step just walked did not cross it (walking back: the
// junction is a decision again). A jump of the projected position
// (continuity lost, switchbacks: more than JUMP_M between two fixes)
// and a phase off the track do not bridge anything: the measurement
// starts anew at the next fix. Battery: nothing of this needs a sensor
// or a higher GPS rate; it is a few comparisons per fix.
// Since 2.2.0 the alert comes AHEAD_M = 12 m before the junction (user's
// wish: 10-15 m, until 1.9.0 it was 5 m).
//
// Next-turn display (2.2.0, user's wish): nextTurn(state, along, onTrack)
// gives the turn point ahead of the position in the direction of travel,
// distanceAhead the metres to it and kindOf the fitting one of six
// symbols (slight / normal / sharp, left or right) -- the navigation
// page shows the symbol with the distance below the accuracy label,
// only while on track with a fix. Since 2.3.0 the row shows the finish
// flag (FINISH) with the distance to the end of the track in the
// direction of travel (goalAhead) when no turn lies ahead any more.
// Reversed tracks (2.0.0) need nothing here: gpx.js turns the track
// around when it is loaded, so along, the turn points, their side and
// the goal all belong to the direction the hiker walks.

var TURN_DEG = 45
var SUSTAIN_M = 30
var AHEAD_M = 12
var REARM_M = 40
var JUMP_M = 60
var MIN_SEP_M = 25

// Next-turn display: a turn point counts as the next one until the
// position is PASSED_M beyond it (shown with 0 m until then) -- GPS
// jitter of a few metres at the junction must not let the display
// flicker between "0 m" and the following turn.
var PASSED_M = 5
// Symbol classes by the turn's angle (magnitude): slight up to
// SLIGHT_MAX_DEG (drawn as ~45 deg), normal up to SHARP_MIN_DEG (~90
// deg), sharp from SHARP_MIN_DEG (clearly more than 90 deg, drawn as
// ~135 deg).
var SLIGHT_MAX_DEG = 67.5
var SHARP_MIN_DEG = 135

// Symbol of the row when no turn lies ahead of the position any more
// (2.3.0, user's wish): the finish flag, with the distance to the end of
// the track in the direction of travel (goalAhead)
var FINISH = "finish"

// State of a loaded track: turn points (sorted by along), the projected
// position of the previous fix and whether we were off track then
function create(segments, lengths) {
    return { turns: (segments && lengths) ? findTurns(segments, lengths) : [],
             prevAlong: NaN, wasOff: false, dir: 1 }
}

// Navigation (re)started or paused: the next fix only sets the
// reference position (no alert bridging the pause); the armed state of
// the turn points stays
function reanchor(state) {
    state.prevAlong = NaN
    state.wasOff = false
}

// Difference a - b wrapped to -180..180
function angDiff(a, b) {
    return ((a - b + 540) % 360) - 180
}

// Bearing from (lat1, lon1) to (lat2, lon2) in degrees clockwise from
// north, in the same local equirectangular picture the map uses
function bearingDeg(lat1, lon1, lat2, lon2) {
    var dy = (lat2 - lat1) * Math.PI / 180 * 6371000
    var dx = (lon2 - lon1) * Math.PI / 180 * 6371000
             * Math.cos((lat1 + lat2) / 2 * Math.PI / 180)
    return (Math.atan2(dx, dy) * 180 / Math.PI + 360) % 360
}

// All vertices as one line with their distance from the start (gaps
// between segments count as legs, as in gpx.js trackLengths)
function _flatten(segments, lengths) {
    var pts = []
    for (var s = 0; s < segments.length; s++) {
        var seg = segments[s]
        for (var i = 0; i < seg.length; i++)
            pts.push({ lat: seg[i].lat, lon: seg[i].lon,
                       along: lengths.start[s] + lengths.cum[s][i] })
    }
    return pts
}

// The point `along` metres from the start of the track (between two
// vertices interpolated on the straight leg; outside: the ends)
function _pointAt(pts, along) {
    var first = pts[0], last = pts[pts.length - 1]
    if (along <= first.along)
        return first
    if (along >= last.along)
        return last
    var lo = 0, hi = pts.length - 1
    while (hi - lo > 1) {
        var mid = (lo + hi) >> 1
        if (pts[mid].along <= along)
            lo = mid
        else
            hi = mid
    }
    var a = pts[lo], b = pts[hi]
    var span = b.along - a.along
    var t = span > 0 ? (along - a.along) / span : 0
    return { lat: a.lat + t * (b.lat - a.lat), lon: a.lon + t * (b.lon - a.lon) }
}

// Turn points of a track (see the header):
//   [ { along: metres from the start, angle: degrees (0..180),
//       dir: +1 right / -1 left in track order, armed: true }, ... ]
function findTurns(segments, lengths) {
    var pts = _flatten(segments, lengths)
    var out = []
    if (pts.length < 3)
        return out
    var total = lengths.total
    // candidates in track order, merged into clusters (one junction)
    var clusters = []
    var cluster = null
    for (var i = 0; i < pts.length; i++) {
        var a = pts[i].along
        if (a < SUSTAIN_M || a > total - SUSTAIN_M)
            continue                      // nothing to sustain before/behind
        var p = _pointAt(pts, a - SUSTAIN_M)
        var q = _pointAt(pts, a + SUSTAIN_M)
        var before = bearingDeg(p.lat, p.lon, pts[i].lat, pts[i].lon)
        var after = bearingDeg(pts[i].lat, pts[i].lon, q.lat, q.lon)
        var diff = angDiff(after, before)
        if (Math.abs(diff) > TURN_DEG) {
            if (cluster && a - cluster.lastAlong <= SUSTAIN_M) {
                if (Math.abs(diff) > cluster.angle) {
                    cluster.along = a
                    cluster.angle = Math.abs(diff)
                    cluster.dir = diff > 0 ? 1 : -1
                }
                cluster.lastAlong = a
            } else {
                if (cluster)
                    clusters.push(cluster)
                cluster = { along: a, angle: Math.abs(diff), dir: diff > 0 ? 1 : -1, lastAlong: a }
            }
        } else if (cluster && a - cluster.lastAlong > SUSTAIN_M) {
            clusters.push(cluster)       // the angle stayed small: junction over
            cluster = null
        }
    }
    if (cluster)
        clusters.push(cluster)
    // junctions close together: one decision, one alert
    for (var j = 0; j < clusters.length; j++) {
        var c = clusters[j]
        if (out.length === 0 || c.along - out[out.length - 1].along > MIN_SEP_M)
            out.push({ along: c.along, angle: c.angle, dir: c.dir, armed: true })
    }
    return out
}

// A fix with evidence: along = projected position (metres from the
// start), onTrack = <= ON_TRACK_M to the track. Returns the turn point
// that was reached or passed (alert!), otherwise null.
function onFix(state, along, onTrack) {
    if (!isFinite(along))
        return null
    var prev = state.prevAlong
    state.prevAlong = along
    if (!onTrack) {
        state.wasOff = true
        return null
    }
    if (state.wasOff || !isFinite(prev)) {
        state.wasOff = false             // back on track / first fix: reference only
        return null
    }
    var delta = along - prev
    if (Math.abs(delta) > JUMP_M)
        return null                      // projection jumped: no bridge
    if (Math.abs(delta) > 0.01)
        state.dir = delta > 0 ? 1 : -1
    var lo = Math.min(prev, along), hi = Math.max(prev, along)
    if (state.dir > 0)
        hi += AHEAD_M
    else
        lo -= AHEAD_M
    var hit = null
    for (var i = 0; i < state.turns.length; i++) {
        var t = state.turns[i]
        var inWindow = t.along >= lo && t.along <= hi
        if (!t.armed) {
            // Far enough away again (and the junction not just passed in
            // this step): a decision again
            if (!inWindow && Math.abs(along - t.along) > REARM_M)
                t.armed = true
            continue
        }
        if (inWindow) {
            t.armed = false
            if (hit === null || Math.abs(t.along - along) < Math.abs(hit.along - along))
                hit = t
        }
    }
    return hit
}

// The turn point ahead of the position `along` in the direction of
// travel (state.dir, set by onFix) for the navigation page's next-turn
// display -- null off the track, without a position, or without a turn
// ahead. A turn point up to PASSED_M behind the position still counts
// as the next one (distanceAhead then gives 0): the display must not
// flicker between "0 m" and the following turn while GPS jitter moves
// the projected position around the junction. Whether the point is
// armed (alert still to come) does not matter here.
function nextTurn(state, along, onTrack) {
    if (!onTrack || !isFinite(along))
        return null
    var turns = state.turns              // sorted by along
    if (state.dir > 0) {
        for (var i = 0; i < turns.length; i++)
            if (turns[i].along > along - PASSED_M)
                return turns[i]
    } else {
        for (var j = turns.length - 1; j >= 0; j--)
            if (turns[j].along < along + PASSED_M)
                return turns[j]
    }
    return null
}

// Metres from the position to the turn point `t` in the direction of
// travel, never negative (a point just passed: 0)
function distanceAhead(state, along, t) {
    return Math.max(0, (t.along - along) * state.dir)
}

// Metres from the position to the end of the track in the direction of
// travel (totalM = its whole length, the same `lengths.total` the turn
// points' along refers to): what the finish flag shows when no turn
// lies ahead any more. Never negative; NaN without a position or
// track.
function goalAhead(state, along, totalM) {
    if (!isFinite(along) || !isFinite(totalM))
        return NaN
    return Math.max(0, state.dir > 0 ? totalM - along : along)
}

// Which of the six symbols fits a turn: `angle` = the turn's angle
// (magnitude 0..180), `side` = -1 left / +1 right RELATIVE to the
// direction of travel (turn.dir * state.dir). Result: slightLeft, left,
// sharpLeft, slightRight, right, sharpRight (TurnIcon.qml).
function kindOf(angle, side) {
    var a = Math.abs(angle)
    var s = side < 0 ? "left" : "right"
    if (a < SLIGHT_MAX_DEG || a >= SHARP_MIN_DEG)
        s = (a < SLIGHT_MAX_DEG ? "slight" : "sharp") + s.charAt(0).toUpperCase() + s.slice(1)
    return s
}
