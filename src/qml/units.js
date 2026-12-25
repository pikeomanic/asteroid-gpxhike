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

// Length units of the displays (1.9.0): metric (m / km) or imperial
// (feet / miles -- the usual measures of the English-speaking world, as
// the user chose; the settings page had offered "yd / mi" so far, which
// was never used by a display). Pure formatting without Qt, unit tested
// in tests/gpxtest.qml. Every function takes `imperial` (true/false)
// first; with false the strings are exactly the ones the app showed up
// to 1.8.0 (stats.js / gpx.js formatters).
//
// Imperial rules (hiking watches like Garmin show it the same way):
//  * walked / to go: whole feet below 1000 ft (304.8 m), otherwise
//    miles with two decimals below 10 mi, whole miles above
//  * scale (view radius): feet rounded to 10 up to one mile, then miles
//    with one decimal (whole above 10 mi) -- round values like the
//    metric 5 m raster of the scale label
//  * distance to the track, altitude, ascent/descent, accuracy: whole feet
//  * speed: miles per hour with one decimal ("mph")
//  * distance to the next turn (2.2.0, fmtAhead): whole feet up to
//    300 ft, then the 10 ft raster up to 1000 ft, then miles like
//    walked / to go; metric: whole metres to 100 m, 10 m steps to 1 km,
//    then km with one decimal
// The zoom levels (main.qml: minViewRadius, zoom toggle) are 150 ft and
// 1500 ft: round values that correspond to the metric 50 m / 500 m
// roughly (45.7 m / 457.2 m), as the user wished.

var M_PER_FT = 0.3048
var M_PER_MI = 1609.344
var FT_PER_M = 1 / M_PER_FT
var MI_PER_M = 1 / M_PER_MI
var FT_PER_MI = 5280
var FT_WALKED_LIMIT = 1000      // up to here distances are shown in feet
var MI_PRECISE_LIMIT = 10       // up to here miles get two decimals
var SCALE_FT_STEP = 10          // raster of the scale label in feet
var MI_PER_KM = M_PER_MI / 1000 // km/h -> mph
var ZOOM_NEAR_FT = 150
var ZOOM_FAR_FT = 1500

// Zoom radii (meters) of the automatic zoom's lower limit and of the
// toggle: 50 m / 500 m, or 150 ft / 1500 ft in the imperial units
function zoomNearM(imperial) { return imperial ? ZOOM_NEAR_FT * M_PER_FT : 50 }
function zoomFarM(imperial) { return imperial ? ZOOM_FAR_FT * M_PER_FT : 500 }

// Walked / to go: "3.2 km" | "866 ft" / "1.46 mi" / "23 mi"; "" without value
function fmtKm(imperial, meters) {
    if (!isFinite(meters))
        return ""
    if (!imperial)
        return (meters / 1000).toFixed(1) + " km"
    return _fmtLong(meters)
}

// Scale of the map (view radius): "150 m" (5 m raster) / "1.57 km" /
// "12 km", or "160 ft" (10 ft raster) / "1.5 mi" / "12 mi"; "" without value
function fmtDist(imperial, meters) {
    if (!isFinite(meters))
        return ""
    if (!imperial) {
        if (meters < 1000)
            return (Math.round(meters / 5) * 5) + " m"
        if (meters < 10000)
            return (meters / 1000).toFixed(2) + " km"
        return Math.round(meters / 1000) + " km"
    }
    var ft = meters * FT_PER_M
    if (ft < FT_PER_MI)
        return (Math.round(ft / SCALE_FT_STEP) * SCALE_FT_STEP) + " ft"
    var mi = meters * MI_PER_M
    if (mi < MI_PRECISE_LIMIT)
        return mi.toFixed(1) + " mi"
    return Math.round(mi) + " mi"
}

// Distance to the track: whole metres ("12 m"), whole feet ("33 ft",
// 10 ft raster from 1000 ft on); "" without value
function fmtDistM(imperial, meters) {
    if (!isFinite(meters))
        return ""
    if (!imperial) {
        if (meters < 1000)
            return Math.round(meters) + " m"
        return fmtDist(false, meters)
    }
    var ft = meters * FT_PER_M
    if (ft < FT_WALKED_LIMIT)
        return Math.round(ft) + " ft"
    return (Math.round(ft / SCALE_FT_STEP) * SCALE_FT_STEP) + " ft"
}

// Ascent / descent: "320 m" | "1050 ft"; "" without value
function fmtEle(imperial, meters) {
    if (!isFinite(meters))
        return ""
    return Math.round(imperial ? meters * FT_PER_M : meters) + (imperial ? " ft" : " m")
}

// Altitude: "600 m" | "1969 ft"; "" without value
function fmtAlt(imperial, meters) {
    return fmtEle(imperial, meters)
}

// Horizontal accuracy: "± 5 m" | "± 16 ft"; "" without value
function fmtAcc(imperial, meters) {
    if (!isFinite(meters))
        return ""
    return "± " + Math.round(imperial ? meters * FT_PER_M : meters) + (imperial ? " ft" : " m")
}

// Average speed: "2.8 km/h" | "1.7 mph"; "" without value
function fmtSpeed(imperial, kmh) {
    if (!isFinite(kmh))
        return ""
    if (!imperial)
        return kmh.toFixed(1) + " km/h"
    return (kmh / MI_PER_KM).toFixed(1) + " mph"
}

var AHEAD_FINE_LIMIT_M = 100      // up to here the next turn is in whole metres
var AHEAD_FINE_LIMIT_FT = 300     // ... in whole feet (about 100 m)
var AHEAD_STEP = 10               // raster beyond, in m and in ft

// Distance to the next turn (2.2.0): "56 m" in whole metres up to 100 m,
// then in 10 m steps ("350 m", calm figure at 2 Hz), from 1 km "1.2 km"
// (one decimal like "to go"); imperial "180 ft" / "820 ft" (10 ft steps
// from 300 ft) / "0.85 mi" / "12 mi" like fmtKm; "" without value
function fmtAhead(imperial, meters) {
    if (!isFinite(meters))
        return ""
    if (!imperial) {
        if (meters < AHEAD_FINE_LIMIT_M)
            return Math.round(meters) + " m"
        if (meters < 1000)
            return (Math.round(meters / AHEAD_STEP) * AHEAD_STEP) + " m"
        return (meters / 1000).toFixed(1) + " km"
    }
    var ft = meters * FT_PER_M
    if (ft < AHEAD_FINE_LIMIT_FT)
        return Math.round(ft) + " ft"
    if (ft < FT_WALKED_LIMIT)
        return (Math.round(ft / AHEAD_STEP) * AHEAD_STEP) + " ft"
    var mi = meters * MI_PER_M
    if (mi < MI_PRECISE_LIMIT)
        return mi.toFixed(2) + " mi"
    return Math.round(mi) + " mi"
}

// Feet below the limit, otherwise miles (see the header)
function _fmtLong(meters) {
    var ft = meters * FT_PER_M
    if (ft < FT_WALKED_LIMIT)
        return Math.round(ft) + " ft"
    var mi = meters * MI_PER_M
    if (mi < MI_PRECISE_LIMIT)
        return mi.toFixed(2) + " mi"
    return Math.round(mi) + " mi"
}
