import QtQuick
import "../src/qml/gpx.js" as GPXJS

// Logic test for gpx.js (GPX parsing, track geometry, formatting).
// Run with the host Qt from the AsteroidOS SDK:
//   QT_PLUGIN_PATH=<sdk>/usr/lib/plugins \
//   QML2_IMPORT_PATH=<sdk>/usr/lib/qml \
//   QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
//   LD_LIBRARY_PATH=/tmp/qt-gl <sdk>/usr/bin/qml tests/gpxtest.qml
// where <sdk> = /usr/local/oecore-x86_64/sysroots/x86_64-oesdk-linux
// /tmp/qt-gl holds a stub libGLESv2.so.2 (the SDK lacks it). Recreate with:
//   nm -D --undefined-only <sdk>/usr/lib/libQt6Gui.so.6 | awk '{print $2}' \
//     | grep -E '^gl[A-Z]' | sort -u | while read s; do echo "void $s(void){abort();}"; done \
//     > /tmp/stub.c && echo '#include <stdlib.h>' | cat - /tmp/stub.c > /tmp/stub2.c \
//     && cc -shared -fPIC /tmp/stub2.c -o /tmp/qt-gl/libGLESv2.so.2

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

        console.log(failures === 0 ? "ALL TESTS PASSED" : failures + " TESTS FAILED")
        Qt.quit()
    }
}