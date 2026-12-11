import QtQuick
import "../src/qml/gpx.js" as GPXJS
import "../src/qml/offtrack.js" as OT
import "../src/qml/stats.js" as ST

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

        console.log(failures === 0 ? "ALL TESTS PASSED" : failures + " TESTS FAILED")
        Qt.quit()
    }
}