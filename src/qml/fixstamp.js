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

// Stale fix rule of main.qml (onPositionChanged), pure for the logic
// test (tests/gpxtest.qml) like fixevidence.js.
//
// The plugin replays its cached last known position when the source
// starts, and a receiver without reception does not produce new data
// either: such a fix can be hours old (last hike) and must neither be
// shown nor count as "on track" for the alarm. Dropped:
//  * "old": older than maxAgeMs (2 min) by the system clock
//  * "older": an older timestamp than the last accepted fix
//  * "repeat": the same second and the very same position (fixes come
//    with 2 Hz but whole-second timestamps; a second fix within the
//    second is fine as long as it is a new position)
//
// Clocks (2.3.0): the HAL stamps its fixes with mktime() on the NMEA's
// UTC fields in the provider's zone -- on the Polar M600 every fix of a
// session came 1 h (2 h in summer) AHEAD of the system clock, i.e. not
// on it ("foreign"). That is harmless as long as all stamps share that
// clock (the ordering works). But a fresh fix must never be dropped
// because the stamps changed their clock: when the last accepted fix
// was foreign and this one agrees with the system clock but is "older"
// than that one, it is fresh by the system clock -- accepted, and the
// ordering anchor moves with it (the provider r10 takes the system
// clock for implausible stamps; this is the app's own safety net).

// Whether a fix's timestamp is NOT on the system clock: more than
// maxAgeMs ahead of it (behind is "old" anyway)
function foreign(fixMs, nowMs, maxAgeMs) {
    return isFinite(fixMs) && (nowMs - fixMs) < -maxAgeMs
}

// "" = accept; otherwise "old", "older" or "repeat". last = the last
// accepted fix { ts, lat, lon, foreign } or null (none so far).
function reason(fixMs, nowMs, last, lat, lon, maxAgeMs) {
    if (!isFinite(fixMs))
        return ""                      // no timestamp: nothing to judge
    var age = nowMs - fixMs
    if (age > maxAgeMs)
        return "old"
    if (!last || !(last.ts > 0) || !isFinite(last.ts))
        return ""
    var onSystemClock = age >= -maxAgeMs
    if (fixMs < last.ts)
        return (onSystemClock && last.foreign === true) ? "" : "older"
    if (fixMs > last.ts)
        return ""
    return (lat === last.lat && lon === last.lon) ? "repeat" : ""
}