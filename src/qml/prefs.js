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

// The user's settings (1.6.0): length units, heart rate / calorie tracking
// with its measurement rate and the personal data for the calorie formula.
// Pure helpers without Qt (tests/gpxtest.qml); main.qml keeps the saved
// settings as a `property var` and persists them as one JSON string in the
// QSettings (survives app and watch restarts). The settings page edits a
// DRAFT copy; "Save" turns the draft into the settings.
//
// Fields and defaults (as requested):
//   unit:     "metric" ("m / km") | "imperial" ("yd / mi"), default metric
//   hr:       heart rate / calorie tracking on/off, default off
//   hrMode:   "continuous" | "perMinute", default perMinute (only with hr)
//   sex:      "male" | "female", default male (only with hr)
//   age:      years, default 40 (only with hr)
//   weight:   body weight + equipment in kg, default 75 (only with hr)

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

function defaults()
{
    return { unit: UNIT_METRIC, hr: false, hrMode: HR_PER_MINUTE,
             sex: SEX_MALE, age: 40, weight: 75 }
}

function copy(s)
{
    return { unit: s.unit, hr: s.hr, hrMode: s.hrMode, sex: s.sex, age: s.age, weight: s.weight }
}

// Integer in [lo, hi] (step aligned to lo), def when not a number
function _clampInt(v, lo, hi, step, def)
{
    if (typeof v !== "number" || !isFinite(v))
        return def
    v = Math.round((v - lo) / step) * step + lo
    return Math.max(lo, Math.min(hi, v))
}

// A valid settings object from anything: missing or garbage fields take
// the default, numbers are clamped, enumerations fall back.
function sanitize(obj)
{
    var d = defaults()
    var o = (obj && typeof obj === "object") ? obj : {}
    return {
        unit: o.unit === UNIT_IMPERIAL ? UNIT_IMPERIAL : d.unit,
        hr: o.hr === true,
        hrMode: o.hrMode === HR_CONTINUOUS ? HR_CONTINUOUS : d.hrMode,
        sex: o.sex === SEX_FEMALE ? SEX_FEMALE : d.sex,
        age: _clampInt(o.age, AGE_MIN, AGE_MAX, 1, d.age),
        weight: _clampInt(o.weight, WEIGHT_MIN, WEIGHT_MAX, 1, d.weight)
    }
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
}

// Metres -> the display unit of the settings ("m / km" stays metres)
function unitFactor(s)
{
    return s.unit === UNIT_IMPERIAL ? 0.9144 : 1
}
