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

// Heart rate record of a hike (1.7.0): one value per minute, kept with
// the hike record (hike.js / main.qml) so it survives an app or watch
// restart and continues when the hike is resumed -- the basis for later
// calculations. Pure helpers without Qt (tests/gpxtest.qml).
//
//  * "Continuous" measurement: every reading of the sensor is fed in
//    (onReading); when the clock crosses into a new minute the average
//    of the minute that just passed is stored.
//  * "Once a minute": the sensor is switched on for a short window
//    every minute and the (single) reading is stored directly
//    (storeSample).
//  * Readings with bpm <= 0 (no skin contact, "accuracy insufficient")
//    and above MAX_BPM (artifacts) never count. Minutes without a
//    reading are skipped.
//  * On pause (end of the play phase) the partial minute is stored too
//    (flush), so the last minutes are not lost; the same happens when
//    the hike record is saved (every 5 minutes, display-off). Goes the
//    play phase on within that minute, the readings that follow are
//    MERGED with the stored part by their number, so the minute keeps
//    its real average.
//
// samples: [{ t: start of the minute (ms), bpm: int, n: readings }],
// ascending. n is the weight of a value (1 for a single once-a-minute
// measurement) and only needed for the merge.

var MODE_CONTINUOUS = "continuous"
var MODE_PER_MINUTE = "perMinute"
var MINUTE_MS = 60 * 1000
// A reading counts as current for this long without a new one
var FRESH_MS_CONTINUOUS = 15 * 1000
var FRESH_MS_PER_MINUTE = 150 * 1000
// Above this a reading is an artifact, not a pulse
var MAX_BPM = 250

function create()
{
    return { mode: MODE_PER_MINUTE, samples: [], acc: null }
}

// Start of the wall-clock minute the moment lies in
function minuteStart(ms)
{
    return Math.floor(ms / MINUTE_MS) * MINUTE_MS
}

// The sample of the minute starting at t, or null
function find(st, t)
{
    for (var i = 0; i < st.samples.length; i++) {
        if (st.samples[i].t === t)
            return st.samples[i]
    }
    return null
}

// Stores the value of the minute starting at t and returns the value the
// minute holds afterwards. A sample of that minute stored before (a
// partial minute, see above) is merged by the number of readings instead
// of being replaced.
function push(st, t, bpm, n)
{
    var old = find(st, t)
    if (old) {
        var total = old.n + n
        old.bpm = Math.round((old.bpm * old.n + bpm * n) / total)
        old.n = total
        return old.bpm
    }
    st.samples.push({ "t": t, "bpm": bpm, "n": n })
    return bpm
}

// Stores the average of the minute currently being accumulated.
// Returns the value the minute holds afterwards (0 = nothing was
// accumulated).
function closeAcc(st)
{
    if (!st.acc)
        return 0
    var stored = 0
    if (st.acc.n > 0)
        stored = push(st, st.acc.t, Math.round(st.acc.sum / st.acc.n), st.acc.n)
    st.acc = null
    return stored
}

// Continuous measurement: one reading of the sensor. The minute being
// accumulated ends with the first reading of the next one (otherwise
// with flush/serialize). Returns the value stored for the minute that
// just ended (0 = none).
function onReading(st, bpm, nowMs)
{
    if (!(bpm > 0) || bpm > MAX_BPM)
        return 0
    st.mode = MODE_CONTINUOUS
    var m = minuteStart(nowMs)
    var stored = 0
    if (st.acc && st.acc.t !== m)
        stored = closeAcc(st)
    if (!st.acc)
        st.acc = { "t": m, "sum": 0, "n": 0 }
    st.acc.sum += bpm
    st.acc.n += 1
    return stored
}

// Once a minute: the measurement of this minute, stored directly.
// Returns the value stored for the minute (0 = rejected).
function storeSample(st, bpm, nowMs)
{
    if (!(bpm > 0) || bpm > MAX_BPM)
        return 0
    st.mode = MODE_PER_MINUTE
    closeAcc(st)
    return push(st, minuteStart(nowMs), Math.round(bpm), 1)
}

// End of a play phase, or saving the hike record: keep the partial
// minute. Returns the value the minute holds afterwards (0 = nothing was
// accumulated).
function flush(st)
{
    return closeAcc(st)
}

// Switch of the measurement rate during the hike: the minute collected
// so far belongs to the old rate and is stored
function setMode(st, mode)
{
    if (st.mode === mode)
        return
    closeAcc(st)
    st.mode = (mode === MODE_CONTINUOUS) ? MODE_CONTINUOUS : MODE_PER_MINUTE
}

// Plain object for JSON persistence (inside the hike record)
function serialize(st)
{
    flush(st)
    return { "mode": st.mode, "samples": st.samples }
}

// Valid record from the hike record, or a fresh one. Invalid samples
// are dropped, the order is restored.
function restore(obj)
{
    var st = create()
    if (!obj || typeof obj !== "object")
        return st
    if (obj.mode === MODE_PER_MINUTE || obj.mode === MODE_CONTINUOUS)
        st.mode = obj.mode
    var a = Array.isArray(obj.samples) ? obj.samples : []
    for (var i = 0; i < a.length; i++) {
        var s = a[i]
        if (!s || typeof s.t !== "number" || !isFinite(s.t) || s.t < 0
                || typeof s.bpm !== "number" || !(s.bpm > 0) || s.bpm > MAX_BPM)
            continue
        var n = (typeof s.n === "number" && isFinite(s.n) && s.n >= 1) ? Math.round(s.n) : 1
        push(st, minuteStart(s.t), Math.round(s.bpm), n)
    }
    st.samples.sort(function(x, y) { return x.t - y.t })
    return st
}

function count(st)
{
    return st.samples.length
}

function latest(st)
{
    return st.samples.length ? st.samples[st.samples.length - 1].bpm : NaN
}

function avg(st)
{
    if (!st.samples.length)
        return NaN
    var sum = 0
    for (var i = 0; i < st.samples.length; i++)
        sum += st.samples[i].bpm
    return sum / st.samples.length
}

// Average over the minutes weighted by their number of readings (a
// continuous minute with 30 readings weighs more than a partial one with
// 2; once a minute every sample weighs the same). The better estimate of
// the heart rate the hike was done at (summary page, 1.8.0).
function avgWeighted(st)
{
    var sum = 0, n = 0
    for (var i = 0; i < st.samples.length; i++) {
        var w = (typeof st.samples[i].n === "number" && st.samples[i].n >= 1) ? st.samples[i].n : 1
        sum += st.samples[i].bpm * w
        n += w
    }
    return n > 0 ? sum / n : NaN
}

/* --- calories (1.8.0): Keytel et al. 2005, the variants without VO2max ---
 *
 * Energy expenditure EE (kJ/min) from the heart rate:
 *   male:    EE = -55.0969 + 0.6309 x HR + 0.1988 x weight(kg) + 0.2017 x age(a)
 *   female:  EE = -20.4022 + 0.4472 x HR - 0.1263 x weight(kg) + 0.07471 x age(a)
 * (J Sports Sci 2005;23(3):289-297; the model without the fitness measure
 * explains 73 % of the variance). Every stored minute of the record stands
 * for one minute at its heart rate; a minute without a reading costs
 * nothing (not worn / measurement off). Minutes that were cut short by a
 * pause count as whole minutes -- at most one per pause.
 */

var KJ_PER_KCAL = 4.184
var SEX_FEMALE = "female"

// Kilocalories of one minute at bpm; 0 for a reading without value, and
// never negative (the male formula turns negative below ~80 bpm with a
// light body)
function kcalPerMinute(bpm, sex, weightKg, ageYears)
{
    if (!(bpm > 0) || !(weightKg > 0) || !(ageYears > 0) || bpm > MAX_BPM)
        return 0
    var kj = (sex === SEX_FEMALE)
             ? -20.4022 + 0.4472 * bpm - 0.1263 * weightKg + 0.07471 * ageYears
             : -55.0969 + 0.6309 * bpm + 0.1988 * weightKg + 0.2017 * ageYears
    return Math.max(0, kj / KJ_PER_KCAL)
}

// Kilocalories of the whole record (one minute per stored value)
function kcal(st, sex, weightKg, ageYears)
{
    var sum = 0
    for (var i = 0; i < st.samples.length; i++)
        sum += kcalPerMinute(st.samples[i].bpm, sex, weightKg, ageYears)
    return sum
}

function max(st)
{
    if (!st.samples.length)
        return NaN
    var m = 0
    for (var i = 0; i < st.samples.length; i++)
        m = Math.max(m, st.samples[i].bpm)
    return m
}

function min(st)
{
    if (!st.samples.length)
        return NaN
    var m = Infinity
    for (var i = 0; i < st.samples.length; i++)
        m = Math.min(m, st.samples[i].bpm)
    return m
}

// Whether the displayed value still counts as current
function isFresh(lastMs, nowMs, mode)
{
    if (!(lastMs > 0))
        return false
    var limit = (mode === MODE_PER_MINUTE) ? FRESH_MS_PER_MINUTE : FRESH_MS_CONTINUOUS
    return nowMs - lastMs <= limit
}

/* --- TRIMP (2.0.0): Banister's training impulse for the workout file --- *
 *
 * The formula of asteroid-fitbase (common/trainingmath.cpp,
 * TrainingMath::trimp), so a hike or a recorded track of this app carries
 * exactly the value fitbase would compute for it:
 *     dHR = (HRexercise - HRrest) / (HRmax - HRrest), clamped to [0, 1]
 *     TRIMP = minutes x dHR x 0.64 x e^(k x dHR), k = 1.92 (male) /
 *             1.67 (female)
 * HRexercise = the pulse-weighted average of the record (avgWeighted),
 * HRmax = 208 - 0.7 x age (prefs.js hrMaxFor), HRrest = the resting heart
 * rate of fitbase's table (main.qml asks FitbaseBridge::restingHrBpm);
 * without one DEFAULT_REST_BPM is used. Whole numbers like fitbase
 * rounds them; NaN without usable heart rates.
 */

var DEFAULT_REST_BPM = 60

function trimp(durationMin, hrAvg, hrRest, hrMax, female)
{
    if (!(durationMin > 0) || !(hrAvg > 0) || !(hrMax > hrRest) || !(hrRest > 0))
        return NaN
    var dhr = (hrAvg - hrRest) / (hrMax - hrRest)
    dhr = Math.max(0, Math.min(1, dhr))
    var k = female ? 1.67 : 1.92
    return Math.round(durationMin * dhr * 0.64 * Math.exp(k * dhr))
}

// The heart rate course for the unified workout file of asteroid-fitbase
// (one value per minute, t = seconds since the start of the session):
// [{ t, bpm }]. hr.js stores its samples by the start of their wall-clock
// minute, which can lie BEFORE startMs when the first Play came in the
// middle of a minute -- such a sample is clamped to t = 0 (fitbase's
// reader drops negative values).
function hrCourse(st, startMs)
{
    var out = []
    if (!st || !isFinite(startMs))
        return out
    for (var i = 0; i < st.samples.length; i++) {
        var t = (st.samples[i].t - startMs) / 1000
        if (t < 0)
            t = 0
        out.push({ "t": t, "bpm": st.samples[i].bpm })
    }
    return out
}
