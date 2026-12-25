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

// Evidence that a position update is a real GPS fix. Pure logic, no Qt
// (tested headless in tests/gpxtest.qml).
//
// Why the horizontal accuracy alone is not enough (12.12.2026, Polar M600):
// indoors the MTK engine keeps producing "fixes" for hours with a claimed
// accuracy of 2-4 m while the position wanders 20-60 m and the altitude
// +-40 m -- the figure comes from the satellite geometry (DOP) and ignores
// the signal quality. At the same time the satellite picture stood still
// for two hours (1 in use / 12 in view, not a single change). Outdoors in
// clear sky the same receiver showed 12-17 satellites above 20 dBHz and a
// list that changes with every epoch.
//
// A fix therefore counts as evidence only if
//  * the accuracy is plausible (<= MAX_ACCURACY_M),
//  * the satellite picture is fresh (an update within the fix timeout),
//  * at least MIN_SATS satellites have a signal of MIN_SIGNAL or more
//    (a 3D fix needs four satellites with usable signal), and
//  * the satellite picture is alive: it has changed within FROZEN_MS.
.pragma library

var MAX_ACCURACY_M = 50
var MIN_SIGNAL = 20
var MIN_SATS = 4
var FROZEN_MS = 60 * 1000

function signalOf(sat)
{
    var v = sat && sat.signalStrength
    return (v !== undefined && v !== null && isFinite(v)) ? v : 0
}

// The satellite picture reduced to what matters for "has anything changed":
// the sorted, rounded signal strengths of all satellites with signal
function signature(sats)
{
    var v = []
    for (var i = 0; i < sats.length; i++) {
        var s = signalOf(sats[i])
        if (s > 0)
            v.push(Math.round(s))
    }
    v.sort(function(a, b) { return a - b })
    return v.join(",")
}

// Feeds one satellite update into state (kept by the app):
//   { sigMs: time of the last update, changedMs: time the picture last
//     changed, usable: satellites with MIN_SIGNAL, max: strongest signal,
//     count: satellites in the list, sig: last signature }
function satUpdate(state, sats, nowMs)
{
    var sig = signature(sats)
    var usable = 0, max = 0
    for (var i = 0; i < sats.length; i++) {
        var s = signalOf(sats[i])
        if (s > max)
            max = s
        if (s >= MIN_SIGNAL)
            usable++
    }
    state.count = sats.length
    state.usable = usable
    state.max = max
    state.sigMs = nowMs
    if (sig !== state.sig) {
        state.sig = sig
        state.changedMs = nowMs
    }
}

// Host tests only: shorten the "frozen" period.
function setFrozenMs(ms)
{
    FROZEN_MS = ms
}

// acc: horizontal accuracy in metres (NaN = the receiver reports none);
// state: from satUpdate(); freshMs: how old the satellite picture may be
// (the fix timeout). Returns "" when the fix is evidence, else the reason.
function rejectReason(acc, state, nowMs, freshMs)
{
    if (!isFinite(acc) || acc < 0 || acc > MAX_ACCURACY_M)
        return "no usable accuracy"
    if (!state || !(state.sigMs > 0))
        return "no satellite info"
    if (nowMs - state.sigMs > freshMs)
        return "satellite info is stale"
    if (state.usable < MIN_SATS)
        return "only " + state.usable + " satellites with signal"
    if (nowMs - state.changedMs > FROZEN_MS)
        return "satellite picture frozen"
    return ""
}
