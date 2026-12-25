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

// The user's settings (1.6.0): length units, heart rate / calorie tracking
// with its measurement rate and the personal data for the calorie formula.
// Since 1.7.0 the settings also carry the derived maximum heart rate
// HFmax (hrMaxFor, recalculated by sanitize() -- i.e. whenever the
// settings are saved and at every app start -- and stored with them), and
// zone() gives the colour zone of a heart rate for the display.
// Pure helpers without Qt (tests/gpxtest.qml); main.qml keeps the saved
// settings as a `property var` and persists them as one JSON string in the
// QSettings (survives app and watch restarts). The settings page edits a
// DRAFT copy; "Save" turns the draft into the settings.
//
// Fields and defaults (as requested):
//   unit:     "metric" ("m / km") | "imperial" ("ft / mi" -- feet and miles
//             since 1.9.0; the option said "yd / mi" up to 1.8.0, when no
//             display used it yet. The formatting of every length and
//             speed according to this field lives in units.js), default
//             metric
//   hr:       heart rate / calorie tracking on/off, default off
//   hrMode:   "continuous" | "perMinute", default perMinute (only with hr)
//   sex:      "male" | "female", default male (only with hr)
//   age:      years, default 40 (only with hr)
//   weight:   body weight + equipment in kg, default 75 (only with hr)
//   hrMax:    derived, not edited: HFmax = 208 - 0.7 x age (hrMaxFor)
//   packKg:   (2.0.0) backpack / gear weight in kg, default 10 -- only
//             used while the personal data come from asteroid-fitbase:
//             body weight (fitbase) + packKg go into the calorie formula
//             (totalWeight). Without fitbase "weight" already includes
//             the gear, so packKg is not added there.

var UNIT_METRIC = "metric"
var UNIT_IMPERIAL = "imperial"
var HR_CONTINUOUS = "continuous"
var HR_PER_MINUTE = "perMinute"
var SEX_MALE = "male"
var SEX_FEMALE = "female"

var AGE_MIN = 10
var AGE_MAX = 100
var WEIGHT_MIN = 20
var WEIGHT_MAX = 200
var PACK_MIN = 0
var PACK_MAX = 40

function defaults()
{
    var d = { unit: UNIT_METRIC, hr: false, hrMode: HR_PER_MINUTE,
               sex: SEX_MALE, age: 40, weight: 75, packKg: 10 }
    d.hrMax = hrMaxFor(d.age)
    return d
}

function copy(s)
{
    return { unit: s.unit, hr: s.hr, hrMode: s.hrMode, sex: s.sex, age: s.age, weight: s.weight,
             packKg: s.packKg, hrMax: s.hrMax }
}

// Integer in [lo, hi] (step aligned to lo), def when not a number
function _clampInt(v, lo, hi, step, def)
{
    if (typeof v !== "number" || !isFinite(v))
        return def
    v = Math.round((v - lo) / step) * step + lo
    return Math.max(lo, Math.min(hi, v))
}

// Maximum heart rate (1.7.0, heart rate measurement): HFmax = 208 - 0.7 x
// age (Tanaka), whole bpm. Recalculated by sanitize(), which both
// loadSettings() (app start) and saveSettings() run -- so it always
// follows the age. Stored with the settings so the hike record and the
// display can use it without recomputing.
function hrMaxFor(age)
{
    return Math.round(208 - 0.7 * age)
}

// Colour zone of a heart rate, as a name: "blue", "green", "yellow",
// "red" or "grey" (below all zones, without a reading, without HFmax).
// The zones are given in whole percent of HFmax, the percentage is
// rounded: 58-68 % blue, 69-78 % green, 79-88 % yellow, 89 % and above
// red -- so there is no gap between two zones.
function zone(hr, hrMax)
{
    if (!(hr > 0) || !(hrMax > 0))
        return "grey"
    var pct = Math.round(100 * hr / hrMax)
    if (pct >= 89)
        return "red"
    if (pct >= 79)
        return "yellow"
    if (pct >= 69)
        return "green"
    if (pct >= 58)
        return "blue"
    return "grey"
}

// A valid settings object from anything: missing or garbage fields take
// the default, numbers are clamped, enumerations fall back. Settings
// saved before 2.0.0 have no packKg: the default (10 kg) applies.
function sanitize(obj)
{
    var d = defaults()
    var o = (obj && typeof obj === "object") ? obj : {}
    var s = {
        unit: o.unit === UNIT_IMPERIAL ? UNIT_IMPERIAL : d.unit,
        hr: o.hr === true,
        hrMode: o.hrMode === HR_CONTINUOUS ? HR_CONTINUOUS : d.hrMode,
        sex: o.sex === SEX_FEMALE ? SEX_FEMALE : d.sex,
        age: clampAge(o.age),
        weight: clampWeight(o.weight),
        packKg: _clampInt(o.packKg, PACK_MIN, PACK_MAX, 1, d.packKg)
    }
    s.hrMax = hrMaxFor(s.age)
    return s
}

// Age like the settings page stores it (10..100, default 40). Also used
// for the age that asteroid-fitbase delivers (2.0.0): the same limits as
// fitbase's PersonalSettings.
function clampAge(v)
{
    return _clampInt(v, AGE_MIN, AGE_MAX, 1, 40)
}

// Body weight 20..200 kg, default 75 -- the limits of asteroid-fitbase
function clampWeight(v)
{
    return _clampInt(v, WEIGHT_MIN, WEIGHT_MAX, 1, 75)
}

// The weight for the calorie formula (2.0.0): fitbaseWeightKg > 0 means
// the personal data come from asteroid-fitbase -- its body weight plus
// the backpack / gear weight of these settings (the user's wish: the
// pack is added to the body weight internally). Otherwise the settings'
// "body weight + gear", which already contains everything.
function totalWeight(s, fitbaseWeightKg)
{
    if (!(fitbaseWeightKg > 0))
        return s.weight
    return fitbaseWeightKg + s.packKg
}

// The settings page writes its controls back into a plain object
function applyTo(target, s)
{
    target.unit = s.unit
    target.hr = s.hr
    target.hrMode = s.hrMode
    target.sex = s.sex
    target.age = s.age
    target.weight = s.weight
    target.packKg = s.packKg
}

// Raw value from the QSettings (string or object) -> settings or null
function parse(raw)
{
    if (raw === "" || raw === null || raw === undefined)
        return null
    var obj = raw
    if (typeof raw === "string") {
        try {
            obj = JSON.parse(raw)
        } catch (e) {
            return null
        }
    }
    if (!obj || typeof obj !== "object" || Array.isArray(obj))
        return null
    return sanitize(obj)
}

// For the QSettings
function serialize(s)
{
    return JSON.stringify(sanitize(s))
}

// Whether two settings objects differ in any field
function differs(a, b)
{
    return !a || !b || a.unit !== b.unit || a.hr !== b.hr || a.hrMode !== b.hrMode
            || a.sex !== b.sex || a.age !== b.age || a.weight !== b.weight
            || a.packKg !== b.packKg
}
