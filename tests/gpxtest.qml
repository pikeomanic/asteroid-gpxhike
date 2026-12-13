import QtQuick
import "../src/qml/gpx.js" as GPXJS
import "../src/qml/offtrack.js" as OT
import "../src/qml/stats.js" as ST
import "../src/qml/fixevidence.js" as FE
import "../src/qml/heading.js" as HD
import "../src/qml/hike.js" as HK
import "../src/qml/prefs.js" as PF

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

        // Hike statistics (stats.js)
        var s = ST.create()
        check("st: fresh -> not started", s.started === false && isNaN(ST.remaining(s, 1000)) && isNaN(ST.etaMs(s, 1000, 0)))
        ST.onProgress(s, 500)
        check("st: progress before the first on-track fix ignored", s.started === false && s.walkedM === 0)
        check("st: first on-track fix starts", ST.onTrack(s, 500, true, 1000000) === true && s.started === true
              && s.progress === 500 && s.refProgress === 500 && s.playSinceMs === 1000000)
        check("st: second on-track fix does not restart", ST.onTrack(s, 600, true, 1005000) === false && s.progress === 500)
        ST.onProgress(s, 512)
        check("st: 12 m jitter below the dead band", s.walkedM === 0 && s.refProgress === 500 && s.progress === 512)
        ST.onProgress(s, 520)
        check("st: exactly 20 m counts", Math.abs(s.walkedM - 20) < 1e-9 && s.refProgress === 520)
        ST.onProgress(s, 470)
        check("st: walking back counts too", Math.abs(s.walkedM - 70) < 1e-9 && s.refProgress === 470)
        ST.onProgress(s, NaN)
        check("st: NaN progress ignored", s.progress === 470 && Math.abs(s.walkedM - 70) < 1e-9)
        check("st: remaining counts from the start only (walked back before it)",
              ST.remaining(s, 1000) === 500, "" + ST.remaining(s, 1000))
        ST.onProgress(s, 520)
        check("st: remaining ahead = total - progress", ST.remaining(s, 1000) === 480)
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
        var s2 = ST.create()
        ST.onTrack(s2, 0, true, 0)
        ST.onProgress(s2, 30)
        ST.setPlaying(s2, false, 30000)
        check("st: eta NaN with too little walked", isNaN(ST.etaMs(s2, 1000, 30000)))
        ST.setPlaying(s2, true, 40000)
        ST.onProgress(s2, 100)
        ST.setPlaying(s2, false, 130000)
        // 100 m in 120 s -> 1080 s for the remaining 900 m
        check("st: eta from average speed", Math.abs(ST.etaMs(s2, 1000, 130000) - 1080000) < 1,
              ST.etaMs(s2, 1000, 130000).toFixed(0))
        // Persistence round trip (restored as paused)
        var r = ST.restore(JSON.parse(JSON.stringify(ST.serialize(s))))
        check("st: serialize/restore (incl. startAlong)", r.started === true && r.progress === 520 && r.refProgress === 520
              && Math.abs(r.walkedM - 120) < 1e-9 && r.elapsedMs === 500000 && isNaN(r.playSinceMs)
              && r.startAlong === 500 && ST.remaining(r, 1000) === 480)
        check("st: startAlong defaults to the progress when missing", ST.restore({ started: true, progress: 300 }).startAlong === 300)
        check("st: restore of garbage -> fresh", ST.restore(null).started === false
              && ST.restore("x").started === false && ST.restore({ started: "yes" }).started === false
              && ST.restore({ started: true, walkedM: -5, elapsedMs: "a" }).walkedM === 0)
        ST.reset(s)
        check("st: reset", s.started === false && s.walkedM === 0 && s.elapsedMs === 0)
        check("st: fmtKm", ST.fmtKm(0) === "0.0 km" && ST.fmtKm(1234) === "1.2 km" && ST.fmtKm(12400) === "12.4 km"
              && ST.fmtKm(NaN) === "")
        check("st: fmtDuration", ST.fmtDuration(0) === "0:00 h" && ST.fmtDuration(59000) === "0:00 h"
              && ST.fmtDuration(6300000) === "1:45 h" && ST.fmtDuration(36000000) === "10:00 h" && ST.fmtDuration(NaN) === "")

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
        ST.onProgress(st, 700)
        var snap = ST.snapshot(st, T1 + 90000)
        var rec = HK.record(hk, snap, { lat: 50.1, lon: 8.2, accuracy: 3 }, 612.5, T1 + 90000)
        check("hk: record holds track, name, start, statistics, position, altitude",
              rec.trackPath === hk.path && rec.trackName === "Tour" && rec.startedMs === T1 && rec.savedAtMs === T1 + 90000
              && rec.stats.walkedM === 200 && rec.stats.elapsedMs === 90000 && snap.started === true
              && rec.lastLat === 50.1 && rec.lastLon === 8.2 && rec.lastAltMsl === 612.5)
        check("st: snapshot adds the running play interval, serialize does not",
              ST.serialize(st).elapsedMs === 0 && ST.snapshot(st, T1 + 90000).elapsedMs === 90000 && st.elapsedMs === 0)
        // Round trip through QSettings (JSON string): NaN becomes null
        var json = JSON.stringify(HK.record(hk, snap, null, NaN, T1))
        var back = HK.parse(json)
        check("hk: parse of a JSON record", back !== null && back.trackPath === hk.path && back.trackName === "Tour"
              && back.stats.walkedM === 200 && back.lastLat !== back.lastLat && back.lastAltMsl !== back.lastAltMsl,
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
        var rok = ST.restore({ started: true, progress: 700, startAlong: 500, refProgress: 700, walkedM: 200, elapsedMs: 90000 })
        check("st: restore round trip keeps the values",
              rok.progress === 700 && rok.startAlong === 500 && rok.refProgress === 700 && rok.walkedM === 200
              && rok.elapsedMs === 90000 && isNaN(rok.playSinceMs))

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
        check("pf: applyTo writes every field into a target", JSON.stringify(pt) === JSON.stringify(ps))
        check("pf: differs in every single field",
              !PF.differs(pd, PF.copy(pd)) && PF.differs(pd, PF.sanitize({ unit: "imperial" }))
              && PF.differs(pd, PF.sanitize({ hr: true })) && PF.differs(pd, PF.sanitize({ hrMode: "continuous" }))
              && PF.differs(pd, PF.sanitize({ sex: "female" })) && PF.differs(pd, PF.sanitize({ age: 41 }))
              && PF.differs(pd, PF.sanitize({ weight: 76 })))
        check("pf: differs against nothing = different", PF.differs(null, pd) && PF.differs(pd, null))
        check("pf: constants", PF.AGE_MIN === 10 && PF.AGE_MAX === 100 && PF.WEIGHT_MIN === 20 && PF.WEIGHT_MAX === 200
              && PF.UNIT_METRIC === "metric" && PF.UNIT_IMPERIAL === "imperial")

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

        console.log(failures === 0 ? "ALL TESTS PASSED" : failures + " TESTS FAILED")
        Qt.quit()
    }
}