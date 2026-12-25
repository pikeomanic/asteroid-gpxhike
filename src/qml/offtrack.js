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

// Off-track alarm: a small pure state machine (no Qt) so that it can be
// unit tested headlessly (tests/gpxtest.qml). main.qml feeds it the
// distance to the track whenever a new GPS fix arrives and turns the
// returned action into vibration / timer handling.
//
// Rules:
//  * After start or after a pause the monitor only becomes active once we
//    have been "on track" (<= ON_TRACK_M to the nearest point on the
//    track) during the current play phase.
//  * From then on leaving the track (> OFF_TRACK_M) triggers an alarm.
//  * If we are not back on track within REMIND_AFTER_MS a second alarm
//    follows and the watch stops monitoring until we are on track again.
//  * Between 10 m and 15 m nothing changes (hysteresis against GPS jitter).
//  * Distances are evaluated at most every CHECK_INTERVAL_MS (battery).
//  * Evidence: a fix only counts when the receiver reports a horizontal
//    accuracy of at most MAX_ACCURACY_M, and it only raises the alarm when
//    the distance MINUS the accuracy is still beyond OFF_TRACK_M (the error
//    circle lies outside the band). The reminder needs a recent reliable fix
//    (EVIDENCE_MAX_AGE_MS); without reception nothing vibrates.

var ON_TRACK_M = 10
var OFF_TRACK_M = 15
var REMIND_AFTER_MS = 2 * 60 * 1000
var CHECK_INTERVAL_MS = 10 * 1000
var MAX_ACCURACY_M = 50
var EVIDENCE_MAX_AGE_MS = 60 * 1000

// States
var IDLE = 0       // waiting for the first on-track fix of this play phase
var ARMED = 1      // we were on track: watch for leaving it
var ALERTED = 2    // off track, first alarm sent, reminder pending
var RESIGNED = 3   // reminder sent; quiet until we are back on track

// Results of onFix()/onReminder()
var NOTHING = ""
var ARMED_NOW = "armed"     // monitoring just became active
var ALERT = "alert"         // vibrate now, start the reminder timer
var CANCEL = "cancel"       // back on track, stop the reminder timer
var REMIND = "remind"       // second vibration, monitoring paused

function create() {
    return { state: IDLE, lastCheckMs: -1e12, lastDist: NaN, alertedAtMs: 0,
             lastFixMs: -1e12, lastAccuracyM: NaN }
}

// Navigation (re)started, paused or the page was left: forget everything.
function reset(m) {
    m.state = IDLE
    m.lastCheckMs = -1e12
    m.lastDist = NaN
    m.alertedAtMs = 0
    m.lastFixMs = -1e12
    m.lastAccuracyM = NaN
}

// True if the fix may be used as evidence at all: the receiver must report
// a horizontal accuracy (NaN without reception / without a fix) that is not
// too coarse.
function reliable(accuracyM) {
    return isFinite(accuracyM) && accuracyM >= 0 && accuracyM <= MAX_ACCURACY_M
}

// A new GPS fix arrived: dist = meters to the nearest point on the track
// (NaN if it could not be computed), nowMs = Date.now(), accuracyM = the
// fix's horizontal accuracy in meters (see reliable()). Fixes without
// evidence leave the state untouched. The distance is only evaluated every
// CHECK_INTERVAL_MS.
function onFix(m, dist, nowMs, accuracyM) {
    if (!reliable(accuracyM)) {
        m.lastAccuracyM = NaN
        return NOTHING
    }
    m.lastFixMs = nowMs
    m.lastAccuracyM = accuracyM
    if (isFinite(dist))
        m.lastDist = dist
    if (nowMs - m.lastCheckMs < CHECK_INTERVAL_MS)
        return NOTHING
    m.lastCheckMs = nowMs
    return evaluate(m, m.lastDist, nowMs)
}

// The reminder timer fired: if we have not seen the user back on track
// since the alarm, vibrate once more and give up until they return.
// Only with a recent reliable fix: without reception there is no evidence
// that the user is still off track, so nothing vibrates.
function onReminder(m, nowMs) {
    if (m.state !== ALERTED)
        return NOTHING
    m.state = RESIGNED
    if (isFinite(m.lastDist) && m.lastDist <= ON_TRACK_M) {
        // Cannot normally happen (onFix re-arms), but stay consistent.
        m.state = ARMED
        return CANCEL
    }
    if (nowMs - m.lastFixMs > EVIDENCE_MAX_AGE_MS)
        return NOTHING
    return REMIND
}

function evaluate(m, dist, nowMs) {
    if (!isFinite(dist))
        return NOTHING

    switch (m.state) {
    case IDLE:
    case RESIGNED:
        if (dist <= ON_TRACK_M) {
            m.state = ARMED
            return ARMED_NOW
        }
        return NOTHING

    case ARMED:
        // Off track only beyond the fix's error circle
        if (dist - m.lastAccuracyM > OFF_TRACK_M) {
            m.state = ALERTED
            m.alertedAtMs = nowMs
            return ALERT
        }
        return NOTHING

    case ALERTED:
        if (dist <= ON_TRACK_M) {
            m.state = ARMED
            return CANCEL
        }
        return NOTHING
    }
    return NOTHING
}
