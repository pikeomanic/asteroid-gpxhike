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

// Hike statistics shown on the stats page and the summary: a small pure
// state object (no Qt) so that it can be unit tested headlessly
// (tests/gpxtest.qml), in the same style as offtrack.js. main.qml feeds
// it every GPS fix with evidence (projected position along the track,
// coordinate, accuracy) and the play/pause state of the navigation.
//
// Definitions:
//  * Everything starts with the first "on track" fix of the hike (<=
//    ON_TRACK_M to the track, see offtrack.js): before that nothing is
//    counted.
//  * walkedM (1.9.0): the distance REALLY walked -- an odometer over the
//    GPS positions, no longer over the projected track position (until
//    1.8.0: metres along the track with a 20 m dead band, i.e. the
//    theoretical distance of the tour). Detours beside the track count,
//    walking back and forth counts. GPS noise does not inflate it: a step
//    only counts once the position is ODOM_MIN_M from the last counted
//    point (with a coarse fix up to ODOM_MAX_M, see odomStepM), and only
//    at a plausible pace: slower than ODOM_MIN_SPEED_MPS over that way
//    means standing (drift inside the error circle), faster than
//    ODOM_MAX_SPEED_MPS a GPS jump -- neither counts, the measurement
//    starts anew at that fix. The way is cut short by at most one step at
//    the end of a walk and in tight bends (a few metres).
//  * eleUp/eleDown (1.9.0): the ascent/descent ("Höhenmeter") really
//    walked, with the threshold method of gpx.js elevationFrom (a change
//    only counts once it exceeds the threshold from the last counted
//    level). Source: the <ele> profile of the track at the projected
//    position of every fix (gpx.js elevationAt) -- NOT the GPS altitude,
//    which wobbles by several metres per fix and would blow up the
//    figures even with a 10 m threshold. Walking the same way back counts
//    again; the figure is NaN for a track without elevation data
//    ("--"). eleRef is the last counted level, eleLast the last sample:
//    elevationDone() adds what is left between them, so that up - down is
//    the net height difference of the way walked. When the projected
//    position jumps (switchbacks, continuity lost, ELE_JUMP_M) or the
//    track has no elevation there, the measurement starts anew at the new
//    level. (Until 1.8.0 the summary showed the elevation of the SECTION
//    covered on the track, min/max of start and end position -- which
//    misses every way walked twice.)
//  * elapsedMs: sum of the time in play mode since the first on-track fix
//    (pauses do not count).
//  * startAlong: track position of the first on-track fix, chosen as the
//    earliest track position within the on-track radius (round tours: the
//    start instead of the goal, which is the same place).
//  * remaining: track length from the current projected position to the end
//    of the track ("to the goal"), never more than the length from the
//    start on: everything before the first on-track position is not part
//    of the hike.
//  * ETA: remaining / average speed so far (walked / elapsed), only once
//    both are meaningful.

// Odometer over the GPS positions
var ODOM_MIN_M = 8             // displacement needed for one counted step
var ODOM_MAX_M = 30            // ... with a coarse fix at most
var ODOM_ACC_FACTOR = 2.5      // ... two and a half times the accuracy
var ODOM_MIN_SPEED_MPS = 0.3   // below: standing (1.1 km/h), drift
var ODOM_MAX_SPEED_MPS = 7     // above: a GPS jump (25 km/h), no hiker
// Elevation accumulation
var ELE_THRESHOLD_M = 10       // same value as gpx.js (main.qml passes it)
var ELE_JUMP_M = 60            // projected position jumped: no continuity

var MIN_ETA_WALKED_M = 50
var MIN_ETA_ELAPSED_MS = 60 * 1000

function create() {
    return { started: false, startAlong: NaN, progress: NaN,
             walkedM: 0, elapsedMs: 0, playSinceMs: NaN,
             anchorLat: NaN, anchorLon: NaN, anchorMs: 0,
             eleUp: NaN, eleDown: NaN, eleRef: NaN, eleLast: NaN }
}

function reset(st) {
    st.started = false
    st.startAlong = NaN
    st.progress = NaN
    st.walkedM = 0
    st.elapsedMs = 0
    st.playSinceMs = NaN
    reanchor(st)
    st.eleUp = NaN
    st.eleDown = NaN
    st.eleRef = NaN
    st.eleLast = NaN
}

// The next fix starts a new measured segment of the way (nothing is
// counted up to it): after a pause, after a fix without evidence, at the
// start of the statistics
function reanchor(st) {
    st.anchorLat = NaN
    st.anchorLon = NaN
    st.anchorMs = 0
}

function setAnchor(st, lat, lon, nowMs) {
    st.anchorLat = lat
    st.anchorLon = lon
    st.anchorMs = nowMs
}

// Displacement needed for one counted step: ODOM_MIN_M, with a coarse fix
// up to ODOM_MAX_M (two and a half times the accuracy, like heading.js)
function odomStepM(accuracy) {
    if (!isFinite(accuracy) || accuracy <= 0)
        return ODOM_MIN_M
    return Math.max(ODOM_MIN_M, Math.min(ODOM_MAX_M, ODOM_ACC_FACTOR * accuracy))
}

// Called with the projected position (meters along the track) of the
// first on-track fix. Starts the statistics there; returns true. Further
// calls (the first on-track fix of a later play phase) change nothing.
function onTrack(st, progress, playing, nowMs) {
    if (!isFinite(progress) || st.started)
        return false
    reset(st)
    st.started = true
    st.startAlong = progress
    st.progress = progress
    if (playing)
        st.playSinceMs = nowMs
    return true
}

// Projected position (meters along the track) of a fix, with the
// elevation there (metres; NaN without data -- a track without <ele> or
// a position too far from the track). Feeds the ascent/descent walked so
// far (see the header). thresholdM: gpx.js ELE_THRESHOLD_M by default.
function onProgress(st, along, ele, thresholdM) {
    if (!st.started || !isFinite(along))
        return
    var jump = !isFinite(st.progress) || Math.abs(along - st.progress) > ELE_JUMP_M
    st.progress = along
    if (jump || !isFinite(ele)) {
        // No continuous way from the last sample: start anew at this level
        _eleStart(st, ele)
        return
    }
    st.eleLast = ele
    if (!isFinite(st.eleRef)) {
        _eleStart(st, ele)
        return
    }
    var t = (thresholdM !== undefined && isFinite(thresholdM)) ? Math.max(0, thresholdM) : ELE_THRESHOLD_M
    var d = ele - st.eleRef
    if (d >= t) {
        st.eleUp += d
        st.eleRef = ele
    } else if (d <= -t) {
        st.eleDown += -d
        st.eleRef = ele
    }
}

// First sample (or a new start after a jump): the level of reference. A
// finite sample switches the figures from NaN ("--") to 0 / 0.
function _eleStart(st, ele) {
    st.eleRef = ele
    st.eleLast = ele
    if (isFinite(ele) && !isFinite(st.eleUp)) {
        st.eleUp = 0
        st.eleDown = 0
    }
}

// Ascent and descent walked so far, including what is left between the
// last counted level and the last sample (up - down = net height
// difference of the way). NaN without elevation data.
function elevationDone(st) {
    if (!isFinite(st.eleUp) || !isFinite(st.eleDown))
        return { "up": NaN, "down": NaN }
    var up = st.eleUp, down = st.eleDown
    if (isFinite(st.eleLast) && isFinite(st.eleRef)) {
        var rest = st.eleLast - st.eleRef
        if (rest > 0)
            up += rest
        else
            down += -rest
    }
    return { "up": up, "down": down }
}

// A fix with evidence while the statistics run: the way covered since the
// last counted point (see the header). Returns the metres counted (0 if
// the fix only moved the anchor). accuracy: the fix's horizontal
// accuracy in metres (NaN = not reported), nowMs: Date.now().
function onPosition(st, lat, lon, accuracy, nowMs) {
    if (!st.started || !isFinite(lat) || !isFinite(lon))
        return 0
    if (!isFinite(st.anchorLat)) {
        setAnchor(st, lat, lon, nowMs)    // first fix: start of the first segment
        return 0
    }
    var dy = (lat - st.anchorLat) * Math.PI / 180 * 6371000
    var dx = (lon - st.anchorLon) * Math.PI / 180 * 6371000
             * Math.cos((st.anchorLat + lat) / 2 * Math.PI / 180)
    var d = Math.sqrt(dx * dx + dy * dy)
    if (d < odomStepM(accuracy))
        return 0                         // not enough way yet: the anchor stays
    var dt = (nowMs - st.anchorMs) / 1000
    var speed = dt > 0 ? d / dt : Infinity
    if (speed < ODOM_MIN_SPEED_MPS || speed > ODOM_MAX_SPEED_MPS) {
        setAnchor(st, lat, lon, nowMs)   // standing (drift) or a GPS jump: measure from here
        return 0
    }
    st.walkedM += d
    setAnchor(st, lat, lon, nowMs)
    return d
}

// Play state changed (navigation started / paused / page left). After a
// pause the way starts anew: the position may be anywhere meanwhile.
function setPlaying(st, playing, nowMs) {
    if (!st.started)
        return
    if (playing) {
        if (!isFinite(st.playSinceMs)) {
            st.playSinceMs = nowMs
            reanchor(st)
        }
    } else if (isFinite(st.playSinceMs)) {
        st.elapsedMs += Math.max(0, nowMs - st.playSinceMs)
        st.playSinceMs = NaN
    }
}

// No fix with evidence for a while (the way is not observed): the next
// fix must not bridge that gap.
function lostPosition(st) {
    reanchor(st)
}

function elapsed(st, nowMs) {
    var e = st.elapsedMs
    if (isFinite(st.playSinceMs))
        e += Math.max(0, nowMs - st.playSinceMs)
    return e
}

// Meters still to walk along the track from the current projected position
// to its end, capped at the distance from the hike's start to the end (the
// part of the track before the first on-track position never counts);
// NaN without a position.
function remaining(st, totalM) {
    if (!st.started || !isFinite(st.progress))
        return NaN
    var fromStart = Math.max(0, totalM - (isFinite(st.startAlong) ? st.startAlong : 0))
    return Math.min(fromStart, Math.max(0, totalM - st.progress))
}

// "To go" for the display (1.8.0-r2): remaining(), and until the statistics
// start (no on-track fix yet) or without a position the whole track
// length -- the tour lies completely ahead then (user's wish). NaN only
// without a track.
function remainingOrTotal(st, totalM) {
    var r = remaining(st, totalM)
    if (isFinite(r))
        return r
    return isFinite(totalM) ? Math.max(0, totalM) : NaN
}

// Projected duration of the rest of the hike in milliseconds, based on the
// average speed so far. NaN until there is enough data.
function etaMs(st, totalM, nowMs) {
    var rem = remaining(st, totalM)
    var el = elapsed(st, nowMs)
    if (!isFinite(rem) || st.walkedM < MIN_ETA_WALKED_M || el < MIN_ETA_ELAPSED_MS)
        return NaN
    return rem / (st.walkedM / el)
}

// Plain object for JSON persistence (NaN becomes null there). The anchor
// is not part of it: after a restore the next fix starts the measurement
// anew. Restored always as "paused".
function serialize(st) {
    return { started: st.started, startAlong: st.startAlong, progress: st.progress,
             walkedM: st.walkedM, elapsedMs: st.elapsedMs,
             eleUp: st.eleUp, eleDown: st.eleDown, eleRef: st.eleRef, eleLast: st.eleLast }
}

// Like serialize(), but the running play interval is added to elapsedMs:
// a snapshot for the hike record (hike.js) taken while navigating, so that
// closing the app loses nothing of the duration.
function snapshot(st, nowMs) {
    var s = serialize(st)
    if (isFinite(st.playSinceMs))
        s.elapsedMs += Math.max(0, nowMs - st.playSinceMs)
    return s
}

function _num(v) {
    // JSON turns NaN into null, and isFinite(null) is true
    return (typeof v === "number" && isFinite(v)) ? v : NaN
}

// Records of versions up to 1.8.0 carry no elevation figures (eleUp NaN
// then: the summary falls back to the section on the track) and instead
// a refProgress of the old dead-band odometer (ignored).
function restore(obj) {
    var st = create()
    if (!obj || typeof obj !== "object" || obj.started !== true)
        return st
    st.started = true
    st.progress = _num(obj.progress)
    var startAlong = _num(obj.startAlong)
    st.startAlong = isFinite(startAlong) ? startAlong : st.progress
    var walked = _num(obj.walkedM)
    st.walkedM = walked >= 0 ? walked : 0
    var elapsedMs = _num(obj.elapsedMs)
    st.elapsedMs = elapsedMs >= 0 ? elapsedMs : 0
    st.eleUp = _num(obj.eleUp)
    st.eleDown = _num(obj.eleDown)
    st.eleRef = _num(obj.eleRef)
    st.eleLast = _num(obj.eleLast)
    // half a record (older versions wrote nothing of it): no figures
    if (!(isFinite(st.eleUp) && isFinite(st.eleDown))) {
        st.eleUp = NaN
        st.eleDown = NaN
        st.eleRef = NaN
        st.eleLast = NaN
    }
    return st
}

// Hours and minutes ("1:45 h"); empty string without a value.
function fmtDuration(ms) {
    if (!isFinite(ms) || ms < 0)
        return ""
    var totalMin = Math.floor(ms / 60000)
    return Math.floor(totalMin / 60) + ":" + ("0" + (totalMin % 60)).slice(-2) + " h"
}

// Average speed so far in km/h: distance walked / time elapsed (the play
// time of the statistics, pauses excluded). NaN until both are known.
// The unit of the display is a matter of units.js (fmtSpeed).
function speedKmh(st, nowMs) {
    if (!st.started)
        return NaN
    var el = elapsed(st, nowMs)
    if (!(el > 0))
        return NaN
    return st.walkedM * 3600 / el
}
