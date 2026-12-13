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

// Hike statistics shown on the stats page: a small pure state object (no
// Qt) so that it can be unit tested headlessly (tests/gpxtest.qml), in the
// same style as offtrack.js. main.qml feeds it the projected position along
// the track whenever a new GPS fix arrives and the play/pause state of the
// navigation.
//
// Definitions (as requested):
//  * Everything starts with the first "on track" fix of the hike (<=
//    ON_TRACK_M to the track, see offtrack.js): before that nothing is
//    counted.
//  * walkedM: kilometers walked "according to the nearest track position",
//    i.e. an odometer over the projected track position. Jitter of a few
//    meters is suppressed by a dead band (DEADBAND_M); walking back and
//    forth counts too.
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

var DEADBAND_M = 20
var MIN_ETA_WALKED_M = 50
var MIN_ETA_ELAPSED_MS = 60 * 1000

function create() {
    return { started: false, startAlong: NaN, progress: NaN, refProgress: NaN,
             walkedM: 0, elapsedMs: 0, playSinceMs: NaN }
}

function reset(st) {
    st.started = false
    st.startAlong = NaN
    st.progress = NaN
    st.refProgress = NaN
    st.walkedM = 0
    st.elapsedMs = 0
    st.playSinceMs = NaN
}

// Called with the projected position (meters along the track) of every fix
// that is on track. Starts the statistics at the first one; returns true
// when the statistics just started.
function onTrack(st, progress, playing, nowMs) {
    if (!isFinite(progress))
        return false
    if (!st.started) {
        reset(st)
        st.started = true
        st.startAlong = progress
        st.progress = progress
        st.refProgress = progress
        if (playing)
            st.playSinceMs = nowMs
        return true
    }
    return false
}

// New projected position (meters along the track, NaN if unknown).
function onProgress(st, progress) {
    if (!st.started || !isFinite(progress))
        return
    st.progress = progress
    var d = progress - st.refProgress
    if (Math.abs(d) >= DEADBAND_M) {
        st.walkedM += Math.abs(d)
        st.refProgress = progress
    }
}

// Play state changed (navigation started / paused / page left).
function setPlaying(st, playing, nowMs) {
    if (!st.started)
        return
    if (playing) {
        if (!isFinite(st.playSinceMs))
            st.playSinceMs = nowMs
    } else if (isFinite(st.playSinceMs)) {
        st.elapsedMs += Math.max(0, nowMs - st.playSinceMs)
        st.playSinceMs = NaN
    }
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

// Projected duration of the rest of the hike in milliseconds, based on the
// average speed so far. NaN until there is enough data.
function etaMs(st, totalM, nowMs) {
    var rem = remaining(st, totalM)
    var el = elapsed(st, nowMs)
    if (!isFinite(rem) || st.walkedM < MIN_ETA_WALKED_M || el < MIN_ETA_ELAPSED_MS)
        return NaN
    return rem / (st.walkedM / el)
}

// Plain object for JSON persistence. Restored always as "paused".
function serialize(st) {
    return { started: st.started, startAlong: st.startAlong, progress: st.progress,
             refProgress: st.refProgress, walkedM: st.walkedM, elapsedMs: st.elapsedMs }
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

function restore(obj) {
    var st = create()
    if (!obj || typeof obj !== "object" || obj.started !== true)
        return st
    st.started = true
    st.progress = _num(obj.progress)
    var startAlong = _num(obj.startAlong)
    st.startAlong = isFinite(startAlong) ? startAlong : st.progress
    var refProgress = _num(obj.refProgress)
    st.refProgress = isFinite(refProgress) ? refProgress : st.progress
    var walked = _num(obj.walkedM)
    st.walkedM = walked >= 0 ? walked : 0
    var elapsedMs = _num(obj.elapsedMs)
    st.elapsedMs = elapsedMs >= 0 ? elapsedMs : 0
    return st
}

// Kilometers with one decimal ("3.2 km"); empty string without a value.
function fmtKm(meters) {
    if (!isFinite(meters))
        return ""
    return (meters / 1000).toFixed(1) + " km"
}

// Hours and minutes ("1:45 h"); empty string without a value.
function fmtDuration(ms) {
    if (!isFinite(ms) || ms < 0)
        return ""
    var totalMin = Math.floor(ms / 60000)
    return Math.floor(totalMin / 60) + ":" + ("0" + (totalMin % 60)).slice(-2) + " h"
}