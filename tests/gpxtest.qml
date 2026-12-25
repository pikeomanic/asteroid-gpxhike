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

import QtQuick
import "../src/qml/gpx.js" as GPXJS
import "../src/qml/offtrack.js" as OT
import "../src/qml/stats.js" as ST
import "../src/qml/fixevidence.js" as FE
import "../src/qml/heading.js" as HD
import "../src/qml/hike.js" as HK
import "../src/qml/prefs.js" as PF
import "../src/qml/hr.js" as HRR
import "../src/qml/units.js" as UN
import "../src/qml/turnalert.js" as TA
import "../src/qml/fixstamp.js" as FS
import "../src/qml/record.js" as RC

// Logic test for gpx.js, offtrack.js and stats.js (GPX parsing, track geometry,
// formatting, off-track alarm state machine, hike statistics).
// Run with the host Qt from the AsteroidOS SDK:
//   SDK=/usr/local/oecore-x86_64/sysroots/x86_64-oesdk-linux
//   QT_PLUGIN_PATH=$SDK/usr/lib/plugins QML2_IMPORT_PATH=$SDK/usr/lib/qml \
//   QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
//   LD_LIBRARY_PATH=/tmp/qt-gl $SDK/usr/bin/qml tests/gpxtest.qml
// /tmp/qt-gl holds a stub libGLESv2.so.2 (the SDK lacks it). Recreate with:
//   (nm -D --undefined-only $SDK/usr/lib/libQt6Gui.so.6 \
//      $SDK/usr/lib/libQt6OpenGL.so.6 $SDK/usr/lib/libQt6Quick.so.6 \
//      | awk '{print $2}' | grep -E '^gl[A-Z]' | sort -u) \
//    | while read s; do echo "void $s(void){abort();}"; done > /tmp/stub.c \
//    && echo '#include <stdlib.h>' | cat - /tmp/stub.c > /tmp/stub2.c \
//    && mkdir -p /tmp/qt-gl \
//    && cc -shared -fPIC /tmp/stub2.c -o /tmp/qt-gl/libGLESv2.so.2

Item {
    width: 4
    height: 4

    property int failures: 0

    function check(name, cond, detail) {
        if (cond) {
            console.log("PASS:", name, detail !== undefined ? detail : "")
        } else {
            failures++
            console.log("FAIL:", name, detail !== undefined ? detail : "")
        }
    }

    Component.onCompleted: {
        var gpx = '<?xml version="1.0" encoding="UTF-8"?>' +
            '<gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">' +
            '<metadata><name>Test Track</name></metadata>' +
            '<wpt lat="50.0002" lon="8.0002"><name>Hut</name></wpt>' +
            '<wpt lat="49.9999" lon="8.0003"/>' +
            '<trk><name>Test Track</name><trkseg>' +
            '<trkpt lat="50.0000" lon="8.0000"></trkpt>' +
            '<trkpt lat="50.0005" lon="8.0000"></trkpt>' +
            '<trkpt lat="50.0010" lon="8.0000"></trkpt>' +
            '</trkseg><trkseg>' +
            '<trkpt lon="8.0005" lat="50.0000"></trkpt>' +
            '<trkpt lon="8.0010" lat="50.0000"></trkpt>' +
            '</trkseg></trk></gpx>'

        var t = GPXJS.parseGpx(gpx)
        check("parse: name", t && t.name === "Test Track")
        check("parse: segments", t && t.segments.length === 2)
        check("parse: pointCount", t && t.pointCount === 5, "" + (t ? t.pointCount : -1))
        check("parse: waypoints", t && t.waypoints.length === 2)
        check("parse: wpt name", t && t.waypoints[0].name === "Hut")
        check("parse: attr order", t && t.segments[1][0].lat === 50.0 && t.segments[1][0].lon === 8.0005)

        var r = GPXJS.nearestOnTrack(t.segments, 50.0005, 7.9995)
        check("nearest: perpendicular ~35.8m", r && Math.abs(r.dist - 35.78) < 2, r ? r.dist.toFixed(2) : "null")
        check("nearest: point on segment", r && Math.abs(r.point.lat - 50.0005) < 1e-5 && Math.abs(r.point.lon - 8.0) < 1e-6,
              r ? r.point.lat.toFixed(6) + "," + r.point.lon.toFixed(6) : "")

        // nearest point is on the second (east-west) segment, not the first
        var rX = GPXJS.nearestOnTrack(t.segments, 50.0005, 8.001)
        check("nearest: prefers closer segment", rX && Math.abs(rX.dist - 55.66) < 2 && Math.abs(rX.point.lat - 50.0) < 1e-6,
              rX ? rX.dist.toFixed(2) + " @ " + rX.point.lat.toFixed(6) + "," + rX.point.lon.toFixed(6) : "null")

        var r2 = GPXJS.nearestOnTrack(t.segments, 50.0020, 8.0000)
        check("nearest: ~111m beyond end", r2 && Math.abs(r2.dist - 111.2) < 3, r2 ? r2.dist.toFixed(2) : "null")
        check("nearest: clamps to vertex", r2 && Math.abs(r2.point.lat - 50.001) < 1e-9)

        var r3 = GPXJS.nearestOnTrack(t.segments, 50.0005, 8.0000)
        check("nearest: on track ~0", r3 && r3.dist < 1, r3 ? r3.dist.toFixed(3) : "null")

        // Direction ahead ("next") for the arrowhead on the nearest point
        var rN = GPXJS.nearestOnTrack(t.segments, 50.0003, 7.9995)
        check("next: projected on segment 0 -> next is the following vertex",
              rN && rN.next && Math.abs(rN.next.lat - 50.0005) < 1e-9 && Math.abs(rN.next.lon - 8.0) < 1e-9,
              rN && rN.next ? rN.next.lat.toFixed(6) + "," + rN.next.lon.toFixed(6) : "null")
        check("next: at a vertex -> the point after it",
              r && r.next && Math.abs(r.next.lat - 50.0010) < 1e-9 && Math.abs(r.next.lon - 8.0) < 1e-9,
              r && r.next ? r.next.lat.toFixed(6) + "," + r.next.lon.toFixed(6) : "null")
        check("next: on the eastward segment points east",
              rX && rX.next && rX.next.lon > rX.point.lon && Math.abs(rX.next.lat - 50.0) < 1e-9,
              rX && rX.next ? "point " + rX.point.lon.toFixed(6) + " -> next " + rX.next.lon.toFixed(6) : "null")
        check("next: beyond the segment end keeps the heading (extrapolated)",
              r2 && r2.next && r2.next.lat > r2.point.lat && Math.abs(r2.next.lon - 8.0) < 1e-9,
              r2 && r2.next ? r2.next.lat.toFixed(6) : "null")
        var rSingle = GPXJS.nearestOnTrack([[{ lat: 1.0, lon: 1.0 }]], 1.0, 1.0)
        check("next: single point segment -> null", rSingle && rSingle.dist === 0 && rSingle.next === null)

        var ov = GPXJS.trackOverview(t)
        check("overview center", ov && Math.abs(ov.center.lat - 50.0005) < 1e-6 && Math.abs(ov.center.lon - 8.0005) < 1e-6,
              ov ? ov.center.lat + "," + ov.center.lon : "null")
        check("overview radius ~91.4", ov && Math.abs(ov.radius - 91.4) < 4, ov ? ov.radius.toFixed(1) : "null")

        check("fmt 70", GPXJS.fmtDist(70) === "70 m", GPXJS.fmtDist(70))
        check("fmt 68.2 -> 70", GPXJS.fmtDist(68.2) === "70 m", GPXJS.fmtDist(68.2))
        check("fmt 1567.8 -> 1.57 km", GPXJS.fmtDist(1567.8) === "1.57 km", GPXJS.fmtDist(1567.8))
        check("fmt 12345 -> 12 km", GPXJS.fmtDist(12345) === "12 km", GPXJS.fmtDist(12345))
        check("fmt NaN -> empty", GPXJS.fmtDist(NaN) === "")

        var t2 = GPXJS.parseGpx('<gpx><trk><trkpt lat="1" lon="2"/><trkpt lat="1.001" lon="2"/></trk></gpx>')
        check("fallback: naked trkpt", t2 && t2.segments.length === 1 && t2.pointCount === 2)

        var t3 = GPXJS.parseGpx('<gpx><rte><rtept lat="1" lon="2"></rtept></rte></gpx>')
        check("route: rtept", t3 && t3.pointCount === 1)

        check("empty gpx -> null", GPXJS.parseGpx('<gpx></gpx>') === null)
        check("garbage -> null", GPXJS.parseGpx('not xml at all') === null)

        // Bounding boxes per segment (canvas culling)
        var sb = GPXJS.segmentBounds(t.segments)
        check("bounds: one per segment", sb.length === 2)
        check("bounds: segment 0 (north-south line)",
              sb[0].minLat === 50.0 && sb[0].maxLat === 50.001 && sb[0].minLon === 8.0 && sb[0].maxLon === 8.0,
              JSON.stringify(sb[0]))
        check("bounds: segment 1 (east-west line)",
              sb[1].minLat === 50.0 && sb[1].maxLat === 50.0 && sb[1].minLon === 8.0005 && sb[1].maxLon === 8.001,
              JSON.stringify(sb[1]))
        var emptyB = GPXJS.segmentBounds([[]])[0]
        check("bounds: empty segment -> NaN box", emptyB.minLat !== emptyB.minLat)
        check("bounds: no segments", GPXJS.segmentBounds([]).length === 0)

        // ---- off-track alarm state machine --------------------------------
        var T0 = 1700000000000
        var m = OT.create()
        check("ot: starts idle", m.state === OT.IDLE)
        check("ot: off track while idle -> nothing", OT.onFix(m, 120, T0, 5) === OT.NOTHING && m.state === OT.IDLE)
        check("ot: still idle after 10 s off track", OT.onFix(m, 95, T0 + 10000, 5) === OT.NOTHING && m.state === OT.IDLE)
        check("ot: on track -> armed", OT.onFix(m, 7, T0 + 20000, 5) === OT.ARMED_NOW && m.state === OT.ARMED)
        check("ot: leaving the track within 10 s is throttled",
              OT.onFix(m, 40, T0 + 25000, 5) === OT.NOTHING && m.state === OT.ARMED)
        check("ot: 16.5 m with 5 m accuracy -> not off track (error circle)", OT.onFix(m, 16.5, T0 + 30000, 5) === OT.NOTHING && m.state === OT.ARMED)
        check("ot: > 15 m + accuracy after 10 s -> alert", OT.onFix(m, 21, T0 + 40000, 5) === OT.ALERT && m.state === OT.ALERTED)
        check("ot: reminder timer fires while alerted -> remind",
              OT.onFix(m, 45, T0 + 140000, 5) === OT.NOTHING && OT.onReminder(m, T0 + 150000) === OT.REMIND && m.state === OT.RESIGNED)
        check("ot: resigned: off track stays quiet", OT.onFix(m, 50, T0 + 160000, 5) === OT.NOTHING && m.state === OT.RESIGNED)
        check("ot: resigned: between 10 and 15 m stays quiet",
              OT.onFix(m, 12, T0 + 170000, 5) === OT.NOTHING && m.state === OT.RESIGNED)
        check("ot: resigned: back on track -> armed again",
              OT.onFix(m, 9, T0 + 180000, 5) === OT.ARMED_NOW && m.state === OT.ARMED)

        // Second alarm cycle with return inside the 2 minutes
        check("ot: alert again", OT.onFix(m, 30, T0 + 190000, 5) === OT.ALERT && m.state === OT.ALERTED)
        check("ot: hysteresis: 12 m does not cancel the alarm",
              OT.onFix(m, 12, T0 + 200000, 5) === OT.NOTHING && m.state === OT.ALERTED)
        check("ot: back <= 10 m -> cancel", OT.onFix(m, 10, T0 + 210000, 5) === OT.CANCEL && m.state === OT.ARMED)
        check("ot: reminder timer after cancel -> nothing", OT.onReminder(m, T0 + 310000) === OT.NOTHING)
        check("ot: 15 m exactly is not off track", OT.onFix(m, 15, T0 + 220000, 5) === OT.NOTHING && m.state === OT.ARMED)

        // Alert, no return: reminder after 2 min, then quiet until on track
        check("ot: alert (3rd)", OT.onFix(m, 100, T0 + 230000, 5) === OT.ALERT && m.state === OT.ALERTED)
        check("ot: still off track at +2 min -> remind, then resigned",
              OT.onFix(m, 100, T0 + 340000, 5) === OT.NOTHING
              && OT.onReminder(m, T0 + 350000) === OT.REMIND && m.state === OT.RESIGNED)
        check("ot: resigned: far off track -> nothing", OT.onFix(m, 500, T0 + 360000, 5) === OT.NOTHING && m.state === OT.RESIGNED)

        // Reset on start / pause / leaving the page
        OT.reset(m)
        check("ot: reset -> idle, next on-track fix arms", m.state === OT.IDLE
              && OT.onFix(m, 3, T0 + 370000, 5) === OT.ARMED_NOW && m.state === OT.ARMED)

        // Unknown distance never changes the state
        var m2 = OT.create()
        check("ot: NaN while idle -> nothing", OT.onFix(m2, NaN, T0, 5) === OT.NOTHING && m2.state === OT.IDLE)
        OT.reset(m2)
        check("ot: armed then NaN -> nothing, stays armed",
              OT.onFix(m2, 2, T0 + 10000, 5) === OT.ARMED_NOW && OT.onFix(m2, NaN, T0 + 20000, 5) === OT.NOTHING
              && m2.state === OT.ARMED)

        // Evidence (1.4.3): fixes without / with coarse accuracy never count
        check("ot: reliable(): finite, 0..50 m", OT.reliable(50) && OT.reliable(0)
              && !OT.reliable(50.5) && !OT.reliable(NaN) && !OT.reliable(-1))
        var m3 = OT.create()
        check("ot: fix without accuracy while idle -> nothing",
              OT.onFix(m3, 5, T0, NaN) === OT.NOTHING && m3.state === OT.IDLE)
        check("ot: fix with 80 m accuracy -> nothing",
              OT.onFix(m3, 5, T0 + 10000, 80) === OT.NOTHING && m3.state === OT.IDLE)
        check("ot: accurate on-track fix -> armed",
              OT.onFix(m3, 5, T0 + 20000, 8) === OT.ARMED_NOW && m3.state === OT.ARMED)
        check("ot: 20 m off with 10 m accuracy -> nothing (error circle)",
              OT.onFix(m3, 20, T0 + 30000, 10) === OT.NOTHING && m3.state === OT.ARMED)
        check("ot: 30 m off with 10 m accuracy -> alert",
              OT.onFix(m3, 30, T0 + 40000, 10) === OT.ALERT && m3.state === OT.ALERTED)
        check("ot: reminder without fix for > 60 s -> quiet",
              OT.onReminder(m3, T0 + 160000) === OT.NOTHING && m3.state === OT.RESIGNED)
        var m4 = OT.create()
        check("ot: armed + alert with accuracy",
              OT.onFix(m4, 5, T0 + 10000, 8) === OT.ARMED_NOW
              && OT.onFix(m4, 40, T0 + 20000, 8) === OT.ALERT)
        check("ot: reminder with fix < 60 s old -> remind",
              OT.onFix(m4, 40, T0 + 110000, 8) === OT.NOTHING
              && OT.onReminder(m4, T0 + 140000) === OT.REMIND)
        var m5 = OT.create()
        check("ot: coarse fix while armed does not arm/alert",
              OT.onFix(m5, 5, T0, 60) === OT.NOTHING && OT.onFix(m5, 500, T0 + 10000, 60) === OT.NOTHING
              && m5.state === OT.IDLE)

        // Track lengths / progress along the track (statistics)
        var L = GPXJS.trackLengths(t.segments)
        check("len: segment 0 = 2 x 55.6 m", Math.abs(L.cum[0][2] - 111.195) < 0.5, L.cum[0][2].toFixed(2))
        check("len: segment 1 = 35.7 m (cos 50 deg)", Math.abs(L.cum[1][1] - 35.74) < 0.5, L.cum[1][1].toFixed(2))
        check("len: start offsets", L.start[0] === 0 && Math.abs(L.start[1] - (111.195 + 116.8)) < 1.5,
              L.start[1].toFixed(2))
        check("len: total ~263.7 m incl. the connector", Math.abs(L.total - 263.7) < 1.5, L.total.toFixed(2))
        check("len: without lengths along is NaN", isNaN(GPXJS.nearestOnTrack(t.segments, 50.0005, 8.0).along))
        var rL = GPXJS.nearestOnTrack(t.segments, 50.0005, 8.0, L)
        check("along: vertex = 55.6 m", Math.abs(GPXJS.progressAlong(rL) - 55.6) < 0.1, GPXJS.progressAlong(rL).toFixed(2))
        var rM = GPXJS.nearestOnTrack(t.segments, 50.00025, 7.9999, L)
        check("along: projected mid-leg = 27.8 m", Math.abs(GPXJS.progressAlong(rM) - 27.8) < 0.6,
              GPXJS.progressAlong(rM).toFixed(2))
        var rS = GPXJS.nearestOnTrack(t.segments, 50.0, 8.00075, L)
        check("along: second segment = start + 17.9 m", Math.abs(GPXJS.progressAlong(rM) - 27.8) < 1
              && Math.abs(GPXJS.progressAlong(rS) - (L.start[1] + 17.87)) < 0.6, GPXJS.progressAlong(rS).toFixed(2))
        check("along: end of the track = total", Math.abs(GPXJS.progressAlong(GPXJS.nearestOnTrack(t.segments, 50.0, 8.002, L)) - L.total) < 0.1)
        check("dist: distanceM", Math.abs(GPXJS.distanceM({ lat: 50, lon: 8 }, { lat: 50, lon: 8.001 }) - 71.47) < 0.2
              && Math.abs(GPXJS.distanceM({ lat: 50, lon: 8 }, { lat: 50.001, lon: 8 }) - 111.19) < 0.2)
        var L1 = GPXJS.trackLengths([[{ lat: 1, lon: 1 }]])
        check("len: single point -> 0", L1.total === 0 && L1.cum[0].length === 1)
        // Disambiguation between (almost) equally close track positions: a
        // 400 m square round tour whose goal is its start
        var loop = [[{ lat: 50.0, lon: 8.0 }, { lat: 50.0009, lon: 8.0 },
                     { lat: 50.0009, lon: 8.0014 }, { lat: 50.0, lon: 8.0014 }, { lat: 50.0, lon: 8.0 }]]
        var LL = GPXJS.trackLengths(loop)
        // 3.6 m east of the start, i.e. on the last (westbound) leg just before the goal
        var rPlain = GPXJS.nearestOnTrack(loop, 50.0, 8.00005, LL)
        check("loop: plain nearest within 4 m", rPlain.dist < 4, rPlain.dist.toFixed(2))
        var rStart = GPXJS.nearestOnTrack(loop, 50.0, 8.00005, LL, { earliest: true, withinM: 10 })
        check("loop: earliest within 10 m -> the start, not the goal", rStart.along < 1,
              rStart.along.toFixed(2) + " of " + LL.total.toFixed(0))
        var rCont = GPXJS.nearestOnTrack(loop, 50.0, 8.00005, LL, { preferAlong: 390, toleranceM: 8 })
        check("loop: continuity stays on the goal side", rCont.along > LL.total - 10, rCont.along.toFixed(1))
        var rContStart = GPXJS.nearestOnTrack(loop, 50.0, 8.00005, LL, { preferAlong: 2, toleranceM: 8 })
        check("loop: continuity stays on the start side", rContStart.along < 10, rContStart.along.toFixed(1))
        // Middle of the north leg: the start (100 m away) is not a candidate
        var rMid = GPXJS.nearestOnTrack(loop, 50.0009, 8.0007, LL, { earliest: true, withinM: 10 })
        check("loop: earliest only within the radius", rMid.dist < 1 && Math.abs(rMid.along - 150) < 2, rMid.along.toFixed(1))
        // Continuity is limited by the tolerance: a far "preferAlong" changes nothing
        var rFar = GPXJS.nearestOnTrack(loop, 50.0009, 8.0007, LL, { preferAlong: 0, toleranceM: 8 })
        check("loop: continuity limited to the tolerance", rFar.along > 140 && rFar.along < 160, rFar.along.toFixed(1))
        var rPlain2 = GPXJS.nearestOnTrack(loop, 50.0, 8.00005, LL, { preferAlong: NaN })
        check("loop: NaN preference = plain nearest", rPlain2.dist < 4 && isFinite(rPlain2.along))
        // Direction arrow: next after the start candidate points north (first leg)
        check("loop: start candidate's next is the first leg's next vertex",
              rStart.next && Math.abs(rStart.next.lat - 50.0009) < 1e-9 && Math.abs(rStart.next.lon - 8.0) < 1e-9)

        // Hike statistics (stats.js): progress along the track, duration,
        // remaining -- and since 1.9.0 the odometer over the GPS positions
        // (walkedM, no longer the projected track position) and the
        // ascent/descent walked (eleUp/eleDown, see below)
        function stLatDeg(m) { return m / (Math.PI / 180 * 6371000) }
        function stLonDeg(m, lat) { return m / (Math.PI / 180 * 6371000 * Math.cos((lat || 50) * Math.PI / 180)) }
        var s = ST.create()
        check("st: fresh -> not started", s.started === false && isNaN(ST.remaining(s, 1000)) && isNaN(ST.etaMs(s, 1000, 0)))
        ST.onProgress(s, 500)
        check("st: progress before the first on-track fix ignored", s.started === false && s.walkedM === 0)
        check("st: first on-track fix starts", ST.onTrack(s, 500, true, 1000000) === true && s.started === true
              && s.progress === 500 && s.playSinceMs === 1000000)
        check("st: second on-track fix does not restart", ST.onTrack(s, 600, true, 1005000) === false && s.progress === 500)
        ST.onProgress(s, 512)
        check("st: the progress follows the projected position; no distance comes from it any more (1.9.0)",
              s.progress === 512 && s.walkedM === 0)
        ST.onProgress(s, 470)
        check("st: walking back moves the progress back", s.progress === 470 && s.walkedM === 0)
        ST.onProgress(s, NaN)
        check("st: NaN progress ignored", s.progress === 470 && s.walkedM === 0)
        check("st: remaining counts from the start only (walked back before it)",
              ST.remaining(s, 1000) === 500, "" + ST.remaining(s, 1000))
        ST.onProgress(s, 520)
        check("st: remaining ahead = total - progress", ST.remaining(s, 1000) === 480)
        check("st: remainingOrTotal (display): the whole track until the statistics start / without a position, NaN without a track",
              ST.remainingOrTotal(ST.create(), 1000) === 1000 && isNaN(ST.remainingOrTotal(ST.create(), NaN))
              && ST.remainingOrTotal(s, 1000) === 480
              && ST.remainingOrTotal(ST.restore({ started: true, progress: null }), 500) === 500)
        check("st: elapsed while playing", ST.elapsed(s, 1300000) === 300000)
        ST.setPlaying(s, false, 1300000)
        check("st: pause accumulates", s.elapsedMs === 300000 && isNaN(s.playSinceMs) && ST.elapsed(s, 2000000) === 300000)
        ST.setPlaying(s, false, 1400000)
        check("st: pause twice is harmless", s.elapsedMs === 300000)
        ST.setPlaying(s, true, 1600000)
        check("st: resume counts from now, not from the pause", ST.elapsed(s, 1700000) === 400000)
        ST.setPlaying(s, false, 1800000)
        check("st: elapsed = 500 s", s.elapsedMs === 500000)
        check("st: eta needs 50 m walked / 60 s elapsed", isNaN(ST.etaMs(ST.create(), 1000, 0)))
        // 30 m east in 30 s, pause, then 70 m more: 100 m in 120 s of play
        var s2 = ST.create()
        ST.onTrack(s2, 0, true, 0)
        ST.onPosition(s2, 50, 8, 5, 0)                             // anchor
        ST.onPosition(s2, 50, 8 + stLonDeg(30), 5, 30000)          // 30 m, 1 m/s
        ST.onProgress(s2, 30)
        ST.setPlaying(s2, false, 30000)
        check("st: eta NaN with too little walked", isNaN(ST.etaMs(s2, 1000, 30000)) && Math.abs(s2.walkedM - 30) < 1e-9)
        ST.setPlaying(s2, true, 40000)
        ST.onPosition(s2, 50, 8 + stLonDeg(30), 5, 40000)          // after the pause: anchor only
        ST.onPosition(s2, 50, 8 + stLonDeg(55), 5, 55000)          // 25 m
        ST.onPosition(s2, 50, 8 + stLonDeg(80), 5, 70000)          // 25 m
        ST.onPosition(s2, 50, 8 + stLonDeg(100), 5, 82000)         // 20 m -> 100 m walked
        ST.onProgress(s2, 100)
        ST.setPlaying(s2, false, 130000)
        // 100 m in 120 s -> 1080 s for the remaining 900 m
        check("st: eta from average speed (100 m in 120 s -> 1080 s for 900 m)",
              Math.abs(ST.etaMs(s2, 1000, 130000) - 1080000) < 1 && Math.abs(s2.walkedM - 100) < 1e-9,
              ST.etaMs(s2, 1000, 130000).toFixed(0) + " walked=" + s2.walkedM.toFixed(6))
        // --- odometer over the GPS positions (1.9.0) -----------------------
        check("odo: step needed: 8 m, with the accuracy up to 30 m (2.5 x)",
              ST.odomStepM(NaN) === 8 && ST.odomStepM(0) === 8 && ST.odomStepM(2) === 8 && ST.odomStepM(20) === 30 && ST.odomStepM(50) === 30)
        var od = ST.create()
        check("odo: nothing before the statistics start", ST.onPosition(od, 50, 8, 3, 0) === 0 && od.walkedM === 0)
        ST.onTrack(od, 0, true, 0)
        check("odo: the first fix only anchors", ST.onPosition(od, 50, 8, 3, 0) === 0 && isFinite(od.anchorLat))
        check("odo: 5 m of jitter under the 8 m step count nothing (anchor stays)",
              ST.onPosition(od, 50, 8 + stLonDeg(5), 3, 1000) === 0 && od.walkedM === 0 && od.anchorMs === 0)
        var counted = ST.onPosition(od, 50, 8 + stLonDeg(9), 3, 6000)
        check("odo: 9 m from the anchor at 1.5 m/s count (9 m)", Math.abs(counted - 9) < 1e-9 && Math.abs(od.walkedM - 9) < 1e-9)
        check("odo: standing (10 m drift in 50 s = 0.2 m/s) counts nothing and moves the anchor",
              ST.onPosition(od, 50, 8 + stLonDeg(19), 3, 56000) === 0 && Math.abs(od.walkedM - 9) < 1e-6
              && Math.abs(od.anchorLon - (8 + stLonDeg(19))) < 1e-12 && od.anchorMs === 56000)
        check("odo: a GPS jump (30 m in 1 s = 30 m/s) counts nothing, measured from there",
              ST.onPosition(od, 50, 8 + stLonDeg(49), 3, 57000) === 0 && Math.abs(od.walkedM - 9) < 1e-6)
        check("odo: two fixes in the same millisecond: nothing counted, no NaN",
              ST.onPosition(od, 50, 8 + stLonDeg(59), 3, 57000) === 0 && Math.abs(od.walkedM - 9) < 1e-6)
        check("odo: coarse fix (20 m): the step is 30 m -- 12 m count nothing, 30 m do",
              ST.onPosition(od, 50, 8 + stLonDeg(71), 20, 58000) === 0
              && Math.abs(ST.onPosition(od, 50, 8 + stLonDeg(89), 20, 72000) - 30) < 1e-9
              && Math.abs(od.walkedM - 39) < 1e-6, "walked=" + od.walkedM.toFixed(6))
        var od5 = ST.create()
        ST.onTrack(od5, 0, true, 0)
        ST.onPosition(od5, 50.02, 8, 5, 100000)                           // anchor
        check("odo: with 5 m accuracy the step is 12.5 m: 10 m count nothing, 13 m do",
              ST.onPosition(od5, 50.02, 8 + stLonDeg(10, 50.02), 5, 110000) === 0
              && Math.abs(ST.onPosition(od5, 50.02, 8 + stLonDeg(23, 50.02), 5, 120000) - 23) < 1e-9)
        // 100 m east in 10 m steps and back: every step counts (200 m)
        var sq = ST.create()
        ST.onTrack(sq, 0, true, 0)
        ST.onPosition(sq, 50, 8, 3, 0)
        for (var oi = 1; oi <= 10; oi++)
            ST.onPosition(sq, 50, 8 + stLonDeg(10 * oi), 3, oi * 6000)
        for (var oj = 1; oj <= 10; oj++)
            ST.onPosition(sq, 50, 8 + stLonDeg(100 - 10 * oj), 3, 60000 + oj * 6000)
        check("odo: 100 m out and 100 m back = 200 m (the old dead-band odometer over the track position gave 100)",
              Math.abs(sq.walkedM - 200) < 1e-9, "walked=" + sq.walkedM.toFixed(6))
        ST.lostPosition(sq)
        check("odo: after a phase without evidence the next fix only anchors (no bridge)",
              ST.onPosition(sq, 50.01, 8, 3, 200000) === 0 && Math.abs(sq.walkedM - 200) < 1e-9)
        ST.setPlaying(sq, false, 200000)
        ST.setPlaying(sq, true, 3600000)
        check("odo: after a pause the next fix only anchors (the position may be anywhere meanwhile)",
              ST.onPosition(sq, 50.02, 8, 3, 3601000) === 0 && Math.abs(sq.walkedM - 200) < 1e-9
              && Math.abs(ST.onPosition(sq, 50.02, 8 + stLonDeg(10, 50.02), 3, 3608000) - 10) < 1e-9)
        // --- ascent/descent walked (1.9.0): threshold method over the
        // elevation samples of the projected positions -----------------------
        var el = ST.create()
        check("ele walked: NaN without samples", isNaN(ST.elevationDone(el).up) && isNaN(ST.elevationDone(el).down))
        ST.onTrack(el, 0, true, 0)
        ST.onProgress(el, 0, 600)
        check("ele walked: the first sample is the reference (0 / 0, no longer NaN)",
              el.eleUp === 0 && el.eleDown === 0 && el.eleRef === 600 && el.eleLast === 600)
        ST.onProgress(el, 20, 608); ST.onProgress(el, 40, 595); ST.onProgress(el, 60, 604)
        check("ele walked: wobble under 10 m counts nothing; the rest to the last sample is applied",
              el.eleUp === 0 && el.eleDown === 0 && ST.elevationDone(el).up === 4 && ST.elevationDone(el).down === 0)
        ST.onProgress(el, 80, 615); ST.onProgress(el, 100, 610); ST.onProgress(el, 120, 600)
        ST.onProgress(el, 140, 592); ST.onProgress(el, 160, 580); ST.onProgress(el, 180, 584)
        var eDone = ST.elevationDone(el)
        check("ele walked: +15 / -15 / -20 counted, +4 rest -> up 19 / down 35 (net -16 = 584 - 600)",
              Math.abs(eDone.up - 19) < 1e-9 && Math.abs(eDone.down - 35) < 1e-9 && el.eleRef === 580 && el.eleLast === 584,
              JSON.stringify(eDone))
        ST.onProgress(el, 400, 700)
        check("ele walked: a jump of the projected position (switchbacks) starts anew at the new level, nothing counted (the 4 m rest is gone with it)",
              el.eleRef === 700 && el.eleLast === 700 && ST.elevationDone(el).up === 15 && ST.elevationDone(el).down === 35)
        ST.onProgress(el, 420, NaN)
        check("ele walked: no elevation data (track without <ele>, far from the track) -> reference dropped, figures kept",
              isNaN(el.eleRef) && isNaN(el.eleLast) && ST.elevationDone(el).up === 15 && ST.elevationDone(el).down === 35)
        ST.onProgress(el, 440, 690)
        ST.onProgress(el, 460, 702)
        check("ele walked: the next sample with data is the new reference, +12 afterwards counts",
              el.eleRef === 702 && ST.elevationDone(el).up === 27 && ST.elevationDone(el).down === 35)
        // up the hill (101 m over 100 m of track) and down again: 101 / 101
        // (the section on the track between start and end would give 0 / 0)
        var el2 = ST.create()
        var walkSeg = [[]]
        for (var wi = 0; wi <= 20; wi++)
            walkSeg[0].push({ lat: 50, lon: 8 + stLonDeg(5 * wi), ele: 600 + 5.05 * wi })
        var prof2 = GPXJS.elevationProfile(walkSeg, GPXJS.trackLengths(walkSeg))
        ST.onTrack(el2, 0, true, 0)
        for (var pi = 0; pi <= 20; pi++)
            ST.onProgress(el2, 5 * pi, GPXJS.elevationAt(prof2, 5 * pi))
        for (var pj = 20; pj >= 0; pj--)
            ST.onProgress(el2, 5 * pj, GPXJS.elevationAt(prof2, 5 * pj))
        var elDone2 = ST.elevationDone(el2)
        check("ele walked: 101 m up (5.05 m per sample, above the 10 m threshold every second one) and the same way back down = up 101 / down 101, net 0",
              Math.abs(elDone2.up - 101) < 1e-6 && Math.abs(elDone2.down - 101) < 1e-6, JSON.stringify(elDone2))
        // Persistence: the figures are part of the record, NaN-safe
        var elR = ST.restore(JSON.parse(JSON.stringify(ST.snapshot(el, 0))))
        check("ele walked: serialize/restore keeps the figures and the reference",
              Math.abs(elR.eleUp - 27) < 1e-9 && elR.eleDown === 35 && elR.eleRef === 702 && elR.eleLast === 702 && elR.progress === 460)
        var elN = ST.restore({ started: true, progress: 100, eleUp: null, eleDown: null, eleRef: null, eleLast: null })
        check("ele walked: null (JSON NaN) fields -> no figures", isNaN(elN.eleUp) && isNaN(ST.elevationDone(elN).down))
        check("ele walked: a half record (up without down) -> no figures", isNaN(ST.restore({ started: true, eleUp: 40 }).eleUp))
        // Persistence round trip of the whole state (restored as paused)
        var r = ST.restore(JSON.parse(JSON.stringify(ST.serialize(sq))))
        check("st: serialize/restore (incl. startAlong and walked; the anchor is not part of it)",
              r.started === true && Math.abs(r.walkedM - 210) < 1e-9 && isNaN(r.playSinceMs) && r.startAlong === 0
              && isNaN(r.anchorLat) && r.anchorMs === 0)
        check("st: startAlong defaults to the progress when missing", ST.restore({ started: true, progress: 300 }).startAlong === 300)
        check("st: restore of garbage -> fresh", ST.restore(null).started === false
              && ST.restore("x").started === false && ST.restore({ started: "yes" }).started === false
              && ST.restore({ started: true, walkedM: -5, elapsedMs: "a" }).walkedM === 0)
        ST.reset(s)
        check("st: reset", s.started === false && s.walkedM === 0 && s.elapsedMs === 0 && isNaN(s.eleUp))
        check("st: fmtDuration", ST.fmtDuration(0) === "0:00 h" && ST.fmtDuration(59000) === "0:00 h"
              && ST.fmtDuration(6300000) === "1:45 h" && ST.fmtDuration(36000000) === "10:00 h" && ST.fmtDuration(NaN) === "")
        check("st: the formatters moved to units.js (1.9.0): stats.js has neither fmtKm/fmtKmh/fmtEle nor the dead band",
              typeof ST.fmtKm === "undefined" && typeof ST.fmtKmh === "undefined" && typeof ST.fmtEle === "undefined"
              && typeof ST.DEADBAND_M === "undefined")

        // --- hike.js: the hike (1.5.0) and its record ----------------------
        var T1 = 1700000000000
        var hk = HK.create()
        check("hk: no hike at first", hk.ongoing === false && hk.path === "" && hk.startedMs === 0)
        hk = HK.begin({ path: "/home/ceres/gpx/Tour.gpx", name: "Tour" }, T1)
        check("hk: begin -> ongoing with track and start time",
              hk.ongoing === true && hk.path === "/home/ceres/gpx/Tour.gpx" && hk.name === "Tour" && hk.startedMs === T1)
        // Record with statistics that are playing (running interval included by Stats.snapshot)
        var st = ST.create()
        ST.onTrack(st, 500, true, T1)
        // 200 m east in four steps of 50 m every 20 s (the real odometer, 1.9.0)
        ST.onPosition(st, 50.1, 8.2, 3, T1)
        for (var hi = 1; hi <= 4; hi++)
            ST.onPosition(st, 50.1, 8.2 + stLonDeg(50 * hi, 50.1), 3, T1 + hi * 20000)
        ST.onProgress(st, 700)
        var snap = ST.snapshot(st, T1 + 90000)
        var rec = HK.record(hk, snap, { lat: 50.1, lon: 8.2, accuracy: 3 }, 612.5, T1 + 90000)
        check("hk: record holds track, name, start, statistics, position, altitude",
              rec.trackPath === hk.path && rec.trackName === "Tour" && rec.startedMs === T1 && rec.savedAtMs === T1 + 90000
              && Math.abs(rec.stats.walkedM - 200) < 1e-6 && rec.stats.elapsedMs === 90000 && snap.started === true
              && rec.lastLat === 50.1 && rec.lastLon === 8.2 && rec.lastAltMsl === 612.5)
        check("st: snapshot adds the running play interval, serialize does not",
              ST.serialize(st).elapsedMs === 0 && ST.snapshot(st, T1 + 90000).elapsedMs === 90000 && st.elapsedMs === 0)
        // Round trip through QSettings (JSON string): NaN becomes null
        var json = JSON.stringify(HK.record(hk, snap, null, NaN, T1))
        var back = HK.parse(json)
        check("hk: parse of a JSON record", back !== null && back.trackPath === hk.path && back.trackName === "Tour"
              && Math.abs(back.stats.walkedM - 200) < 1e-6 && back.lastLat !== back.lastLat && back.lastAltMsl !== back.lastAltMsl,
              "lastLat=" + back.lastLat + " lastAltMsl=" + back.lastAltMsl)
        check("hk: parse normalises null (JSON NaN) to NaN, numbers survive",
              HK.parse('{"trackPath":"/a.gpx","startedMs":null,"lastLat":null,"lastAltMsl":12.5}').startedMs !== HK.parse('{"trackPath":"/a.gpx"}').startedMs
              && HK.parse('{"trackPath":"/a.gpx","lastAltMsl":12.5}').lastAltMsl === 12.5)
        check("hk: an already parsed object is accepted too", HK.parse({ trackPath: "/b.gpx", trackName: "B" }).trackName === "B")
        check("hk: empty and missing records -> null",
              HK.parse("") === null && HK.parse(null) === null && HK.parse(undefined) === null)
        check("hk: invalid records -> null",
              HK.parse("not json") === null && HK.parse("[]") === null && HK.parse("{}") === null
              && HK.parse('{"trackPath":""}') === null && HK.parse('{"trackPath":5}') === null
              && HK.parse(42) === null)
        check("hk: begin names the hike like the start screen: the FILE name, not the GPX <name> (1.5.1)",
              hk.name === "Tour"
              && HK.begin({ path: "/x/List Name.gpx", fileName: "List Name", name: "Inner GPX name" }, T1).name === "List Name"
              && HK.begin({ path: "/x/y.gpx", name: "Only inner name" }, T1).name === "Only inner name"
              && HK.begin({ path: "/x/z.gpx" }, T1).name === "")
        check("hk: nameOf always derives the file name from the path (ignores a stored trackName)",
              HK.nameOf({ trackPath: "/x/y/Tour.gpx", trackName: "Meine Tour" }) === "Tour"
              && HK.nameOf({ trackPath: "/x/y/Tour.gpx" }) === "Tour"
              && HK.nameOf({ trackPath: "/x/y/Track.GPX" }) === "Track"
              && HK.nameOf({ trackPath: "Plain" }) === "Plain"
              && HK.nameOf({ trackPath: "/x/A.B.gpx" }) === "A.B")
        var hkr = HK.fromRecord(back, T1 + 400000)
        check("hk: fromRecord: ongoing again with the recorded start time",
              hkr.ongoing === true && hkr.path === hk.path && hkr.name === "Tour" && hkr.startedMs === T1)
        check("hk: fromRecord without start time takes now",
              HK.fromRecord({ trackPath: "/c.gpx" }, T1).startedMs === T1)
        // Duration of the summary: play time once the statistics started,
        // otherwise the wall time since the first Play
        check("hk: durationMs",
              HK.durationMs(hk, { started: true }, 90000, T1 + 400000) === 90000
              && HK.durationMs(hk, { started: false }, 0, T1 + 400000) === 400000
              && HK.durationMs({ startedMs: NaN }, { started: false }, 0, T1) === 0
              && HK.durationMs(hk, { started: true }, NaN, T1 + 10) === 10)
        // Stats.restore with a JSON record (null instead of NaN)
        var rst = ST.restore(JSON.parse(JSON.stringify(ST.serialize(ST.create()))))
        check("st: restore of a not-started record -> fresh", rst.started === false)
        var rnull = ST.restore({ started: true, progress: null, refProgress: null, walkedM: null, elapsedMs: null })
        check("st: restore handles null (JSON NaN) fields",
              rnull.started === true && (rnull.progress !== rnull.progress) && rnull.walkedM === 0 && rnull.elapsedMs === 0)
        // Record of a version before 1.9.0: no elevation figures, the old
        // dead-band odometer's refProgress is ignored
        var rok = ST.restore({ started: true, progress: 700, startAlong: 500, refProgress: 700, walkedM: 200, elapsedMs: 90000 })
        check("st: restore round trip keeps the values; a record before 1.9.0 has no elevation figures",
              rok.progress === 700 && rok.startAlong === 500 && rok.walkedM === 200
              && rok.elapsedMs === 90000 && isNaN(rok.playSinceMs) && isNaN(rok.eleUp) && rok.refProgress === undefined)

        // --- prefs.js: the user's settings (1.6.0) -------------------------
        var pd = PF.defaults()
        check("pf: defaults as requested: metric, hr off, once a minute, male, 40 years, 75 kg",
              pd.unit === "metric" && pd.hr === false && pd.hrMode === "perMinute" && pd.sex === "male"
              && pd.age === 40 && pd.weight === 75, JSON.stringify(pd))
        var pc = PF.copy(pd)
        pc.age = 55
        check("pf: copy is independent", pd.age === 40 && pc.age === 55 && pc.unit === pd.unit)
        var ps = PF.sanitize({ unit: "imperial", hr: true, hrMode: "continuous", sex: "female", age: 61.4, weight: 83.6 })
        check("pf: sanitize keeps valid values, rounds numbers",
              ps.unit === "imperial" && ps.hr === true && ps.hrMode === "continuous" && ps.sex === "female"
              && ps.age === 61 && ps.weight === 84, JSON.stringify(ps))
        var pg = PF.sanitize({ unit: "foo", hr: "yes", hrMode: 5, sex: "x", age: "alt", weight: NaN })
        check("pf: garbage fields take the defaults", pg.unit === "metric" && pg.hr === false
              && pg.hrMode === "perMinute" && pg.sex === "male" && pg.age === 40 && pg.weight === 75, JSON.stringify(pg))
        var pcf = PF.sanitize({ age: 4, weight: 900 })
        check("pf: numbers are clamped to their ranges", pcf.age === PF.AGE_MIN && pcf.weight === PF.WEIGHT_MAX,
              pcf.age + "/" + pcf.weight)
        check("pf: sanitize of nothing -> defaults", JSON.stringify(PF.sanitize(null)) === JSON.stringify(pd)
              && JSON.stringify(PF.sanitize("x")) === JSON.stringify(pd) && JSON.stringify(PF.sanitize(7)) === JSON.stringify(pd))
        var pjson = PF.serialize(ps)
        var pback = PF.parse(pjson)
        check("pf: serialize/parse round trip through the QSettings (JSON string)",
              pjson.charAt(0) === "{" && pback !== null && JSON.stringify(pback) === JSON.stringify(ps), pjson)
        check("pf: parse of an already parsed object", PF.parse(ps).sex === "female")
        check("pf: empty, missing and garbage records -> null",
              PF.parse("") === null && PF.parse(null) === null && PF.parse(undefined) === null
              && PF.parse("not json") === null && PF.parse("[]") === null && PF.parse("42") === null)
        check("pf: parse sanitizes", PF.parse('{\"unit\":\"imperial\",\"age\":500}').age === PF.AGE_MAX)
        var pt = { unit: "metric", hr: false, hrMode: "perMinute", sex: "male", age: 40, weight: 75 }
        PF.applyTo(pt, ps)
        pt.hrMax = PF.hrMaxFor(pt.age)      // derived, not a form field
        check("pf: applyTo writes every form field into a target",
              JSON.stringify(pt) === JSON.stringify(ps), JSON.stringify(pt))
        check("pf: differs in every single field",
              !PF.differs(pd, PF.copy(pd)) && PF.differs(pd, PF.sanitize({ unit: "imperial" }))
              && PF.differs(pd, PF.sanitize({ hr: true })) && PF.differs(pd, PF.sanitize({ hrMode: "continuous" }))
              && PF.differs(pd, PF.sanitize({ sex: "female" })) && PF.differs(pd, PF.sanitize({ age: 41 }))
              && PF.differs(pd, PF.sanitize({ weight: 76 })))
        check("pf: differs against nothing = different", PF.differs(null, pd) && PF.differs(pd, null))
        check("pf: constants", PF.AGE_MIN === 10 && PF.AGE_MAX === 100 && PF.WEIGHT_MIN === 20 && PF.WEIGHT_MAX === 200
              && PF.UNIT_METRIC === "metric" && PF.UNIT_IMPERIAL === "imperial")

        // --- prefs.js: maximum heart rate and zones (1.7.0) --------------
        check("pf: HFmax = 208 - 0.7 x age (Tanaka), whole bpm",
              PF.hrMaxFor(40) === 180 && PF.hrMaxFor(10) === 201 && PF.hrMaxFor(100) === 138
              && PF.hrMaxFor(30) === 187 && PF.hrMaxFor(61) === 165 && PF.hrMaxFor(70) === 159,
              "" + PF.hrMaxFor(40) + " " + PF.hrMaxFor(61) + " " + PF.hrMaxFor(70))
        check("pf: the settings carry HFmax (default age 40 -> 180), the copy too",
              pd.hrMax === 180 && pc.hrMax === 180 && PF.copy(pd).hrMax === 180)
        var p50 = PF.sanitize({ age: 50 })
        check("pf: sanitize recalculates HFmax from the age (50 -> 173)", p50.age === 50 && p50.hrMax === 173,
              "" + p50.hrMax)
        check("pf: a clamped or default age takes the matching HFmax",
              PF.sanitize({ age: 500 }).hrMax === 138 && PF.sanitize({ age: "x" }).hrMax === 180)
        check("pf: saved settings get a (correct) HFmax on loading -- parse sanitizes",
              PF.parse('{"age":30}').hrMax === 187 && PF.parse('{"age":30,"hrMax":999}').hrMax === 187
              && JSON.stringify(PF.parse(PF.serialize(ps))) === JSON.stringify(ps) && ps.hrMax === 165)
        // Zones in whole percent of HFmax 180 (age 40): 58-68 blue, 69-78
        // green, 79-88 yellow, from 89 red; the percentage is rounded
        check("pf: blue from a rounded 58 % (103 bpm = 57.2 % grey, 104 bpm = 57.8 %)",
              PF.zone(103, 180) === "grey" && PF.zone(104, 180) === "blue" && PF.zone(90, 180) === "grey")
        check("pf: blue up to a rounded 68 %, green from 69 %",
              PF.zone(123, 180) === "blue" && PF.zone(124, 180) === "green" && PF.zone(130, 180) === "green")
        check("pf: green up to a rounded 78 %, yellow from 79 %",
              PF.zone(141, 180) === "green" && PF.zone(142, 180) === "yellow" && PF.zone(150, 180) === "yellow")
        check("pf: yellow up to a rounded 88 %, red from 89 %",
              PF.zone(159, 180) === "yellow" && PF.zone(160, 180) === "red" && PF.zone(180, 180) === "red")
        // ... and for another age: HFmax 159 (70 years)
        check("pf: the zones follow HFmax (70 years -> 159)",
              PF.zone(91, 159) === "grey" && PF.zone(92, 159) === "blue" && PF.zone(108, 159) === "blue"
              && PF.zone(110, 159) === "green" && PF.zone(130, 159) === "yellow" && PF.zone(142, 159) === "red")
        check("pf: without a reading or without HFmax grey; above HFmax stays red",
              PF.zone(0, 180) === "grey" && PF.zone(NaN, 180) === "grey" && PF.zone(-50, 180) === "grey"
              && PF.zone(100, 0) === "grey" && PF.zone(100, NaN) === "grey" && PF.zone(250, 180) === "red")

        // --- hr.js: heart rate course of a hike (1.7.0) ------------------
        // Minutes are counted from the epoch: t0 is a minute start
        var MIN = 60000
        var t0 = Math.floor(1700000000000 / MIN) * MIN
        function inMin(m, s) { return t0 + m * MIN + (s || 0) * 1000 }
        var hs = HRR.create()
        check("hr: a fresh record has no minutes and nothing accumulated",
              HRR.count(hs) === 0 && hs.acc === null && isNaN(HRR.latest(hs)) && isNaN(HRR.avg(hs))
              && isNaN(HRR.max(hs)) && isNaN(HRR.min(hs)) && hs.mode === HRR.MODE_PER_MINUTE)
        HRR.setMode(hs, HRR.MODE_CONTINUOUS)
        check("hr: the rate is switchable", hs.mode === HRR.MODE_CONTINUOUS)
        var r1 = HRR.onReading(hs, 100, inMin(5, 10))
        check("hr: continuous: readings are accumulated, nothing stored within the minute",
              r1 === 0 && HRR.count(hs) === 0 && hs.acc.n === 1 && hs.acc.sum === 100 && hs.acc.t === inMin(5))
        HRR.onReading(hs, 110, inMin(5, 20))
        HRR.onReading(hs, 0, inMin(5, 30))                // not worn: no value
        HRR.onReading(hs, -5, inMin(5, 31))               // garbage
        HRR.onReading(hs, 300, inMin(5, 32))              // artifact above 250 bpm
        check("hr: continuous: readings without a value and artifacts never count",
              hs.acc.n === 2 && hs.acc.sum === 210)
        r1 = HRR.onReading(hs, 120, inMin(6, 1))          // first reading of the next minute
        check("hr: continuous: the first reading of a new minute stores the average of the one before",
              r1 === 105 && HRR.count(hs) === 1 && hs.samples[0].t === inMin(5)
              && hs.samples[0].bpm === 105 && hs.samples[0].n === 2
              && hs.acc.t === inMin(6) && hs.acc.n === 1, JSON.stringify(hs.samples))
        HRR.onReading(hs, 140, inMin(6, 30))
        r1 = HRR.flush(hs)
        check("hr: continuous: flush (pause, saving) keeps the partial minute",
              r1 === 130 && HRR.count(hs) === 2 && hs.samples[1].t === inMin(6)
              && hs.samples[1].bpm === 130 && hs.samples[1].n === 2 && hs.acc === null)
        check("hr: flush without an accumulated minute does nothing", HRR.flush(hs) === 0 && HRR.count(hs) === 2)
        // The play phase goes on within that minute (resume right after a
        // pause, or the 5-minute save): merged by the number of readings
        HRR.onReading(hs, 150, inMin(6, 45))
        r1 = HRR.onReading(hs, 150, inMin(7, 1))
        check("hr: continuous: readings after a flush within the same minute are merged (weighted)",
              r1 === 137 && HRR.count(hs) === 2 && hs.samples[1].bpm === 137 && hs.samples[1].n === 3,
              "" + r1 + " " + hs.samples[1].bpm + "/" + hs.samples[1].n)
        // Sensor silent for two minutes (not worn): those minutes are skipped
        HRR.onReading(hs, 100, inMin(10, 5))
        r1 = HRR.onReading(hs, 100, inMin(11, 5))
        check("hr: continuous: minutes without a reading are skipped",
              r1 === 100 && HRR.count(hs) === 4 && hs.samples[2].t === inMin(7) && hs.samples[2].bpm === 150
              && hs.samples[3].t === inMin(10), JSON.stringify(hs.samples))
        check("hr: latest/avg/max/min over the stored minutes",
              HRR.latest(hs) === 100 && HRR.max(hs) === 150 && HRR.min(hs) === 100
              && Math.abs(HRR.avg(hs) - (105 + 137 + 150 + 100) / 4) < 1e-9, "" + HRR.avg(hs))

        // Once a minute
        var hp = HRR.create()
        r1 = HRR.storeSample(hp, 100, inMin(3, 2))
        check("hr: once a minute: the measurement is stored directly, for its minute",
              r1 === 100 && HRR.count(hp) === 1 && hp.samples[0].t === inMin(3)
              && hp.samples[0].bpm === 100 && hp.samples[0].n === 1)
        r1 = HRR.storeSample(hp, 104, inMin(3, 40))       // second measurement in the same minute
        check("hr: once a minute: a second measurement of the minute is averaged in",
              r1 === 102 && HRR.count(hp) === 1 && hp.samples[0].n === 2, "" + r1)
        r1 = HRR.storeSample(hp, 0, inMin(4, 2))
        check("hr: once a minute: a reading without a value is rejected", r1 === 0 && HRR.count(hp) === 1)
        r1 = HRR.storeSample(hp, 999, inMin(4, 2))
        check("hr: once a minute: an artifact is rejected", r1 === 0 && HRR.count(hp) === 1)
        r1 = HRR.storeSample(hp, 120.4, inMin(4, 59.9))
        check("hr: once a minute: values are whole bpm, snapped to the minute start",
              r1 === 120 && HRR.count(hp) === 2 && hp.samples[1].t === inMin(4) && hp.samples[1].bpm === 120)
        // Switching the rate during a hike
        var hm = HRR.create()
        HRR.setMode(hm, HRR.MODE_CONTINUOUS)
        HRR.onReading(hm, 100, inMin(1, 5))
        HRR.onReading(hm, 102, inMin(1, 6))
        HRR.setMode(hm, HRR.MODE_PER_MINUTE)
        check("hr: switching the rate stores the minute collected so far",
              hm.mode === HRR.MODE_PER_MINUTE && HRR.count(hm) === 1 && hm.samples[0].bpm === 101 && hm.acc === null)
        HRR.setMode(hm, HRR.MODE_PER_MINUTE)
        check("hr: setting the same rate again changes nothing", HRR.count(hm) === 1)
        HRR.setMode(hm, "nonsense")
        check("hr: an unknown rate falls back to once a minute", hm.mode === HRR.MODE_PER_MINUTE)
        HRR.setMode(hm, HRR.MODE_CONTINUOUS)
        check("hr: ... and continuous is accepted", hm.mode === HRR.MODE_CONTINUOUS)

        // Persistence: inside the hike record as JSON
        var hser = HRR.serialize(hs)
        check("hr: serialize: plain object with mode and samples; the partial minute is flushed",
              hser.mode === HRR.MODE_CONTINUOUS && Array.isArray(hser.samples) && hser.samples.length === 5
              && hser.samples[4].t === inMin(11) && hser.samples[4].bpm === 100 && hs.acc === null)
        var hback = HRR.restore(JSON.parse(JSON.stringify(hser)))
        check("hr: restore: the JSON round trip keeps mode, minutes, values and weights",
              hback.mode === HRR.MODE_CONTINUOUS && hback.acc === null && HRR.count(hback) === 5
              && JSON.stringify(hback.samples) === JSON.stringify(hs.samples), JSON.stringify(hback.samples))
        check("hr: restore of nothing or garbage -> a fresh record",
              HRR.count(HRR.restore(null)) === 0 && HRR.count(HRR.restore(undefined)) === 0
              && HRR.count(HRR.restore("x")) === 0 && HRR.count(HRR.restore({})) === 0
              && HRR.count(HRR.restore({ "samples": "no" })) === 0 && HRR.restore({}).mode === HRR.MODE_PER_MINUTE)
        var hbad = HRR.restore({ "mode": "sometimes", "samples": [
            null, 5, { "t": "x", "bpm": 90 }, { "t": -5, "bpm": 90 }, { "t": inMin(2), "bpm": 0 },
            { "t": inMin(2) + 500, "bpm": 400 }, { "t": inMin(3) + 999, "bpm": 130.4 },
            { "t": inMin(1), "bpm": 110 }, { "t": inMin(3), "bpm": 150, "n": 3 },
            { "t": inMin(4), "bpm": 90, "n": 0 } ] })
        check("hr: restore drops invalid samples and an unknown mode, rounds, snaps to minute starts, merges, sorts",
              hbad.mode === HRR.MODE_PER_MINUTE && HRR.count(hbad) === 3
              && hbad.samples[0].t === inMin(1) && hbad.samples[0].bpm === 110 && hbad.samples[0].n === 1
              && hbad.samples[1].t === inMin(3) && hbad.samples[1].bpm === 145 && hbad.samples[1].n === 4
              && hbad.samples[2].t === inMin(4) && hbad.samples[2].bpm === 90 && hbad.samples[2].n === 1,
              JSON.stringify(hbad.samples))
        check("hr: latest/avg/max/min of the restored record",
              HRR.latest(hbad) === 90 && HRR.max(hbad) === 145 && HRR.min(hbad) === 90
              && Math.abs(HRR.avg(hbad) - (110 + 145 + 90) / 3) < 1e-9)
        check("hr: a value is current for 15 s (continuous) resp. 150 s (once a minute)",
              HRR.isFresh(1000, 16000, HRR.MODE_CONTINUOUS) && !HRR.isFresh(1000, 16001, HRR.MODE_CONTINUOUS)
              && HRR.isFresh(1000, 151000, HRR.MODE_PER_MINUTE) && !HRR.isFresh(1000, 151001, HRR.MODE_PER_MINUTE)
              && !HRR.isFresh(0, 5000, HRR.MODE_CONTINUOUS) && !HRR.isFresh(NaN, 5000, HRR.MODE_PER_MINUTE)
              && HRR.MINUTE_MS === 60000 && HRR.MAX_BPM === 250)

        // --- hike.js: the heart rate course travels with the record ------
        var hhk = HK.begin({ "path": "/tmp/t.gpx", "fileName": "t" }, 1000)
        var hrec = HK.parse(JSON.stringify(HK.record(hhk, { "started": false }, null, NaN, 2000, HRR.serialize(hs))))
        check("hk: the record carries the heart rate course through the QSettings (JSON)",
              hrec !== null && hrec.hr.mode === HRR.MODE_CONTINUOUS && HRR.count(HRR.restore(hrec.hr)) === 5
              && HRR.restore(hrec.hr).samples[1].bpm === 137)
        var hrecOld = HK.parse(JSON.stringify(HK.record(hhk, { "started": false }, null, NaN, 2000)))
        check("hk: records without a heart rate course (<= 1.6.0) parse unchanged -> an empty course",
              hrecOld !== null && hrecOld.hr === undefined && HRR.count(HRR.restore(hrecOld.hr)) === 0)

        // --- pointAhead: walking along the track from a nearest point ------
        // (the map moves the direction arrow ahead with it). At the equator
        // one degree is exactly PI/180 * 6371 km, so metres map exactly.
        var mPerDeg = Math.PI / 180 * 6371000
        function m2deg(m) { return m / mPerDeg }
        function mAt(a, lat, lon) { return GPXJS.distanceM(a, { lat: lat, lon: lon }) }
        var east = [{ lat: 0, lon: 0 }, { lat: 0, lon: m2deg(10) }, { lat: 0, lon: m2deg(20) },
                    { lat: 0, lon: m2deg(30) }, { lat: 0, lon: m2deg(40) }]
        var rE = GPXJS.nearestOnTrack([east], 0.00001, m2deg(23))
        check("ahead: nearest result names its place (s, i, t)",
              rE && rE.s === 0 && rE.i === 3 && rE.t > 0.299 && rE.t < 0.301,
              rE ? rE.s + "/" + rE.i + "/" + rE.t : "null")
        var aE = GPXJS.pointAhead([east], rE.s, rE.i, rE.t, 5)
        check("ahead: straight track, 5 m further", mAt(aE, 0, m2deg(28)) < 0.01 && Math.abs(aE.ahead - 5) < 1e-6,
              mAt(aE, 0, m2deg(28)).toFixed(4) + " m, ahead=" + aE.ahead)
        check("ahead: direction = the vertex after the new point",
              aE.nextLat === east[3].lat && aE.nextLon === east[3].lon)
        var a0 = GPXJS.pointAhead([east], rE.s, rE.i, rE.t, 0)
        check("ahead: 0 m keeps the position and the direction",
              mAt(a0, rE.point.lat, rE.point.lon) < 1e-6 && a0.nextLon === east[3].lon && a0.ahead === 0)
        var corner = [{ lat: 0, lon: 0 }, { lat: 0, lon: m2deg(10) }, { lat: m2deg(10), lon: m2deg(10) }]
        var rC = GPXJS.nearestOnTrack([corner], 0, m2deg(8))     // on the first leg, 2 m before the corner
        check("ahead: corner fixture is on the first leg", rC && rC.i === 1 && rC.t > 0.799 && rC.t < 0.801,
              rC ? rC.s + "/" + rC.i + "/" + rC.t : "null")
        var aC = GPXJS.pointAhead([corner], rC.s, rC.i, rC.t, 5)
        check("ahead: around a corner (2 m to it, 3 m up)", mAt(aC, m2deg(3), m2deg(10)) < 0.01,
              mAt(aC, m2deg(3), m2deg(10)).toFixed(4) + " m")
        check("ahead: direction after the corner", aC.nextLat === corner[2].lat && aC.nextLon === corner[2].lon)
        var aC0 = GPXJS.pointAhead([corner], rC.s, rC.i, rC.t, 2)
        check("ahead: landing exactly on a vertex looks past it",
              mAt(aC0, 0, m2deg(10)) < 1e-6 && aC0.nextLat === corner[2].lat && aC0.nextLon === corner[2].lon)
        var gapSegs = [[{ lat: 0, lon: 0 }, { lat: 0, lon: m2deg(10) }],
                       [{ lat: 0, lon: m2deg(20) }, { lat: 0, lon: m2deg(30) }]]
        var rG = GPXJS.nearestOnTrack(gapSegs, 0, m2deg(10))
        var aG = GPXJS.pointAhead(gapSegs, rG.s, rG.i, rG.t, 5)
        check("ahead: a gap between segments is a leg", mAt(aG, 0, m2deg(15)) < 0.01
              && aG.nextLon === gapSegs[1][0].lon, rG.s + "/" + rG.i + "/" + rG.t)
        var aEnd = GPXJS.pointAhead(gapSegs, rG.s, rG.i, rG.t, 1000)
        check("ahead: stops at the end of the track", Math.abs(aEnd.ahead - 20) < 1e-6
              && mAt(aEnd, 0, m2deg(30)) < 1e-6, "ahead=" + aEnd.ahead)
        check("ahead: direction at the end continues the last leg",
              Math.abs(aEnd.nextLon - m2deg(40)) < 1e-12 && aEnd.nextLat === 0)
        var dup = [{ lat: 0, lon: 0 }, { lat: 0, lon: 0 }, { lat: 0, lon: m2deg(10) }]
        var rD = GPXJS.nearestOnTrack([dup], 0, 0)
        var aD = GPXJS.pointAhead([dup], rD.s, rD.i, rD.t, 4)
        check("ahead: a zero-length leg is skipped", mAt(aD, 0, m2deg(4)) < 0.01)
        var aS = GPXJS.pointAhead([[{ lat: 1, lon: 1 }]], 0, 0, undefined, 5)
        check("ahead: single point -> stays, no direction", aS && aS.ahead === 0 && isNaN(aS.nextLat))

        // --- pointTriangleDist: dot against the direction arrow -------------
        check("tri: inside is 0", GPXJS.pointTriangleDist(2, 2, 0, 0, 10, 0, 0, 10) === 0)
        check("tri: nearest edge", Math.abs(GPXJS.pointTriangleDist(5, -3, 0, 0, 10, 0, 0, 10) - 3) < 1e-9)
        check("tri: nearest corner", Math.abs(GPXJS.pointTriangleDist(-3, -4, 0, 0, 10, 0, 0, 10) - 5) < 1e-9)
        check("tri: hypotenuse", Math.abs(GPXJS.pointTriangleDist(8, 8, 0, 0, 10, 0, 0, 10) - 3 * Math.sqrt(2)) < 1e-6)
        check("tri: a point on the border is inside", GPXJS.pointTriangleDist(5, 0, 0, 0, 10, 0, 0, 10) === 0)

        // --- clipSegment: track legs against the view (0..10 square) --------
        function clip(x0, y0, x1, y1)
        {
            return GPXJS.clipSegment(x0, y0, x1, y1, 0, 0, 10, 10)
        }
        function near(c, ax, ay, bx, by)
        {
            return c && Math.abs(c.x0 - ax) < 1e-9 && Math.abs(c.y0 - ay) < 1e-9
                    && Math.abs(c.x1 - bx) < 1e-9 && Math.abs(c.y1 - by) < 1e-9
        }
        check("clip: fully inside stays", near(clip(2, 3, 7, 8), 2, 3, 7, 8))
        check("clip: leaving to the right ends at the edge", near(clip(2, 5, 20, 5), 2, 5, 10, 5))
        check("clip: entering from the left starts at the edge", near(clip(-4, 5, 6, 5), 0, 5, 6, 5))
        check("clip: crossing the whole view", near(clip(-4, 5, 24, 5), 0, 5, 10, 5))
        check("clip: vertical crossing", near(clip(5, -3, 5, 20), 5, 0, 5, 10))
        check("clip: diagonal through the corner", near(clip(-5, -5, 15, 15), 0, 0, 10, 10))
        check("clip: diagonal cut twice", near(clip(-5, 2, 15, 8), 0, 3.5, 10, 6.5))
        check("clip: both outside on the same side -> null", clip(-5, 2, -1, 9) === null)
        check("clip: passing below the view -> null", clip(-5, 12, 5, 20) === null)
        check("clip: parallel inside", near(clip(-4, 5, 14, 5), 0, 5, 10, 5))
        check("clip: parallel outside -> null", clip(-4, 12, 14, 12) === null)
        check("clip: a point inside", near(clip(5, 5, 5, 5), 5, 5, 5, 5))
        check("clip: a point outside -> null", clip(15, 5, 15, 5) === null)

        // --- fixevidence: is a position update a real fix? ------------------
        // Satellites as the app gets them from the SatelliteSource: objects
        // with a signalStrength (MTK scale, dBHz-like integers).
        function sats() {
            var a = []
            for (var i = 0; i < arguments.length; i++)
                a.push({ "signalStrength": arguments[i] })
            return a
        }
        check("ev: signature = sorted rounded signals > 0",
              FE.signature(sats(31, 0, 12.4, 19, -3, NaN, 7)) === "7,12,19,31",
              FE.signature(sats(31, 0, 12.4, 19, -3, NaN, 7)))
        check("ev: signature ignores missing signal", FE.signature([{}, null]) === "")
        var st = { sigMs: 0, changedMs: 0, usable: 0, max: 0, count: 0, sig: "" }
        // outdoor picture: 14 in view, 13 with signal, 11 of them >= 20
        FE.satUpdate(st, sats(37, 33, 30, 27, 26, 25, 24, 23, 22, 21, 20, 19, 13, 0), 1000)
        check("ev: satellite update counts usable, max, in view",
              st.usable === 11 && st.max === 37 && st.count === 14 && st.sigMs === 1000 && st.changedMs === 1000,
              "usable=" + st.usable + " max=" + st.max + " count=" + st.count)
        check("ev: outdoor fix with 2 m accuracy is evidence", FE.rejectReason(2, st, 1500, 15000) === "")
        check("ev: accuracy at the limit (50 m) is fine", FE.rejectReason(50, st, 1500, 15000) === "")
        check("ev: accuracy beyond the limit", FE.rejectReason(50.5, st, 1500, 15000) === "no usable accuracy")
        check("ev: no accuracy (NaN / negative)", FE.rejectReason(NaN, st, 1500, 15000) === "no usable accuracy"
              && FE.rejectReason(-1, st, 1500, 15000) === "no usable accuracy")
        // the same picture again: nothing changed -> changedMs stays
        FE.satUpdate(st, sats(37, 33, 30, 27, 26, 25, 24, 23, 22, 21, 20, 19, 13, 0), 2000)
        check("ev: identical picture does not count as a change", st.changedMs === 1000 && st.sigMs === 2000)
        // one signal moved by a dB: change
        FE.satUpdate(st, sats(38, 33, 30, 27, 26, 25, 24, 23, 22, 21, 20, 19, 13, 0), 3000)
        check("ev: a moved signal is a change", st.changedMs === 3000)
        // exactly four usable satellites: still evidence; three: not
        FE.satUpdate(st, sats(45, 30, 20, 19.9, 5, 0), 4000)
        check("ev: 20 counts as usable, 19.9 does not", st.usable === 3 && st.max === 45, "usable=" + st.usable)
        check("ev: three usable satellites are no evidence (a 3D fix needs four)",
              FE.rejectReason(2, st, 4000, 15000) === "only 3 satellites with signal",
              FE.rejectReason(2, st, 4000, 15000))
        FE.satUpdate(st, sats(45, 30, 20, 20, 5), 5000)
        check("ev: four usable satellites are evidence", FE.rejectReason(2, st, 5000, 15000) === "")
        // indoors: the almanac list is still there, nobody has signal
        FE.satUpdate(st, sats(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0), 6000)
        check("ev: indoor picture: 12 in view, none with signal",
              st.count === 12 && st.usable === 0 && FE.rejectReason(2, st, 6000, 15000) === "only 0 satellites with signal")
        // frozen: updates keep coming (fresh), but the picture does not change
        // (indoors 12.12.: 1/12 unchanged for two hours)
        FE.satUpdate(st, sats(37, 33, 30, 27, 26, 25, 24, 23), 10000)
        check("ev: fresh and changed -> evidence", FE.rejectReason(3, st, 20000, 25000) === "")
        FE.satUpdate(st, sats(37, 33, 30, 27, 26, 25, 24, 23), 70000)
        check("ev: identical picture 60 s later: still evidence",
              FE.rejectReason(3, st, 70000, 25000) === "", FE.rejectReason(3, st, 70000, 25000))
        FE.satUpdate(st, sats(37, 33, 30, 27, 26, 25, 24, 23), 71000)
        check("ev: picture unchanged for 61 s -> no evidence (frozen)",
              FE.rejectReason(3, st, 71000, 25000) === "satellite picture frozen",
              FE.rejectReason(3, st, 71000, 25000))
        FE.satUpdate(st, sats(36, 33, 30, 27, 26, 25, 24, 23), 72000)
        check("ev: one signal moves -> the picture is alive again", FE.rejectReason(3, st, 72000, 25000) === "")
        // stale: no satellite update for longer than the fix timeout
        FE.satUpdate(st, sats(37, 33, 30, 27), 200000)
        check("ev: satellite info older than the timeout -> no evidence",
              FE.rejectReason(3, st, 200000 + 25001, 25000) === "satellite info is stale")
        check("ev: satellite info just inside the timeout -> evidence",
              FE.rejectReason(3, st, 200000 + 25000, 25000) === "")
        check("ev: no satellite info at all (before the first update)",
              FE.rejectReason(3, { sigMs: 0, changedMs: 0, usable: 0, max: 0, count: 0, sig: "" }, 1, 15000)
              === "no satellite info"
              && FE.rejectReason(3, null, 1, 15000) === "no satellite info")
        check("ev: an empty list after a loss is no evidence",
              (FE.satUpdate(st, [], 300000), st.usable === 0 && st.count === 0
               && FE.rejectReason(3, st, 300000, 15000) === "only 0 satellites with signal"))
        check("ev: thresholds as documented", FE.MAX_ACCURACY_M === 50 && FE.MIN_SIGNAL === 20 && FE.MIN_SATS === 4)

        // --- heading.js: course over ground for the course-up map --------
        // (1.4.13 experiment; since 1.4.14 the receiver's course is the
        // primary source, the positions are the fallback)
        function m2lat(m) { return m / 111195 }                       // metres -> degrees of latitude
        function m2lon(m) { return m / (111195 * Math.cos(50 * Math.PI / 180)) }
        function hdNear(a, b) { return isFinite(a) && Math.abs(HD.angDiff(a, b)) < 1e-3 }
        // Walks n fixes of stepM metres towards deg, starting at the
        // state's ANCHOR (so that every walk is exactly one direction; the
        // first walk starts at lat0/lon0, whose first fix sets the anchor),
        // dtMs apart, 3 m accuracy, all trusted.
        var tms = 0
        function walk(h, deg, stepM, n, dtMs) {
            var lat = isFinite(h.anchorLat) ? h.anchorLat : lat0
            var lon = isFinite(h.anchorLon) ? h.anchorLon : lon0
            for (var i = 1; i <= n; i++) {
                var r = deg * Math.PI / 180
                lat += m2lat(Math.cos(r) * stepM)
                lon += m2lon(Math.sin(r) * stepM)
                tms += (dtMs || 1000)
                HD.onFix(h, { "lat": lat, "lon": lon, "ms": tms, "accuracy": 3, "reliable": true })
            }
        }
        var lat0 = 50.0, lon0 = 8.0
        check("hd: bearing north = 0, east = 90, south = 180, west = 270",
              HD.bearingDeg(lat0, lon0, lat0 + 0.001, lon0) === 0
              && Math.abs(HD.bearingDeg(lat0, lon0, lat0, lon0 + 0.001) - 90) < 1e-9
              && Math.abs(HD.bearingDeg(lat0, lon0, lat0 - 0.001, lon0) - 180) < 1e-9
              && Math.abs(HD.bearingDeg(lat0, lon0, lat0, lon0 - 0.001) - 270) < 1e-9)
        check("hd: bearing north-east (20 m, 20 m) = 45",
              Math.abs(HD.bearingDeg(lat0, lon0, lat0 + m2lat(20), lon0 + m2lon(20)) - 45) < 0.01,
              HD.bearingDeg(lat0, lon0, lat0 + m2lat(20), lon0 + m2lon(20)).toFixed(4))
        check("hd: bearing is 0..360 (359.x stays below 360)",
              HD.bearingDeg(lat0, lon0, lat0 + 1, lon0 - 1e-9) > 359.999 && HD.bearingDeg(0, 0, 1, 0) === 0)
        check("hd: angDiff wraps (-180..180)", HD.angDiff(10, 350) === 20 && HD.angDiff(350, 10) === -20
              && HD.angDiff(180, 0) === -180 && HD.angDiff(0, 180) === -180 && HD.angDiff(90, 90) === 0)
        check("hd: fresh state: no course, no anchor", isNaN(HD.create().course) && isNaN(HD.create().anchorLat))
        check("hd: displacement needed: 8 m, with coarse fixes up to 30 m (2.5 x accuracy)",
              HD.minDistM(NaN) === 8 && HD.minDistM(-1) === 8 && HD.minDistM(3) === 8
              && HD.minDistM(6) === 15 && HD.minDistM(12) === 30 && HD.minDistM(50) === 30)
        check("hd: thresholds as documented", HD.MIN_DIST_M === 8 && HD.MAX_DIST_M === 30
              && HD.MIN_SPEED_MPS === 0.5 && HD.RECEIVER_SMOOTH === 0.3 && HD.POS_SMOOTH === 0.5
              && HD.TURN_DEG === 50 && HD.CONFIRM_DEG === 50 && HD.QUANTUM_DEG === 1)
        var hw = HD.create()
        walk(hw, 0, 3, 3)                        // 6 m from the anchor: below the 8 m
        check("hd: 6 m of walking: no course yet (anchor set)", isNaN(hw.course) && isFinite(hw.anchorLat))
        walk(hw, 0, 3, 4)                        // up to 15 m: 9 m from the anchor
        check("hd: after 9 m north the course is north (source positions)", hdNear(hw.course, 0) && hw.source === "positions", hw.course)
        walk(hw, 0, 3, 10)                       // 30 m more north
        check("hd: walking straight keeps the course", hdNear(hw.course, 0), hw.course)
        // one outlier: a single fix 15 m to the east, then straight on
        walk(hw, 90, 15, 1)
        check("hd: a single sideways outlier does not turn the course (pending)",
              hdNear(hw.course, 0) && isFinite(hw.pending), hw.course)
        walk(hw, 0, 3, 5)                        // 15 m north of the outlier
        check("hd: ... and is dropped when the next segment runs straight on",
              hdNear(hw.course, 0) && isNaN(hw.pending), hw.course)
        // a real turn: 90 deg east, confirmed by the next segment
        walk(hw, 90, 3, 4)                       // 12 m east
        check("hd: a right turn is pending after its first segment",
              hdNear(hw.course, 0) && isFinite(hw.pending), hw.course)
        walk(hw, 90, 3, 4)                       // 12 m more east
        check("hd: ... and taken once the next segment points the same way (90)", hdNear(hw.course, 90), hw.course)
        // small deviations are smoothed in (SMOOTH share of the difference)
        walk(hw, 100, 3, 4)                      // 12 m at 100 deg
        check("hd: a 10 deg deviation moves the course by 5 deg (SMOOTH 0.5)", hdNear(hw.course, 95), hw.course)
        // standing still: the position drifts 12 m in 120 s (0.1 m/s)
        var hs = HD.create()
        walk(hs, 0, 3, 5)
        walk(hs, 90, 12, 1, 120000)
        check("hd: drifting while standing (0.1 m/s) does not turn the course",
              hdNear(hs.course, 0) && isNaN(hs.pending), hs.course)
        // walking slowly is still walking: 9 m in 10 s (0.9 m/s) count...
        var hslow = HD.create()
        walk(hslow, 0, 3, 5, 5000)
        check("hd: 0.9 m/s is enough for a course", hdNear(hslow.course, 0), hslow.course)
        // ... but 9 m in 20 s (0.45 m/s) is standing (drift)
        var hslow2 = HD.create()
        walk(hslow2, 0, 3, 5, 10000)
        check("hd: 0.45 m/s counts as standing: no course", isNaN(hslow2.course), hslow2.course)
        // across north: 350 -> 10 is a 20 deg change, not 340
        var h3 = HD.create()
        walk(h3, 350, 3, 5)
        walk(h3, 10, 3, 4)
        check("hd: course across north wraps (350 + 0.5 x 20 = 360 = 0)", hdNear(h3.course, 0), h3.course)
        // switchback: 180 deg, pending then confirmed
        var h4 = HD.create()
        walk(h4, 0, 3, 5)
        walk(h4, 180, 3, 4)
        check("hd: a 180 deg turn is pending after its first segment",
              hdNear(h4.course, 0) && isFinite(h4.pending))
        walk(h4, 180, 3, 4)
        check("hd: ... and confirmed", hdNear(h4.course, 180), h4.course)
        // coarse fixes: the displacement needed grows with the accuracy
        var h5 = HD.create()
        var cLat = lat0, cLon = lon0, i5
        for (i5 = 0; i5 < 3; i5++) {             // 9 m east with 12 m accuracy
            cLon += m2lon(3)
            HD.onFix(h5, { "lat": cLat, "lon": cLon, "ms": tms += 1000, "accuracy": 12, "reliable": true })
        }
        check("hd: with 12 m accuracy 9 m of walking are not enough (30 m needed)", isNaN(h5.course))
        for (i5 = 0; i5 < 10; i5++) {            // 39 m in total
            cLon += m2lon(3)
            HD.onFix(h5, { "lat": cLat, "lon": cLon, "ms": tms += 1000, "accuracy": 12, "reliable": true })
        }
        check("hd: ... and enough once the accuracy-scaled displacement is reached",
              hdNear(h5.course, 90), h5.course)
        // fixes without evidence only re-anchor: no segment across them
        var h6 = HD.create()
        walk(h6, 0, 3, 5)                        // course north
        HD.onFix(h6, { "lat": h6.anchorLat, "lon": lon0 + m2lon(60), "ms": tms += 1000,
                        "accuracy": 2, "reliable": false })          // fake fix 60 m east
        walk(h6, 0, 3, 4)                        // 12 m north of it, trusted
        check("hd: no segment spans a fix without evidence (anchor reset, no turn)",
              hdNear(h6.course, 0) && isNaN(h6.pending), h6.course)
        // pause/resume: reanchor keeps the course, the next fix re-anchors
        var h7 = HD.create()
        walk(h7, 45, 3, 5)
        HD.reanchor(h7)
        check("hd: reanchor keeps the course and forgets the anchor",
              hdNear(h7.course, 45) && isNaN(h7.anchorLat) && isNaN(h7.pending))
        walk(h7, 45, 3, 1)
        check("hd: after reanchor the first fix only sets the anchor",
              hdNear(h7.course, 45) && isFinite(h7.anchorLat))
        // --- receiver course (primary source since 1.4.14): one sample per fix
        function rc(h, deg, speed) {
            tms += 500
            return HD.onFix(h, { "lat": lat0, "lon": lon0, "ms": tms, "accuracy": 3, "reliable": true,
                                 "course": deg, "speed": speed })
        }
        var hr = HD.create()
        rc(hr, 90, 1.2)
        check("hd: receiver course: first sample taken as is, source receiver, fallback anchor reset",
              hdNear(hr.course, 90) && hr.source === "receiver" && isNaN(hr.anchorLat) && hdNear(hr.receiver, 90), hr.course)
        rc(hr, 100, 1.2)
        check("hd: receiver course: within 50 deg smoothed by 0.3 per sample (90 -> 93)", hdNear(hr.course, 93), hr.course)
        // The Pike's speed figure reads 0.0 m/s while walking slowly (13.12.):
        // the course is used whatever the speed says
        rc(hr, 93, 0.0)
        check("hd: receiver course is used at 0.0 m/s too (no speed gate)", hdNear(hr.course, 93) && hdNear(hr.receiver, 93), hr.course)
        rc(hr, 300, 0.0)
        check("hd: receiver course: a large deviation is pending first (map stays), whatever the speed",
              hdNear(hr.course, 93) && isFinite(hr.pending), hr.course)
        rc(hr, 302, 0.0)
        check("hd: receiver course: ... confirmed by the next sample -> taken as it is (302; no blending at ~180 deg)",
              hdNear(hr.course, 302) && isNaN(hr.pending), hr.course)
        rc(hr, 120, 0.0)
        rc(hr, 302, 1.0)
        check("hd: receiver course: a single outlier (even at 0.0 m/s) does not turn the course", hdNear(hr.course, 302), hr.course)
        rc(hr, 302, NaN)
        check("hd: receiver course without a speed figure is fine", hdNear(hr.course, 302) && hdNear(hr.receiver, 302), hr.course)
        // 45 deg is within TURN_DEG now (50): smoothed, not pending
        rc(hr, 347, 0.5)
        check("hd: receiver course: 45 deg off is smoothed (not a turn): 302 -> 315.5", hdNear(hr.course, 315.5) && isNaN(hr.pending), hr.course)
        rc(hr, 100, 0.5)
        rc(hr, 200, 0.5)
        check("hd: receiver course: two different outliers in a row are both dropped (rejection branch)",
              hdNear(hr.course, 315.5) && isNaN(hr.pending), hr.course)
        // no receiver course -> fallback over the positions
        var hr3 = HD.create()
        rc(hr3, NaN, NaN)
        check("hd: no receiver course -> fallback: first fix only sets the anchor", isNaN(hr3.course) && isFinite(hr3.anchorLat))
        walk(hr3, 0, 3, 4)
        check("hd: no receiver course -> course from the positions (source positions)",
              hdNear(hr3.course, 0) && hr3.source === "positions", hr3.course)
        rc(hr3, 120, 1.0)
        check("hd: receiver course takes over from the position course (120 vs 0: pending)", hdNear(hr3.course, 0) && isFinite(hr3.pending), hr3.course)
        rc(hr3, 118, 1.0)
        check("hd: ... and is confirmed -> taken (118)", hdNear(hr3.course, 118) && hr3.source === "receiver", hr3.course)
        // differs: NaN aware (1.4.13 logged a line per fix: NaN assigned to NaN)
        check("hd: differs is NaN aware (NaN -> NaN is no change)",
              HD.differs(NaN, NaN) === false && HD.differs(NaN, 5) === true && HD.differs(5, NaN) === true
              && HD.differs(5, 5) === false && HD.differs(5, 6) === true)
        // the shown course changes only by at least the quantum (1 deg)
        check("hd: shown course changes by >= 1 deg only (or to/from none)",
              HD.display(10, 10.4) === 10 && HD.display(10, 10.9) === 10 && HD.display(10, 11) === 11
              && HD.display(10, 9) === 9 && HD.display(359, 0.5) === 0.5 && isNaN(HD.display(10, NaN)) && HD.display(NaN, 5) === 5)

        // --- gpx.js: elevation (<ele>) of the track points (1.8.0) --------
        var gpxEle = '<gpx version="1.1" creator="test">' +
            '<trk><name>Ele</name><trkseg>' +
            '<trkpt lat="50.0000" lon="8.0000"><ele>600</ele></trkpt>' +
            '<trkpt lat="50.0005" lon="8.0000"><ele> 630.5 </ele></trkpt>' +
            '<trkpt lat="50.0010" lon="8.0000"/>' +
            '</trkseg><trkseg>' +
            '<trkpt lat="50.0000" lon="8.0005"><ele>abc</ele></trkpt>' +
            '<trkpt lat="50.0000" lon="8.0010"><ele>620</ele></trkpt>' +
            '</trkseg></trk>' +
            '<rte><rtept lat="51" lon="9"><ele>100.5</ele></rtept></rte></gpx>'
        var tE = GPXJS.parseGpx(gpxEle)
        check("ele: parse: <ele> of trkpt, with surrounding whitespace",
              tE && tE.segments[0][0].ele === 600 && tE.segments[0][1].ele === 630.5)
        check("ele: parse: self-closing point and garbage <ele> -> NaN; the geometry is unaffected",
              tE && tE.pointCount === 6 && isNaN(tE.segments[0][2].ele) && isNaN(tE.segments[1][0].ele)
              && tE.segments[0][2].lat === 50.001 && tE.segments[1][0].lon === 8.0005)
        check("ele: parse: rtept carries <ele> too", tE && tE.segments[2][0].ele === 100.5)
        check("ele: parse: points of a track without <ele> -> NaN (nothing added to the counts)",
              isNaN(t.segments[0][0].ele) && t.pointCount === 5)
        var t2e = GPXJS.parseGpx('<gpx><trk><trkpt lat="1" lon="2"/><trkpt lat="1.001" lon="2"/></trk></gpx>')
        check("ele: parse: the naked fallback still works with self-closing points", t2e && t2e.pointCount === 2)

        // Profile and ascent/descent: a line at the equator (10 m per point)
        function eleProfile(eles) {
            var seg = []
            for (var i = 0; i < eles.length; i++)
                seg.push({ lat: 0, lon: m2deg(10 * i), ele: eles[i] })
            return GPXJS.elevationProfile([seg], GPXJS.trackLengths([seg]))
        }
        var prof = eleProfile([100, 105, 120, 118, 95, NaN, 100])
        check("ele: profile: one entry per vertex, along in metres, NaN without <ele>",
              prof.length === 7 && prof[0].along === 0 && Math.abs(prof[3].along - 30) < 1e-6
              && prof[2].ele === 120 && isNaN(prof[5].ele))
        check("ele: elevationAt: vertices, interpolated on a leg, clamped at both ends",
              GPXJS.elevationAt(prof, 0) === 100 && GPXJS.elevationAt(prof, 20) === 120
              && Math.abs(GPXJS.elevationAt(prof, 15) - 112.5) < 1e-9 && Math.abs(GPXJS.elevationAt(prof, 35) - 106.5) < 1e-9
              && GPXJS.elevationAt(prof, -5) === 100 && GPXJS.elevationAt(prof, 999) === 100)
        check("ele: elevationAt: NaN without data on the leg, without a profile, without a position",
              isNaN(GPXJS.elevationAt(prof, 45)) && isNaN(GPXJS.elevationAt(prof, 55))
              && isNaN(GPXJS.elevationAt(null, 5)) && isNaN(GPXJS.elevationAt([], 5)) && isNaN(GPXJS.elevationAt(prof, NaN)))
        var eAll = GPXJS.elevationFrom(prof)
        check("ele: whole track, threshold 10: +20 (100->120, the 5 m step ignored) +5 at the end, -25 (120->95): up 25 / down 25 = net 0",
              eAll.up === 25 && eAll.down === 25, JSON.stringify(eAll))
        var eMid = GPXJS.elevationFrom(prof, 15)
        check("ele: from 15 m (112.5): down 17.5 (to 95), up 5 (to 100) = net -12.5", eMid.up === 5 && eMid.down === 17.5, JSON.stringify(eMid))
        var eSec = GPXJS.elevationFrom(prof, 15, 10, 35)
        check("ele: section 15..35 m (112.5 -> 106.5): only the net rest counts (down 6)",
              eSec.up === 0 && Math.abs(eSec.down - 6) < 1e-9, JSON.stringify(eSec))
        var eNone = GPXJS.elevationFrom(prof, 45, 10, 55)
        check("ele: section without elevation data -> NaN", isNaN(eNone.up) && isNaN(eNone.down))
        var eEnd = GPXJS.elevationFrom(prof, 55)
        check("ele: from a point without data: the first value is the reference (100 -> 100: 0/0)", eEnd.up === 0 && eEnd.down === 0)
        var eNoneAll = GPXJS.elevationFrom(eleProfile([NaN, NaN]), 0)
        check("ele: track without any <ele> -> NaN; no profile -> NaN",
              isNaN(eNoneAll.up) && isNaN(eNoneAll.down)
              && isNaN(GPXJS.elevationFrom(null, 0).up) && isNaN(GPXJS.elevationFrom([], 0).down))
        var eClamp = GPXJS.elevationFrom(prof, -500, 10, 999)
        check("ele: from/to are clamped to the track (whole track here)", eClamp.up === 25 && eClamp.down === 25)
        var eRev = GPXJS.elevationFrom(prof, 30, 10, 10)
        check("ele: to before from -> an empty section (0/0)", eRev.up === 0 && eRev.down === 0)
        // GPS noise: +-3 m wobble on a flat stretch -- the threshold keeps it at 0,
        // the plain sum (threshold 0) makes 12 m of it
        var noise = eleProfile([100, 103, 100, 103, 100])
        var eNoise = GPXJS.elevationFrom(noise)
        var ePlain = GPXJS.elevationFrom(noise, 0, 0)
        check("ele: +-3 m noise on flat ground: 0/0 with the threshold, 6/6 without",
              eNoise.up === 0 && eNoise.down === 0 && ePlain.up === 6 && ePlain.down === 6,
              JSON.stringify(eNoise) + " " + JSON.stringify(ePlain))
        // Several segments: the gap between them is a leg (as in trackLengths)
        var gapEle = [[{ lat: 0, lon: 0, ele: 10 }, { lat: 0, lon: m2deg(10), ele: 20 }],
                      [{ lat: 0, lon: m2deg(20), ele: 5 }, { lat: 0, lon: m2deg(30), ele: 15 }]]
        var gapProf = GPXJS.elevationProfile(gapEle, GPXJS.trackLengths(gapEle))
        var eGap = GPXJS.elevationFrom(gapProf, 0, 10)
        check("ele: a gap between segments counts as a leg (10 -> 20 -> 5 -> 15: up 20 / down 15, net +5)",
              gapProf.length === 4 && Math.abs(gapProf[2].along - 20) < 1e-6
              && Math.abs(GPXJS.elevationAt(gapProf, 15) - 12.5) < 1e-9 && eGap.up === 20 && eGap.down === 15,
              JSON.stringify(eGap))
        check("ele: default threshold 10 m (user's choice)", GPXJS.ELE_THRESHOLD_M === 10
              && GPXJS.elevationFrom(prof, 0, undefined).up === 25)
        // --- stats.js: average speed (1.8.0) from the distance really walked
        var spS = ST.create()
        check("st: speed NaN before the statistics start", isNaN(ST.speedKmh(spS, 1000)))
        ST.onTrack(spS, 0, true, 0)
        check("st: speed NaN without elapsed time", isNaN(ST.speedKmh(spS, 0)))
        ST.onPosition(spS, 50, 8, 5, 0)                                  // anchor
        for (var si = 1; si <= 4; si++)
            ST.onPosition(spS, 50, 8 + stLonDeg(25 * si), 5, si * 30000) // 100 m in 120 s
        ST.onProgress(spS, 100)
        check("st: speed 100 m in 120 s = 3.0 km/h", Math.abs(ST.speedKmh(spS, 120000) - 3) < 1e-9)
        ST.setPlaying(spS, false, 120000)
        ST.setPlaying(spS, true, 1000000)
        check("st: speed excludes pauses (same 3.0 km/h right after resuming 15 min later)",
              Math.abs(ST.speedKmh(spS, 1000000) - 3) < 1e-9 && Math.abs(ST.speedKmh(spS, 1020000) - 100 * 3600 / 140000) < 1e-9)

        // --- units.js (1.9.0): m / km or feet / miles ---------------------
        check("units: metric strings unchanged (what the app showed up to 1.8.0)",
              UN.fmtKm(false, 0) === "0.0 km" && UN.fmtKm(false, 1234) === "1.2 km" && UN.fmtKm(false, 12400) === "12.4 km" && UN.fmtKm(false, NaN) === ""
              && UN.fmtDist(false, 70) === "70 m" && UN.fmtDist(false, 68.2) === "70 m" && UN.fmtDist(false, 1567.8) === "1.57 km"
              && UN.fmtDist(false, 12345) === "12 km" && UN.fmtDist(false, NaN) === ""
              && UN.fmtDistM(false, 12.4) === "12 m" && UN.fmtDistM(false, 1567.8) === "1.57 km" && UN.fmtDistM(false, NaN) === ""
              && UN.fmtEle(false, 320) === "320 m" && UN.fmtEle(false, 95.5) === "96 m" && UN.fmtEle(false, 0) === "0 m" && UN.fmtEle(false, NaN) === ""
              && UN.fmtAlt(false, 600) === "600 m" && UN.fmtAcc(false, 5) === "± 5 m" && UN.fmtAcc(false, NaN) === ""
              && UN.fmtSpeed(false, 3) === "3.0 km/h" && UN.fmtSpeed(false, 2.571) === "2.6 km/h" && UN.fmtSpeed(false, NaN) === ""
              && UN.zoomNearM(false) === 50 && UN.zoomFarM(false) === 500)
        check("units: walked / to go in feet below 1000 ft, then miles with two decimals, whole miles from 10 mi",
              UN.fmtKm(true, 0) === "0 ft" && UN.fmtKm(true, 100) === "328 ft" && UN.fmtKm(true, 304) === "997 ft"
              && UN.fmtKm(true, 305) === "0.19 mi" && UN.fmtKm(true, 2345) === "1.46 mi" && UN.fmtKm(true, 12345) === "7.67 mi"
              && UN.fmtKm(true, 16093.44) === "10 mi" && UN.fmtKm(true, 18500) === "11 mi" && UN.fmtKm(true, NaN) === "",
              UN.fmtKm(true, 305) + " " + UN.fmtKm(true, 2345) + " " + UN.fmtKm(true, 12345))
        check("units: scale label: feet in a 10 ft raster up to a mile, miles with one decimal up to 10 mi, whole above",
              UN.fmtDist(true, 50) === "160 ft" && UN.fmtDist(true, 500) === "1640 ft" && UN.fmtDist(true, 45.72) === "150 ft"
              && UN.fmtDist(true, 457.2) === "1500 ft" && UN.fmtDist(true, 1609.344) === "1.0 mi" && UN.fmtDist(true, 2000) === "1.2 mi"
              && UN.fmtDist(true, 25000) === "16 mi" && UN.fmtDist(true, NaN) === "",
              UN.fmtDist(true, 50) + " " + UN.fmtDist(true, 45.72) + " " + UN.fmtDist(true, 457.2))
        check("units: distance to the track, altitude, ascent/descent and accuracy in whole feet; speed in mph",
              UN.fmtDistM(true, 12) === "39 ft" && UN.fmtDistM(true, 1000) === "3280 ft" && UN.fmtDistM(true, NaN) === ""
              && UN.fmtAlt(true, 600) === "1969 ft" && UN.fmtEle(true, 70) === "230 ft" && UN.fmtEle(true, 100) === "328 ft"
              && UN.fmtEle(true, NaN) === "" && UN.fmtAcc(true, 5) === "± 16 ft" && UN.fmtAcc(true, NaN) === ""
              && UN.fmtSpeed(true, 3) === "1.9 mph" && UN.fmtSpeed(true, 5) === "3.1 mph" && UN.fmtSpeed(true, NaN) === "",
              UN.fmtAlt(true, 600) + " " + UN.fmtAcc(true, 5) + " " + UN.fmtSpeed(true, 3))
        check("units: zoom levels 150 ft / 1500 ft correspond roughly to 50 m / 500 m",
              Math.abs(UN.zoomNearM(true) - 45.72) < 1e-9 && Math.abs(UN.zoomFarM(true) - 457.2) < 1e-9
              && UN.zoomNearM(true) < 50 && UN.zoomFarM(true) < 500 && UN.FT_PER_M === 1 / 0.3048)
        // Distance to the next turn (2.2.0)
        check("units: distance to the next turn -- whole metres to 100 m, 10 m steps to 1 km, then km with one decimal",
              UN.fmtAhead(false, 0) === "0 m" && UN.fmtAhead(false, 12.4) === "12 m" && UN.fmtAhead(false, 99.9) === "100 m"
              && UN.fmtAhead(false, 104) === "100 m" && UN.fmtAhead(false, 106) === "110 m" && UN.fmtAhead(false, 346) === "350 m"
              && UN.fmtAhead(false, 999) === "1000 m" && UN.fmtAhead(false, 1000) === "1.0 km" && UN.fmtAhead(false, 1234) === "1.2 km"
              && UN.fmtAhead(false, 12345) === "12.3 km" && UN.fmtAhead(false, NaN) === "",
              UN.fmtAhead(false, 12.4) + " " + UN.fmtAhead(false, 346) + " " + UN.fmtAhead(false, 1234))
        check("units: distance to the next turn in feet / miles -- whole feet to 300 ft, 10 ft steps to 1000 ft, then miles like to go",
              UN.fmtAhead(true, 0) === "0 ft" && UN.fmtAhead(true, 55.6) === "182 ft" && UN.fmtAhead(true, 91.44) === "300 ft"
              && UN.fmtAhead(true, 100) === "330 ft" && UN.fmtAhead(true, 200) === "660 ft" && UN.fmtAhead(true, 250) === "820 ft"
              && UN.fmtAhead(true, 1500) === "0.93 mi" && UN.fmtAhead(true, 1609.344) === "1.00 mi" && UN.fmtAhead(true, 20000) === "12 mi"
              && UN.fmtAhead(true, NaN) === "",
              UN.fmtAhead(true, 55.6) + " " + UN.fmtAhead(true, 200) + " " + UN.fmtAhead(true, 1500))

        // --- turnalert.js (1.9.0): turn points of a track -----------------
        function taGeo(n, e) {
            return { "lat": 50.0 + n / (Math.PI / 180 * 6371000),
                     "lon": 8.0 + e / (Math.PI / 180 * 6371000 * Math.cos(50 * Math.PI / 180)) }
        }
        // A one-segment track from metre offsets (north, east)
        function taPath(pts) {
            var seg = []
            for (var i = 0; i < pts.length; i++)
                seg.push(taGeo(pts[i][0], pts[i][1]))
            return [seg]
        }
        // L: 100 m north, 90 deg right, 100 m east (a point every 10 m)
        var lPts = []
        for (var li = 0; li <= 10; li++) lPts.push([10 * li, 0])
        for (var lj = 1; lj <= 10; lj++) lPts.push([100, 10 * lj])
        var lTrack = taPath(lPts)
        var lTurns = TA.findTurns(lTrack, GPXJS.trackLengths(lTrack))
        check("turn: L-shaped track -> one turn at 100 m, ~90 deg to the right, armed",
              lTurns.length === 1 && Math.abs(lTurns[0].along - 100) < 1e-6 && Math.abs(lTurns[0].angle - 90) < 1
              && lTurns[0].dir === 1 && lTurns[0].armed === true, JSON.stringify(lTurns))
        // Zigzag: 10 m legs alternating +/- 45 deg around north (a narrow,
        // winding path) -> the main direction stays: no turn
        var zPts = [[0, 0]], zn = 0, ze = 0
        for (var zi = 1; zi <= 30; zi++) {
            var zag = (zi % 2 === 0) ? 1 : -1
            zn += 10 * Math.cos(45 * Math.PI / 180); ze += zag * 10 * Math.sin(45 * Math.PI / 180)
            zPts.push([zn, ze])
        }
        var zTrack = taPath(zPts)
        check("turn: a winding nature path (10 m zigzags of 45 deg) has no turn (chords over 30 m cancel out)",
              TA.findTurns(zTrack, GPXJS.trackLengths(zTrack)).length === 0,
              JSON.stringify(TA.findTurns(zTrack, GPXJS.trackLengths(zTrack))))
        // Gentle curve: 5 deg per 10 m over 20 legs (100 deg in total) -> no
        // single marked change
        var cPts = [[0, 0]], cn = 0, ce = 0, cb = 0
        for (var ci = 1; ci <= 20; ci++) {
            cb += 5 * Math.PI / 180
            cn += 10 * Math.cos(cb); ce += 10 * Math.sin(cb)
            cPts.push([cn, ce])
        }
        var cTrack = taPath(cPts)
        check("turn: a gentle curve (5 deg per 10 m) has no turn",
              TA.findTurns(cTrack, GPXJS.trackLengths(cTrack)).length === 0,
              JSON.stringify(TA.findTurns(cTrack, GPXJS.trackLengths(cTrack))))
        // Bend of 60 deg within 10 m -> one turn
        var bPts = []
        for (var bi = 0; bi <= 15; bi++) bPts.push([10 * bi, 0])
        var bn = 150, be = 0
        for (var bj = 1; bj <= 15; bj++) {
            bn += 10 * Math.cos(60 * Math.PI / 180); be += 10 * Math.sin(60 * Math.PI / 180)
            bPts.push([bn, be])
        }
        var bTurns = TA.findTurns(taPath(bPts), GPXJS.trackLengths(taPath(bPts)))
        check("turn: a bend of 60 deg -> one turn of ~60 deg",
              bTurns.length === 1 && Math.abs(bTurns[0].angle - 60) < 6 && Math.abs(bTurns[0].along - 150) < 11,
              JSON.stringify(bTurns))

        // Switchback: 100 m north, tight hairpin, 100 m south 6 m east -> one turn
        var hPts = []
        for (var hi2 = 0; hi2 <= 10; hi2++) hPts.push([10 * hi2, 0])
        hPts.push([103, 3]); hPts.push([100, 6])
        for (var hj = 9; hj >= 0; hj--) hPts.push([10 * hj, 6])
        var hTurns = TA.findTurns(taPath(hPts), GPXJS.trackLengths(taPath(hPts)))
        check("turn: a switchback (hairpin) -> one turn of more than 150 deg at the apex",
              hTurns.length === 1 && hTurns[0].angle > 150 && hTurns[0].along > 95 && hTurns[0].along < 112,
              JSON.stringify(hTurns))
        // Staircase: north 60, east 60, north 60 -> two corners 60 m apart (60 m and 120 m)
        var jPts = []
        for (var ji = 0; ji <= 6; ji++) jPts.push([10 * ji, 0])
        for (var jj = 1; jj <= 6; jj++) jPts.push([60, 10 * jj])
        for (var jk = 1; jk <= 6; jk++) jPts.push([60 + 10 * jk, 60])
        var jTurns = TA.findTurns(taPath(jPts), GPXJS.trackLengths(taPath(jPts)))
        check("turn: two junctions 60 m apart -> two turn points (60 m right, 120 m left)",
              jTurns.length === 2 && Math.abs(jTurns[0].along - 60) < 1e-3 && Math.abs(jTurns[1].along - 120) < 1e-3
              && jTurns[0].dir === 1 && jTurns[1].dir === -1,
              JSON.stringify(jTurns))
        // Z-shaped jog: corners 15 m apart (right, left, right again within
        // 30 m) -> ONE decision: the 30 m chords see one ~45 deg change
        var kTrack = taPath([[0, 0], [30, 0], [60, 0], [60, 15], [75, 15], [75, 45], [75, 90]])
        var kTurns = TA.findTurns(kTrack, GPXJS.trackLengths(kTrack))
        check("turn: corners 15 m apart count as one decision (one turn point, ~45 deg)",
              kTurns.length === 1 && kTurns[0].along >= 60 && kTurns[0].along <= 90 && Math.abs(kTurns[0].angle - 45) < 1,
              JSON.stringify(kTurns))
        // Turns within 30 m of the start or the end are not reported
        var eTrack = taPath([[0, 0], [10, 0], [20, 0], [20, 10], [20, 20], [20, 30], [20, 40], [20, 50], [30, 50]])
        check("turn: no turn within 30 m of the start or the end",
              TA.findTurns(eTrack, GPXJS.trackLengths(eTrack)).length === 0,
              JSON.stringify(TA.findTurns(eTrack, GPXJS.trackLengths(eTrack))))
        // Sparse track (a planning tool's three points) -> one turn at the corner
        var sTrack = taPath([[0, 0], [100, 0], [100, 100]])
        var sTurns = TA.findTurns(sTrack, GPXJS.trackLengths(sTrack))
        check("turn: a sparse track (three points) -> one turn at the corner (100 m)",
              sTurns.length === 1 && Math.abs(sTurns[0].along - 100) < 1e-6 && Math.abs(sTurns[0].angle - 90) < 1,
              JSON.stringify(sTurns))
        var twoTrack = taPath([[0, 0], [10, 0]])
        check("turn: too short tracks / nothing -> no turns",
              TA.findTurns(twoTrack, GPXJS.trackLengths(twoTrack)).length === 0
              && TA.create(null, null).turns.length === 0 && TA.create().turns.length === 0)

        // --- turnalert.js: the alert rule on the L track (turn at 100 m) --
        var ta = TA.create(lTrack, GPXJS.trackLengths(lTrack))
        check("turn alert: nothing without a position; the first fix only sets the reference",
              TA.onFix(ta, NaN, true) === null && TA.onFix(ta, 80, true) === null && ta.turns[0].armed === true)
        check("turn alert: 12.1 m before the junction nothing (further than 12 m ahead, 2.2.0: alert 10-15 m before)",
              TA.onFix(ta, 85, true) === null && TA.onFix(ta, 87.9, true) === null && ta.turns[0].armed === true)
        var hit = TA.onFix(ta, 88.2, true)
        check("turn alert: 11.8 m before the junction -> the turn point is returned once, then disarmed",
              hit === ta.turns[0] && Math.abs(hit.along - 100) < 1e-3 && ta.turns[0].armed === false && ta.dir === 1)
        check("turn alert: no second alert at the same junction (standing there, passing it)",
              TA.onFix(ta, 89, true) === null && TA.onFix(ta, 100, true) === null && TA.onFix(ta, 101, true) === null)
        check("turn alert: re-armed only more than 40 m away (30 m past it: still off)",
              TA.onFix(ta, 130, true) === null && ta.turns[0].armed === false)
        check("turn alert: 41 m past it re-armed, no alert (not reached)",
              TA.onFix(ta, 141, true) === null && ta.turns[0].armed === true)
        check("turn alert: walking back: 12.5 m before the junction nothing, 4 m before the alert (direction -1)",
              TA.onFix(ta, 120, true) === null && TA.onFix(ta, 112.5, true) === null
              && TA.onFix(ta, 104, true) === ta.turns[0] && ta.dir === -1 && ta.turns[0].armed === false)
        TA.reanchor(ta)
        check("turn alert: after reanchor (pause / restart) the next fix only sets the reference; disarmed stays disarmed",
              TA.onFix(ta, 104, true) === null && TA.onFix(ta, 96, true) === null && ta.turns[0].armed === false)
        check("turn alert: away more than 40 m without crossing it -> armed; coming back -> alert again",
              TA.onFix(ta, 130, true) === null && ta.turns[0].armed === false      // crossed nothing: stays off
              && TA.onFix(ta, 141, true) === null && ta.turns[0].armed === true
              && TA.onFix(ta, 104, true) === ta.turns[0] && ta.dir === -1)
        // Passed between two fixes (display off: a fix every 10 s = 12-15 m)
        var tb = TA.create(lTrack, GPXJS.trackLengths(lTrack))
        TA.onFix(tb, 80, true)
        check("turn alert: passed between two fixes (80 -> 115 m) -> alert (a little late, but it comes)",
              TA.onFix(tb, 115, true) === tb.turns[0] && tb.turns[0].armed === false)
        // ... and with the display off (a fix every 12 m) the 12 m window
        // already catches the junction with the fix before it
        var tf = TA.create(lTrack, GPXJS.trackLengths(lTrack))
        TA.onFix(tf, 68, true)
        check("turn alert: display off (a fix every 12 m): 68 -> 80 m nothing, 80 -> 92 m alerts at the fix 8 m before",
              TA.onFix(tf, 80, true) === null && TA.onFix(tf, 92, true) === tf.turns[0] && tf.turns[0].armed === false)
        // Jump of the projected position: nothing bridges it
        var tc = TA.create(lTrack, GPXJS.trackLengths(lTrack))
        TA.onFix(tc, 20, true)
        check("turn alert: a jump of the projection (20 -> 160 m) -> no alert, still armed",
              TA.onFix(tc, 160, true) === null && tc.turns[0].armed === true)
        // Off the track: no alert, and back on the track the next fix is the reference
        var td = TA.create(lTrack, GPXJS.trackLengths(lTrack))
        TA.onFix(td, 80, true)
        check("turn alert: off the track nothing (12 m beside)",
              TA.onFix(td, 96, false) === null && td.turns[0].armed === true)
        check("turn alert: back on track right at the junction: the first fix is the reference, the next one alerts (the junction is reached)",
              TA.onFix(td, 97, true) === null && TA.onFix(td, 100, true) === td.turns[0] && td.turns[0].armed === false)
        check("turn alert: walking on from there (no further turn in the L) -> nothing",
              TA.onFix(td, 120, true) === null && TA.onFix(td, 140, true) === null)
        // Creeping up to 12 m before the junction
        var te = TA.create(lTrack, GPXJS.trackLengths(lTrack))
        TA.onFix(te, 86, true)
        check("turn alert: creeping (0.5 m steps): 12.1 m before nothing, 11.7 m before the alert, 11 m before nothing more",
              TA.onFix(te, 87.9, true) === null && TA.onFix(te, 88.3, true) === te.turns[0]
              && TA.onFix(te, 89.0, true) === null)
        check("turn alert: constants (45 deg, 30 m sustained, 12 m ahead since 2.2.0, 40 m re-arm, 5 m passed, 67.5 / 135 deg symbol classes)",
              TA.TURN_DEG === 45 && TA.SUSTAIN_M === 30 && TA.AHEAD_M === 12 && TA.REARM_M === 40
              && TA.PASSED_M === 5 && TA.SLIGHT_MAX_DEG === 67.5 && TA.SHARP_MIN_DEG === 135)

        // --- turnalert.js: the next-turn display (2.2.0) ----------------------
        var jTrack = taPath(jPts)                            // turns at 60 m (right) and 120 m (left)
        var tn = TA.create(jTrack, GPXJS.trackLengths(jTrack))
        check("next turn: nothing without a position or off the track",
              TA.nextTurn(tn, NaN, true) === null && TA.nextTurn(tn, 20, false) === null)
        check("next turn: walking forward from 20 m (direction of travel = track order by default): the turn at 60 m is 40 m ahead",
              tn.dir === 1 && TA.nextTurn(tn, 20, true) === tn.turns[0] && Math.abs(TA.distanceAhead(tn, 20, tn.turns[0]) - 40) < 1e-6)
        tn.turns[0].armed = false
        check("next turn: 1 m before the first turn it is still the one ahead; the armed state does not matter",
              TA.nextTurn(tn, 59, true) === tn.turns[0] && Math.abs(TA.distanceAhead(tn, 59, tn.turns[0]) - 1) < 1e-6)
        check("next turn: at the junction 0 m; up to 5 m past it the same turn with 0 m (no flicker on GPS jitter at the junction)",
              TA.nextTurn(tn, 60, true) === tn.turns[0] && TA.distanceAhead(tn, 60, tn.turns[0]) === 0
              && TA.nextTurn(tn, 64.9, true) === tn.turns[0] && TA.distanceAhead(tn, 64.9, tn.turns[0]) === 0)
        check("next turn: 5 m past it the following turn (120 m) is next",
              TA.nextTurn(tn, 65.1, true) === tn.turns[1] && Math.abs(TA.distanceAhead(tn, 65.1, tn.turns[1]) - 54.9) < 1e-3)
        check("next turn: up to 5 m past the last turn it is still shown with 0 m, beyond it nothing",
              TA.nextTurn(tn, 124.9, true) === tn.turns[1] && TA.distanceAhead(tn, 124.9, tn.turns[1]) === 0
              && TA.nextTurn(tn, 125.1, true) === null && TA.nextTurn(tn, 200, true) === null)
        // Walking back: two fixes set the direction of travel (onFix), then
        // "ahead" is towards the start
        TA.onFix(tn, 150, true)
        TA.onFix(tn, 140, true)
        check("next turn: walking back from 140 m: the turn at 120 m is 20 m ahead (the one at 60 m is behind)",
              tn.dir === -1 && TA.nextTurn(tn, 140, true) === tn.turns[1] && Math.abs(TA.distanceAhead(tn, 140, tn.turns[1]) - 20) < 1e-3
              && TA.nextTurn(tn, 121, true) === tn.turns[1] && Math.abs(TA.distanceAhead(tn, 121, tn.turns[1]) - 1) < 1e-3)
        check("next turn: walking back: 0 m at the junction and up to 5 m beyond it, then the turn at 60 m",
              TA.nextTurn(tn, 120, true) === tn.turns[1] && TA.distanceAhead(tn, 120, tn.turns[1]) < 1e-3
              && TA.nextTurn(tn, 115.1, true) === tn.turns[1] && TA.distanceAhead(tn, 115.1, tn.turns[1]) < 1e-3
              && TA.nextTurn(tn, 114.9, true) === tn.turns[0] && Math.abs(TA.distanceAhead(tn, 114.9, tn.turns[0]) - 54.9) < 1e-3)
        check("next turn: walking back: the turn at 60 m is shown with 0 m up to 5 m beyond it, then nothing",
              TA.nextTurn(tn, 60, true) === tn.turns[0] && TA.distanceAhead(tn, 60, tn.turns[0]) < 1e-3
              && TA.nextTurn(tn, 55.1, true) === tn.turns[0] && TA.distanceAhead(tn, 55.1, tn.turns[0]) < 1e-3
              && TA.nextTurn(tn, 54.9, true) === null && TA.nextTurn(tn, NaN, true) === null)
        check("next turn: a track without turns -> nothing",
              TA.nextTurn(TA.create(zTrack, GPXJS.trackLengths(zTrack)), 10, true) === null
              && TA.nextTurn(TA.create(), 10, true) === null)
        check("turn symbol: six kinds by angle and side (slight below 67.5 deg, normal below 135, sharp from 135)",
              TA.kindOf(45, -1) === "slightLeft" && TA.kindOf(67.4, -1) === "slightLeft" && TA.kindOf(67.5, -1) === "left"
              && TA.kindOf(90, -1) === "left" && TA.kindOf(134.9, -1) === "left" && TA.kindOf(135, -1) === "sharpLeft"
              && TA.kindOf(162, -1) === "sharpLeft" && TA.kindOf(180, -1) === "sharpLeft"
              && TA.kindOf(45, 1) === "slightRight" && TA.kindOf(90, 1) === "right" && TA.kindOf(120, 1) === "right"
              && TA.kindOf(135, 1) === "sharpRight" && TA.kindOf(162, 1) === "sharpRight",
              TA.kindOf(45, -1) + " " + TA.kindOf(90, -1) + " " + TA.kindOf(162, -1) + " " + TA.kindOf(162, 1))
        check("turn symbol: the L track's 90 deg turn is 'right' in track order and 'left' walking back (dir -1 mirrors the side)",
              TA.kindOf(lTurns[0].angle, lTurns[0].dir * 1) === "right" && TA.kindOf(lTurns[0].angle, lTurns[0].dir * -1) === "left"
              && TA.kindOf(hTurns[0].angle, hTurns[0].dir) === "sharpRight" && TA.kindOf(jTurns[1].angle, jTurns[1].dir) === "left",
              TA.kindOf(hTurns[0].angle, hTurns[0].dir) + " " + TA.kindOf(jTurns[1].angle, jTurns[1].dir))

        // --- turnalert.js: the finish flag and reversed tracks (2.3.0) --------
        var jTotal = GPXJS.trackLengths(jTrack).total
        var fn = TA.create(jTrack, GPXJS.trackLengths(jTrack))      // fresh: walking forward
        check("finish flag: the symbol's name; walking forward the goal is total - along, 0 at the end and beyond it",
              TA.FINISH === "finish" && fn.dir === 1 && Math.abs(TA.goalAhead(fn, 125.1, jTotal) - (jTotal - 125.1)) < 1e-6
              && TA.goalAhead(fn, jTotal, jTotal) === 0 && TA.goalAhead(fn, jTotal + 50, jTotal) === 0,
              TA.FINISH + " " + TA.goalAhead(fn, 125.1, jTotal).toFixed(3))
        check("finish flag: walking back (dir -1 since the fixes above) the goal in that direction is the start: along metres, 0 at the start",
              tn.dir === -1 && Math.abs(TA.goalAhead(tn, 140, jTotal) - 140) < 1e-6 && TA.goalAhead(tn, 0, jTotal) === 0
              && TA.goalAhead(tn, -3, jTotal) === 0)
        check("finish flag: NaN without a position or a track",
              isNaN(TA.goalAhead(tn, NaN, jTotal)) && isNaN(TA.goalAhead(tn, 10, NaN)))
        // The track turned around when it is loaded (2.0.0 reverse mode): a
        // hiker walking it "forward" (dir +1) meets the old second turn first,
        // now at total - 120 m and on the other side, and the goal is the old
        // start
        var rTrack = GPXJS.reverseTrack({ segments: jTrack, name: "J", fileName: "J", path: "/j.gpx",
                                          waypoints: [], pointCount: jTrack[0].length })
        var rn = TA.create(rTrack.segments, GPXJS.trackLengths(rTrack.segments))
        var rTotal = GPXJS.trackLengths(rTrack.segments).total
        check("reverse mode: on the reversed track (dir +1 = the way it is walked) the turn that was 'left' at 120 m lies ahead at total - 120 m as 'right'; goal = total - along",
              rn.turns.length === 2 && rn.dir === 1
              && Math.abs(rn.turns[0].along - (jTotal - 120)) < 0.01 && Math.abs(rTotal - jTotal) < 1e-6
              && TA.kindOf(rn.turns[0].angle, rn.turns[0].dir * rn.dir) === "right"
              && TA.nextTurn(rn, 20, true) === rn.turns[0]
              && Math.abs(TA.distanceAhead(rn, 20, rn.turns[0]) - (jTotal - 140)) < 0.01
              && Math.abs(TA.goalAhead(rn, 20, rTotal) - (jTotal - 20)) < 1e-6,
              (rn.turns[0] ? rn.turns[0].along.toFixed(2) + " " + TA.kindOf(rn.turns[0].angle, rn.turns[0].dir * rn.dir) : "no turn"))
        check("reverse mode: between the two turns the old first turn (60 m, right) is next -- now 'left' at total - 60 m; past it nothing is ahead -> finish flag",
              TA.nextTurn(rn, jTotal - 100, true) === rn.turns[1]
              && Math.abs(TA.distanceAhead(rn, jTotal - 100, rn.turns[1]) - 40) < 0.01
              && Math.abs(rn.turns[1].along - (jTotal - 60)) < 0.01
              && TA.kindOf(rn.turns[1].angle, rn.turns[1].dir * rn.dir) === "left"
              && TA.nextTurn(rn, jTotal - 54, true) === null)

        // --- fixstamp.js: stale fix rule with the HAL's clock (2.3.0) -----------
        var nowMs = 1700000000000, MA = 120000, aheadMs = nowMs + 3608000
        check("fix stamp: a timestamp more than 2 min ahead of the system clock is 'foreign' (HAL zone clock), one in step is not; old is not foreign",
              FS.foreign(aheadMs, nowMs, MA) === true && FS.foreign(nowMs + MA, nowMs, MA) === false
              && FS.foreign(nowMs, nowMs, MA) === false && FS.foreign(nowMs - MA - 1, nowMs, MA) === false
              && FS.foreign(NaN, nowMs, MA) === false)
        check("fix stamp: without a timestamp nothing is judged; the first fix is taken (also one 1 h ahead -- it is fresh all the same)",
              FS.reason(NaN, nowMs, null, 1, 1, MA) === "" && FS.reason(nowMs - 1000, nowMs, null, 1, 1, MA) === ""
              && FS.reason(aheadMs, nowMs, null, 1, 1, MA) === "" && FS.reason(nowMs, nowMs, { ts: 0 }, 1, 1, MA) === "")
        check("fix stamp: older than 2 min is dropped ('old'), whatever the last fix was",
              FS.reason(nowMs - MA - 1, nowMs, null, 1, 1, MA) === "old"
              && FS.reason(nowMs - MA - 1, nowMs, { ts: aheadMs, lat: 5, lon: 5, foreign: true }, 1, 1, MA) === "old")
        var lastS = { ts: nowMs - 1000, lat: 1, lon: 1, foreign: false }
        check("fix stamp: on the system's clock an older timestamp than the last accepted fix is out of order ('older'); a verbatim repeat of the same second is 'repeat'; a new position in the same second is fine; newer is fine",
              FS.reason(nowMs - 2000, nowMs, lastS, 1, 1, MA) === "older"
              && FS.reason(nowMs - 1000, nowMs, lastS, 1, 1, MA) === "repeat"
              && FS.reason(nowMs - 1000, nowMs, lastS, 1.00001, 1, MA) === ""
              && FS.reason(nowMs, nowMs, lastS, 1, 1, MA) === "")
        var lastF = { ts: aheadMs, lat: 5, lon: 5, foreign: true }
        check("fix stamp: all fixes 1 h ahead (HAL clock): ordering works on that clock -- newer taken, older dropped, a verbatim repeat dropped",
              FS.reason(aheadMs + 1000, nowMs, lastF, 5, 5, MA) === ""
              && FS.reason(aheadMs - 1000, nowMs, lastF, 5, 5, MA) === "older"
              && FS.reason(aheadMs, nowMs, lastF, 5, 5, MA) === "repeat"
              && FS.reason(aheadMs, nowMs, lastF, 5.1, 5, MA) === "")
        check("fix stamp: the stamps change their clock (the last one 1 h ahead, this one on the system's): fresh by the system clock -> taken and re-anchored, although 'older' by stamp (until 2.2.0 dropped for an hour)",
              FS.reason(nowMs, nowMs, lastF, 5, 5, MA) === "" && FS.reason(nowMs - 3000, nowMs, lastF, 5, 5, MA) === ""
              && FS.reason(nowMs - MA - 1, nowMs, lastF, 5, 5, MA) === "old")
        check("fix stamp: the other way round (the last one on the system's clock, this one 1 h ahead): newer by stamp -> taken",
              FS.reason(aheadMs, nowMs, lastS, 5, 5, MA) === "")

        // --- hr.js: weighted average and calories (1.8.0) -----------------
        var hrw = HRR.create()
        check("hr: weighted average NaN without minutes", isNaN(HRR.avgWeighted(hrw)))
        HRR.storeSample(hrw, 100, inMin(1))
        HRR.storeSample(hrw, 140, inMin(2))
        check("hr: weighted average = plain average when every minute weighs the same (once a minute)",
              HRR.avgWeighted(hrw) === 120 && HRR.avg(hrw) === 120)
        var hc = HRR.create()
        HRR.setMode(hc, HRR.MODE_CONTINUOUS)
        HRR.onReading(hc, 100, inMin(1, 0))
        HRR.onReading(hc, 102, inMin(1, 10))
        HRR.onReading(hc, 104, inMin(1, 20))     // minute 1: average 102, 3 readings
        HRR.onReading(hc, 150, inMin(2, 0))      // stores minute 1
        HRR.flush(hc)                            // stores minute 2 (150, 1 reading: partial)
        check("hr: weighted average weighs the minutes by their readings (102 x 3, 150 x 1 -> 114; plain 126)",
              HRR.count(hc) === 2 && HRR.avgWeighted(hc) === 114 && HRR.avg(hc) === 126)
        // Keytel et al. 2005 without VO2max (kJ/min): male -55.0969 + 0.6309 HR +
        // 0.1988 kg + 0.2017 a; female -20.4022 + 0.4472 HR - 0.1263 kg + 0.07471 a;
        // kcal = kJ / 4.184. Male 75 kg 40 y at 120 bpm: 43.5891 kJ -> 10.42 kcal;
        // female 60 kg 40 y at 120 bpm: 28.6722 kJ -> 6.85 kcal
        check("hr: Keytel male 75 kg 40 years at 120 bpm = 43.59 kJ/min = 10.42 kcal/min",
              Math.abs(HRR.kcalPerMinute(120, "male", 75, 40) - 43.5891 / 4.184) < 1e-9)
        check("hr: Keytel female 60 kg 40 years at 120 bpm = 28.67 kJ/min = 6.85 kcal/min",
              Math.abs(HRR.kcalPerMinute(120, "female", 60, 40) - 28.6722 / 4.184) < 1e-9)
        check("hr: Keytel: more pulse, more burn; male weight raises, female weight lowers; age raises",
              HRR.kcalPerMinute(150, "male", 75, 40) > HRR.kcalPerMinute(100, "male", 75, 40)
              && HRR.kcalPerMinute(120, "male", 90, 40) > HRR.kcalPerMinute(120, "male", 75, 40)
              && HRR.kcalPerMinute(120, "female", 90, 40) < HRR.kcalPerMinute(120, "female", 60, 40)
              && HRR.kcalPerMinute(120, "male", 75, 60) > HRR.kcalPerMinute(120, "male", 75, 40)
              && HRR.kcalPerMinute(120, "female", 60, 60) > HRR.kcalPerMinute(120, "female", 60, 40))
        check("hr: Keytel never negative, nothing without a value / body data / above the artifact limit",
              HRR.kcalPerMinute(60, "male", 50, 20) === 0 && HRR.kcalPerMinute(0, "male", 75, 40) === 0
              && HRR.kcalPerMinute(NaN, "female", 60, 40) === 0 && HRR.kcalPerMinute(300, "male", 75, 40) === 0
              && HRR.kcalPerMinute(120, "male", 0, 40) === 0 && HRR.kcalPerMinute(120, "male", 75, NaN) === 0)
        // hc: 102 and 150 bpm, male 75 kg 40 years -> 7.70 + 14.95 = 22.65 kcal for the two minutes
        check("hr: kcal of a record = one minute per stored value (102 + 150 bpm -> 22.65 kcal), 0 without minutes",
              Math.abs(HRR.kcal(hc, "male", 75, 40) - 22.65) < 0.01
              && Math.abs(HRR.kcal(hc, "male", 75, 40)
                          - (HRR.kcalPerMinute(102, "male", 75, 40) + HRR.kcalPerMinute(150, "male", 75, 40))) < 1e-9
              && HRR.kcal(HRR.create(), "male", 75, 40) === 0, "" + HRR.kcal(hc, "male", 75, 40))
        check("hr: constants", HRR.KJ_PER_KCAL === 4.184 && HRR.SEX_FEMALE === "female")

        // --- hr.js: TRIMP (Banister, fitbase's formula) and hrCourse (2.0.0)
        // 30 min, average 120, resting 60, max 180: dHR = 0.5 ->
        // 30 x 0.5 x 0.64 x e^(1.92 x 0.5) = 25.07 -> 25 (male),
        // e^(1.67 x 0.5) = 22.13 -> 22 (female)
        check("trimp: fitbase's formula (30 min, 120 bpm, rest 60, max 180 -> 25 male / 22 female)",
              HRR.trimp(30, 120, 60, 180, false) === 25 && HRR.trimp(30, 120, 60, 180, true) === 22
              && HRR.trimp(30, 120, 60, 180, false) === Math.round(30 * 0.5 * 0.64 * Math.exp(1.92 * 0.5)))
        check("trimp: dHR clamped to [0, 1]; NaN without usable heart rates",
              HRR.trimp(60, 50, 60, 180, false) === 0
              && HRR.trimp(60, 200, 60, 180, false) === Math.round(60 * 0.64 * Math.exp(1.92))
              && isNaN(HRR.trimp(0, 140, 60, 180, false)) && isNaN(HRR.trimp(30, 0, 60, 180, false))
              && isNaN(HRR.trimp(30, 140, 0, 180, false)) && isNaN(HRR.trimp(30, 140, 180, 180, false)))
        check("trimp: default resting heart rate 60 (without fitbase's table)", HRR.DEFAULT_REST_BPM === 60)
        var hcs = HRR.create()
        HRR.storeSample(hcs, 100, inMin(10, 30))
        HRR.storeSample(hcs, 130, inMin(11, 0))
        var course = HRR.hrCourse(hcs, inMin(10, 40))
        check("hrCourse: t in seconds since the start, a sample from before the start clamped to 0",
              course.length === 2 && course[0].t === 0 && course[0].bpm === 100
              && course[1].t === 20 && course[1].bpm === 130 && HRR.hrCourse(hcs, NaN).length === 0,
              JSON.stringify(course))

        // --- gpx.js reverseTrack (2.0.0): the track the other way round ---
        var rt = GPXJS.reverseTrack(t)
        check("reverse: segments in reverse order, points reversed, the old goal is the start",
              rt !== t && rt.segments.length === 2 && rt.segments[0].length === 2 && rt.segments[1].length === 3
              && rt.segments[0][0].lon === 8.0010 && rt.segments[0][1].lon === 8.0005 && rt.segments[0][0].lat === 50.0
              && rt.segments[1][0].lat === 50.0010 && rt.segments[1][2].lat === 50.0
              && rt.pointCount === 5 && rt.name === "Test Track")
        check("reverse: the original is untouched (copies of the points)",
              t.segments[0][0].lat === 50.0 && t.segments[1][1].lon === 8.0010 && t.segments[0][0] !== rt.segments[1][2])
        var rl = GPXJS.trackLengths(rt.segments)
        check("reverse: total length unchanged (the connector is the same line)",
              Math.abs(rl.total - GPXJS.trackLengths(t.segments).total) < 1e-6)
        var rr = GPXJS.nearestOnTrack(rt.segments, 50.0, 8.0010, rl)
        check("reverse: the old goal lies at 0 m along now, the next track point lies west",
              rr && rr.dist < 1e-6 && Math.abs(rr.along) < 1e-6 && rr.next && rr.next.lon < 8.0010)
        var re = GPXJS.reverseTrack(rt)
        check("reverse: twice reversed = the original geometry",
              re.segments[0][0].lat === t.segments[0][0].lat && re.segments[0][2].lon === t.segments[0][2].lon
              && re.segments[1][1].lon === t.segments[1][1].lon && re.pointCount === 5)
        var et = GPXJS.parseGpx('<trk><trkseg><trkpt lat="1" lon="2"><ele>600</ele></trkpt><trkpt lat="1.1" lon="2.1"></trkpt></trkseg></trk>')
        var er = GPXJS.reverseTrack(et)
        check("reverse: <ele> kept, NaN without one; waypoints taken over; null stays null",
              er.segments[0][1].ele === 600 && isNaN(er.segments[0][0].ele)
              && er.waypoints === et.waypoints && GPXJS.reverseTrack(null) === null)

        // --- hike.js: the reverse flag belongs to the hike (2.0.0) --------
        var hr1 = HK.begin({ path: "/x/y.gpx", fileName: "y" }, 1000, true)
        check("hike: begin takes the reverse flag (false by default)",
              hr1.reverse === true && HK.begin({ path: "/x/y.gpx", fileName: "y" }, 1000).reverse === false
              && HK.create().reverse === false)
        var hrec = HK.parse(JSON.stringify(HK.record(hr1, ST.create(), null, NaN, 2000)))
        check("hike: the record carries the flag (round trip); records without it say false",
              hrec.reverse === true && HK.parse(HK.record(hr1, ST.create(), null, NaN, 2000)).reverse === true
              && HK.parse({ trackPath: "/a.gpx", trackName: "a" }).reverse === false
              && HK.parse(JSON.stringify({ trackPath: "/a.gpx", reverse: "yes" })).reverse === false)
        check("hike: fromRecord keeps the direction",
              HK.fromRecord(hrec, 0).reverse === true && HK.fromRecord(HK.parse({ trackPath: "/a.gpx" }), 0).reverse === false)

        // --- prefs.js: backpack / gear weight (2.0.0) ----------------------
        check("prefs: backpack weight default 10 kg, 0..40, in copy/applyTo/serialisation",
              PF.defaults().packKg === 10 && PF.PACK_MIN === 0 && PF.PACK_MAX === 40
              && PF.copy(PF.defaults()).packKg === 10 && PF.parse('{"packKg":99}').packKg === 40
              && PF.parse('{"packKg":-5}').packKg === 0 && PF.parse('{"packKg":12.6}').packKg === 13
              && PF.parse('{"packKg":"x"}').packKg === 10 && PF.parse('{}').packKg === 10
              && JSON.parse(PF.serialize({ packKg: 7 })).packKg === 7)
        var pt = {}
        PF.applyTo(pt, PF.sanitize({ packKg: 3 }))
        check("prefs: applyTo writes the backpack weight; it makes the settings differ (Save button)",
              pt.packKg === 3 && PF.differs(PF.defaults(), PF.sanitize({ packKg: 12 })) === true)
        check("prefs: totalWeight = fitbase body weight + pack (with fitbase), the settings' weight + gear without",
              PF.totalWeight(PF.sanitize({ packKg: 10, weight: 80 }), 75) === 85
              && PF.totalWeight(PF.sanitize({ packKg: 0 }), 75) === 75
              && PF.totalWeight(PF.sanitize({ packKg: 10, weight: 80 }), 0) === 80
              && PF.totalWeight(PF.sanitize({ packKg: 10, weight: 80 }), NaN) === 80)
        check("prefs: clampAge / clampWeight like fitbase (10..100 default 40, 20..200 default 75)",
              PF.clampAge(55) === 55 && PF.clampAge(5) === 10 && PF.clampAge(101) === 100 && PF.clampAge("x") === 40
              && PF.clampWeight(75) === 75 && PF.clampWeight(10) === 20 && PF.clampWeight(300) === 200
              && PF.clampWeight(null) === 75)
        check("prefs: settings saved before 2.0.0 (no packKg) load with 10 kg",
              PF.parse('{"unit":"metric","hr":true}').packKg === 10)

        // --- record.js: recording a track (2.0.0) ---------------------------
        var t0r = new Date(2026, 11, 22, 13, 5, 42).getTime()
        check("record: file name after the start, local time (yyyy-MM-dd_HHmmss)",
              RC.fileNameFor(t0r) === "2026-12-22_130542"
              && RC.fileNameFor(new Date(2026, 0, 5, 7, 8, 9).getTime()) === "2026-01-05_070809")
        var rc = RC.begin("/home/ceres/gpx", t0r)
        check("record: begin -> ongoing, named after the start, the first point opens a segment",
              rc.ongoing === true && rc.name === "2026-12-22_130542" && rc.dir === "/home/ceres/gpx"
              && rc.startedMs === t0r && rc.segs.length === 0 && rc.needSeg === true && RC.pointCount(rc) === 0)
        var rlat = 50.0, rlon = 8.0, rms = t0r
        var rLat5 = 5 / 111195                    // 5 m north
        check("record: the first fix is recorded at once (with altitude)",
              RC.onFix(rc, rlat, rlon, 600, rms) === true && RC.pointCount(rc) === 1
              && rc.segs.length === 1 && rc.segs[0][0].ele === 600)
        rlat += rLat5 / 10
        rms += 2000                              // 0.5 m
        check("record: 0.5 m from the last point -> nothing (MIN_M = 4 m)",
              RC.onFix(rc, rlat, rlon, 601, rms) === false && RC.pointCount(rc) === 1)
        rlat += rLat5 * 4
        rms += 2000                              // 4.5 m in all
        check("record: moved 4.5 m -> a point (altitude and time of the fix)",
              RC.onFix(rc, rlat, rlon, 601.5, rms) === true && RC.pointCount(rc) === 2
              && rc.segs[0][1].ele === 601.5 && rc.segs[0][1].ms === rms)
        rlat += rLat5
        rms += 1000                              // 5 m in 1 s
        RC.onFix(rc, rlat, rlon, NaN, rms)
        check("record: without altitude ele is NaN (no <ele> later)", RC.pointCount(rc) === 3 && isNaN(rc.segs[0][2].ele))
        rms += 30000
        check("record: standing still: nothing after 30 s",
              RC.onFix(rc, rlat, rlon, 600, rms) === false && RC.pointCount(rc) === 3)
        rms += 31000
        check("record: standing still: a point after 61 s (the break shows in the file)",
              RC.onFix(rc, rlat, rlon, 600, rms) === true && RC.pointCount(rc) === 4 && rc.segs[0][3].lat === rlat)
        var rJump = RC.onFix(rc, rlat + 100 / 111195, rlon, 600, rms + 1000)
        check("record: a GPS jump (100 m/s) is not recorded and starts a new segment",
              rJump === false && RC.pointCount(rc) === 4 && rc.needSeg === true && isNaN(rc.lastLat))
        check("record: the next fix after the jump opens <trkseg> 2",
              RC.onFix(rc, rlat + 100 / 111195, rlon, 600, rms + 2000) === true
              && rc.segs.length === 2 && RC.pointCount(rc) === 5)
        RC.lostFix(rc)
        check("record: lostFix (reception, pause): the next point starts another segment",
              RC.onFix(rc, rlat + 100 / 111195 + rLat5 * 2, rlon, 600, rms + 3000) === true
              && rc.segs.length === 3 && RC.pointCount(rc) === 6)
        var rcOff = RC.create()
        check("record: nothing recorded when not ongoing or with numbers missing",
              RC.onFix(rcOff, 50, 8, 600, t0r) === false && RC.onFix(rc, NaN, 8, 600, rms) === false
              && RC.onFix(rc, 50, NaN, 600, rms) === false && RC.onFix(rc, 50, 8, 600, NaN) === false
              && RC.pointCount(rc) === 6)
        check("record: lastPointMs = time of the last point; extent = first to last point as the crow flies (25.5 + 100 + 10 m)",
              RC.lastPointMs(rc) === rms + 3000 && isNaN(RC.lastPointMs(rcOff))
              && Math.abs(RC.extentM(rc) - 135.5) < 0.5 && isNaN(RC.extentM(rcOff)))

        var rGpx = RC.toGpx(rc, "asteroid-gpxhike")
        check("gpx: header, metadata (name, start time), one <trkseg> per play phase, <ele> only with altitude",
              /^<\?xml version="1.0" encoding="UTF-8"\?>\n<gpx version="1.1" creator="asteroid-gpxhike" xmlns="http:\/\/www.topografix.com\/GPX\/1\/1"/.test(rGpx)
              && rGpx.indexOf('<name>2026-12-22_130542</name>') > 0
              && (rGpx.match(/<trkseg>/g) || []).length === 3 && (rGpx.match(/<trkpt /g) || []).length === 6
              && (rGpx.match(/<ele>/g) || []).length === 5
              && rGpx.indexOf('<time>' + new Date(t0r).toISOString() + '</time>') > 0 && rGpx.endsWith('</gpx>\n'))
        var rpt = rc.segs[0][1]
        check("gpx: coordinates with six decimals, altitude with one, ISO time with milliseconds",
              rGpx.indexOf('<trkpt lat="' + rpt.lat.toFixed(6) + '" lon="' + rpt.lon.toFixed(6) + '"><ele>601.5</ele><time>'
                           + new Date(rpt.ms).toISOString() + '</time></trkpt>') > 0)
        var rParsed = GPXJS.parseGpx(rGpx)
        check("gpx: the app's own parser reads the recording (3 segments, 6 points, elevations) -- a recorded track can be walked later",
              rParsed !== null && rParsed.segments.length === 3 && rParsed.pointCount === 6
              && rParsed.name === "2026-12-22_130542" && rParsed.segments[0][1].ele === 601.5 && isNaN(rParsed.segments[0][2].ele))
        var rcEsc = RC.begin("/d", t0r)
        rcEsc.name = "a<b>&c"
        check("gpx: name and creator are escaped",
              RC.toGpx(rcEsc, "x & y <z>").indexOf("<name>a&lt;b&gt;&amp;c</name>") > 0
              && RC.toGpx(rcEsc, "x & y <z>").indexOf('creator="x &amp; y &lt;z&gt;"') > 0)
        check("record: fmtClock m:ss / h:mm:ss, nothing without a value",
              RC.fmtClock(0) === "0:00" && RC.fmtClock(725000) === "12:05" && RC.fmtClock(3942000) === "1:05:42"
              && RC.fmtClock(NaN) === "" && RC.fmtClock(-5) === "")
        var rStats = ST.create()
        ST.onTrack(rStats, 0, false, 0)
        rStats.walkedM = 1234.5
        rStats.elapsedMs = 65000
        var rHr = HRR.create()
        HRR.storeSample(rHr, 120, t0r)
        var rRec = RC.parse(JSON.stringify(RC.record(rc, ST.snapshot(rStats, t0r + 70000), { lat: 50.1, lon: 8.1 }, 600.5,
                                                       t0r + 100000, HRR.serialize(rHr))))
        check("record: record/parse round trip (points, statistics, position, altitude, heart rate course)",
              rRec !== null && rRec.name === "2026-12-22_130542" && rRec.dir === "/home/ceres/gpx" && rRec.startedMs === t0r
              && rRec.segs.length === 3 && isNaN(rRec.segs[0][2].ele)
              && rRec.stats.walkedM === 1234.5 && rRec.stats.elapsedMs === 65000 && rRec.lastLat === 50.1
              && rRec.lastAltMsl === 600.5 && rRec.hr.samples.length === 1 && RC.pointCount(RC.fromRecord(rRec)) === 6)
        var rNoPos = RC.parse(JSON.stringify(RC.record(rc, ST.snapshot(rStats, 0), null, NaN, t0r)))
        check("record: without position/altitude: NaN (JSON null is not 0); without hr no field",
              isNaN(rNoPos.lastLat) && isNaN(rNoPos.lastLon) && isNaN(rNoPos.lastAltMsl) && rNoPos.hr === undefined)
        var rFrom = RC.fromRecord(rRec)
        check("record: fromRecord: ongoing, paused (the next point opens a segment, nothing bridges)",
              rFrom.ongoing === true && rFrom.needSeg === true && rFrom.segs === rRec.segs
              && rFrom.name === rRec.name && isNaN(rFrom.lastLat))
        var rDirty = RC.parse(JSON.stringify({ startedMs: t0r, name: "../evil/../x", dir: "/d", segs: [
            [ { lat: 50, lon: 8, ele: null, ms: 1 }, { lat: "n", lon: 8, ms: 2 }, { lat: 50, lon: 8, ms: -1 }, "junk" ],
            [], "no", [ { lat: 50.1, lon: 8.1, ele: 600, ms: 3 } ] ], stats: "x", lastAltMsl: "y" }))
        check("record: parse validates -- bad points and empty segments dropped, name without path characters, startedMs required",
              rDirty && rDirty.segs.length === 2 && rDirty.segs[0].length === 1 && rDirty.segs[1][0].ele === 600
              && isNaN(rDirty.segs[0][0].ele) && rDirty.name === "..evil..x" && rDirty.stats === null
              && isNaN(rDirty.lastAltMsl)
              && RC.parse("") === null && RC.parse("{") === null && RC.parse({ dir: "/d" }) === null
              && RC.parse({ startedMs: "x", name: "a" }) === null
              && RC.parse(JSON.stringify({ startedMs: t0r, name: "" })).name === RC.fileNameFor(t0r))
        check("record: constants (4 m step, a point per minute when standing, 7 m/s jump limit)",
              RC.MIN_M === 4 && RC.STILL_MS === 60000 && RC.MAX_SPEED_MPS === 7)
        console.log(failures === 0 ? "ALL TESTS PASSED" : failures + " TESTS FAILED")
        Qt.quit()
    }
}