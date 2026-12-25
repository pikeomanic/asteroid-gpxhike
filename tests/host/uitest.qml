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
import QtSensors
import TestProbe
import "qml"
import "qml/stats.js" as Stats
import "qml/hr.js" as HR
import "qml/units.js" as Units
import "qml/record.js" as Rec

// Host smoke test for the real QML UI (main.qml, NavPage.qml, StatsPage.qml,
// TrackCanvas.qml) against the stub modules in tests/host/stubs. Loads the
// copied QML tree produced by run.sh, drives a navigation session (track
// selection, zoom toggle, start, stale/fresh/off-track fixes, dot colours,
// altitude, statistics, stats page, display off/on, pause) and checks the
// observable state of the app and the stub sources.
// Since 2.2.0 the next-turn row of the navigation page (six turn symbols,
// visibility rules, layout) is checked along the way and in a third hike at
// the end (through the test track's first junction, off the track, past the
// last turn).
// Run with tests/host/run.sh (takes ~40 s because the 10 s check rhythm of
// the off-track alarm is real time).
Item {
    id: root
    width: 240
    height: 240

    property int failures: 0
    property var app: loader.item
    property int step: 0
    property real pausedElapsed: 0
    // courseChanged emissions of the app (1.4.13 fired one per fix: NaN
    // assigned to NaN counts as a change -- 2 journal lines per second)
    property int courseChanges: 0
    // statistics before leaving the page (summary checks, 1.5.0)
    property real walkedBefore: 0
    // heart rate (1.7.0): reference record fed with the same readings as
    // the app's (continuous average), minutes before leaving the page
    property var hrRef: null
    property int hrCountBefore: 0
    property int hrPhase: 0
    // Expected figures of the summary page (1.8.0), captured before "Ja"
    property string summarySpeed: "--"
    property var summaryStats: null
    // Vibration count before the turn alert test (1.9.0)
    property int buzzBefore: 0
    // Expected elevation figures of the summary page (1.9.0: really walked)
    property var summaryEle: null
    property var summaryHr: null

    // The test track with elevations (1.8.0): segment 1 climbs 600 -> 700,
    // the connector to segment 2 drops to 650, segment 2 descends to 620.
    // Whole track with the 10 m threshold: up 100 / down 80; from the first
    // on-track point (vertex 2, 630 m): up 70 / down 80.
    property string gpxText:
        '<?xml version="1.0" encoding="UTF-8"?>' +
        '<gpx version="1.1" creator="test">' +
        '<trk><name>Test Track</name><trkseg>' +
        '<trkpt lat="50.0000" lon="8.0000"><ele>600</ele></trkpt>' +
        '<trkpt lat="50.0005" lon="8.0000"><ele>630</ele></trkpt>' +
        '<trkpt lat="50.0010" lon="8.0000"><ele>700</ele></trkpt>' +
        '</trkseg><trkseg>' +
        '<trkpt lat="50.0000" lon="8.0005"><ele>650</ele></trkpt>' +
        '<trkpt lat="50.0000" lon="8.0010"><ele>620</ele></trkpt>' +
        '</trkseg></trk></gpx>'

    // Context property stand-in for the C++ GpxFileList object
    property QtObject gpxFiles: QtObject {
        property var files: [{ "name": "Test Track", "path": "/tmp/test.gpx", "size": 1 }]
        property string searchPathsHint: "/home/ceres/gpx"
        property string lastTrackPath: ""
        property int batteryPercent: 77
        property bool polling: true
        // No resume flag / keeper API any more (<= 1.4.11 had one): the
        // launcher patch alone keeps the app resident across display-off.
        // QSettings stand-in
        property var settings: ({})
        // 2.0.0: the paths handed to deleteTrack / the texts of
        // writeTextFile (path -> text); rescan() lets the written files
        // show up in the list like the real one finds them on disk
        property var deleted: []
        property var written: ({})
        function setBatteryPolling(on) { polling = on }
        function refreshBattery() {}
        function deleteTrack(path) {
            var out = []
            for (var i = 0; i < files.length; i++)
                if (files[i].path !== path)
                    out.push(files[i])
            var d = deleted
            d.push(path)
            deleted = []
            deleted = d
            files = out
            return true
        }
        function writeTextFile(path, text) {
            var w = written
            w[path] = text
            written = ({})
            written = w
            return true
        }
        function recordDir() { return "/tmp/rec" }
        function rescan() {
            var out = files.slice()
            for (var p in written) {
                var known = false
                for (var i = 0; i < out.length; i++)
                    if (out[i].path === p)
                        known = true
                if (!known)
                    out.push({ "name": p.substring(p.lastIndexOf("/") + 1).replace(/\.gpx$/, ""),
                               "path": p, "size": 1 })
            }
            files = out
        }
        function readTextFile(path) { return path.indexOf("/missing/") === 0 ? "" : root.gpxText }
        function settingValue(key, def) { return settings[key] !== undefined ? settings[key] : def }
        function setSetting(key, value) { var s = settings; s[key] = value; settings = ({}) ; settings = s }
    }
    // Stand-in for the C++ context property gpxHrSensor (main.cpp creates a
    // QHrmSensor and never destroys it): the stub type from
    // tests/host/stubs/QtSensors, which registers itself in TestProbe
    property QtObject gpxHrSensor: HrmSensor { }
    // Stand-in for the C++ context property fitbase (FitbaseBridge, 2.0.0):
    // `installed` is switched by the test, writeWorkout keeps its arguments
    property QtObject fitbase: QtObject {
        property bool installed: false
        property var personal: ({ "sex": "male", "age": 40, "weight": 75 })
        property int resting: 0
        property var workouts: []
        function fitbaseInstalled() { return installed }
        function fitbasePersonal() { return personal }
        function restingHrBpm() { return resting }
        function writeWorkout(startMs, endMs, durationS, distanceM, kcal, trimp, hrAvg, hrMax, hr) {
            var list = workouts
            list.push({ "startMs": startMs, "endMs": endMs, "durationS": durationS, "distanceM": distanceM,
                        "kcal": kcal, "trimp": trimp, "hrAvg": hrAvg, "hrMax": hrMax, "hr": hr })
            workouts = []
            workouts = list
            return "/home/ceres/.asteroid-workouts/" + startMs + "-hike.json"
        }
    }

    function check(name, cond, detail) {
        if (cond) {
            console.log("SMOKE PASS:", name)
        } else {
            failures++
            console.log("SMOKE FAIL:", name, detail !== undefined ? detail : "")
        }
    }

    // The LayerStack is the Item child of the application root that has a
    // "layers" list (the Application type also owns the flat mesh and the
    // indicators). The NavPage is the first pushed layer; the stats page,
    // when open, the second one.
    function stack() {
        var ch = app.children
        for (var i = 0; i < ch.length; i++)
            if (ch[i].layers !== undefined)
                return ch[i]
        return null
    }
    function navPage() {
        var s = stack()
        return (s && s.layers.length > 0) ? s.layers[0] : null
    }
    function topLayer() {
        var s = stack()
        return (s && s.layers.length > 0) ? s.layers[s.layers.length - 1] : null
    }
    // The track canvas of the navigation page
    function canvas() {
        var c = collect(navPage(), function(o) { return o.repaintEnabled !== undefined })
        return c.length > 0 ? c[0] : null
    }
    // The track list (first page): the Item with the hikeOngoing property
    function selectPage() {
        var c = collect(app, function(o) { return o.hikeOngoing !== undefined })
        return c.length > 0 ? c[0] : null
    }
    // An item by objectName inside a tree
    function byName(item, name) {
        var c = collect(item, function(o) { return o.objectName === name })
        return c.length > 0 ? c[0] : null
    }
    // Items of a tree matching a predicate (visual children, recursively)
    function collect(item, pred, out) {
        if (out === undefined)
            out = []
        if (!item)
            return out
        if (pred(item))
            out.push(item)
        var ch = item.children
        for (var i = 0; i < ch.length; i++)
            collect(ch[i], pred, out)
        return out
    }
    function isLabel(o) { return o.text !== undefined && o.font !== undefined }
    // The accuracy label (objectName accuracyLabel): "--" or "± N m"
    function accuracyLabel() {
        var c = collect(navPage(), function(o) { return o.objectName === "accuracyLabel" })
        return c.length > 0 ? c[0] : null
    }
    // The next-turn row of the navigation page (2.2.0): symbol + distance
    function turnRow() { return byName(navPage(), "turnRow") }
    function turnLabel() { return byName(navPage(), "turnLabel") }
    function turnIcon() { return byName(navPage(), "turnIcon") }
    // Content and layout of the next-turn row: visible as expected, text and
    // symbol kind (and the symbol's turn direction, degrees from "up"); while
    // shown: below the accuracy label, same right margin, the symbol left of
    // the text on the same centre line, the text in the accuracy's font size,
    // the symbol in the text's colour, the row inside the round display at
    // its centre line
    function checkTurnRow(name, visible, text, kind, branchDeg) {
        var row = turnRow(), tl = turnLabel(), ti = turnIcon(), acc = accuracyLabel()
        if (!row || !tl || !ti || !acc) {
            check(name, false, "row/label/icon/accuracy missing")
            return
        }
        var ok = row.visible === visible
        var detail = "visible=" + row.visible + " text=" + JSON.stringify(tl.text) + " kind=" + ti.kind
                   + " branch=" + ti.branchDeg + " (expected visible " + visible + ")"
        if (visible) {
            ok = tl.text === text && ti.kind === kind
                 && (branchDeg === undefined || Math.abs(ti.branchDeg - branchDeg) < 1e-9)
            detail += " expected " + JSON.stringify(text) + ", " + kind
        }
        if (visible) {
            var page = navPage()
            var pr = pageRect(row, page), pa = pageRect(acc, page), pl = pageRect(tl, page), pi = pageRect(ti, page)
            var layout = pr.y >= pa.y + pa.h - 0.01
                  && Math.abs((page.width - pr.x - pr.w) - (page.width - pa.x - pa.w)) < 0.01
                  && pi.x + pi.w <= pl.x + 0.01
                  && Math.abs((pi.y + pi.h / 2) - (pl.y + pl.h / 2)) < 0.6
                  && tl.font.pixelSize === acc.font.pixelSize
                  && Qt.colorEqual(ti.color, tl.color)
            var yc = pr.y + pr.h / 2
            var halfW = Math.sqrt(Math.max(0, 120 * 120 - (yc - 120) * (yc - 120)))
            layout = layout && pr.x >= 120 - halfW && pr.x + pr.w <= 120 + halfW
            ok = ok && layout
            detail += " | row x=" + pr.x.toFixed(1) + ".." + (pr.x + pr.w).toFixed(1) + " y=" + pr.y.toFixed(1)
                    + ".." + (pr.y + pr.h).toFixed(1) + " (bezel " + (120 - halfW).toFixed(1) + ".." + (120 + halfW).toFixed(1)
                    + ") | icon x=" + pi.x.toFixed(1) + " w=" + pi.w + " h=" + pi.h + " label x=" + pl.x.toFixed(1)
                    + " h=" + pl.h + " fontPx=" + tl.font.pixelSize + " | accuracy bottom=" + (pa.y + pa.h).toFixed(1)
                    + " right=" + (page.width - pa.x - pa.w).toFixed(1)
        }
        check(name, ok, detail)
    }
    // Records the path commands that TrackCanvas.traceTrack() issues
    // (moveTo / lineTo), so the clipping can be checked without pixels.
    function pathRecorder() {
        return { "cmds": [],
                 "moveTo": function(x, y) { this.cmds.push([ "M", x, y ]) },
                 "lineTo": function(x, y) { this.cmds.push([ "L", x, y ]) } }
    }
    function findLabel(item, text) {
        var all = collect(item, isLabel)
        for (var i = 0; i < all.length; i++)
            if (all[i].text === text)
                return all[i]
        return null
    }
    // Heart rate row of the navigation page (heart icon + value)
    function hrRow() { return byName(navPage(), "hrRow") }
    function hrLabel() { return byName(navPage(), "hrLabel") }
    function heartIcon() { return byName(navPage(), "heartIcon") }
    // The record page (2.0.0): the layer with the `recording` property
    function recordPage() {
        var c = collect(app, function(o) { return o.recording !== undefined && o.depth !== undefined })
        return c.length > 0 ? c[0] : null
    }
    // The detail page of a track (2.1.0): the layer with the `trackFile`
    // property (a destroyed page counts until the event loop runs)
    function detailPage() {
        var c = collect(app, function(o) { return o.trackFile !== undefined && o.depth !== undefined })
        return c.length > 0 ? c[0] : null
    }
    // 2.1.0: the detail page's vertical order on 240 px -- arrow and trash
    // level at the top, the two-line name block below them, the total
    // distance, the reverse switch, the start button at the bottom --
    // nothing overlapping, the name may wrap to two lines
    function checkDetailLayout(dp) {
        var back = byName(dp, "backButton"), del = byName(dp, "deleteButton")
        var name = byName(dp, "nameLabel"), cap = byName(dp, "distanceCaption")
        var val = byName(dp, "distanceLabel"), sw = byName(dp, "reverseRow"), start = byName(dp, "startButton")
        if (!back || !del || !name || !cap || !val || !sw || !start) {
            check("detail page: layout (all items present)", false, "missing")
            return
        }
        var rb = pageRect(back, dp), rd = pageRect(del, dp), rn = pageRect(name, dp)
        var rc = pageRect(cap, dp), rv = pageRect(val, dp), rs = pageRect(sw, dp), rt = pageRect(start, dp)
        var ok = true, detail = ""
        if (rn.y < rb.y + rb.h - 0.01 || rn.y < rd.y + rd.h - 0.01) { ok = false; detail += "name over the buttons; " }
        if (rc.y < rn.y + rn.h - 0.01) { ok = false; detail += "caption over the name; " }
        if (rv.y < rc.y + rc.h - 0.01) { ok = false; detail += "value over the caption; " }
        if (rs.y < rv.y + rv.h - 0.01) { ok = false; detail += "switch over the distance; " }
        if (rt.y < rs.y + rs.h - 0.01) { ok = false; detail += "start button over the switch; " }
        if (rt.y + rt.h > dp.height + 0.01) { ok = false; detail += "start button below the page; " }
        // The name is a block of exactly two lines (a short name centred in it)
        if (name.maximumLineCount !== 2 || name.wrapMode !== Text.Wrap || !(name.height > name.font.pixelSize * 2 && name.height < name.font.pixelSize * 3)) {
            ok = false; detail += "name block " + name.height.toFixed(1) + " px, " + name.maximumLineCount + " lines; "
        }
        // Arrow and trash level: same centre line, same distance from the edges
        if (Math.abs(rb.y - rd.y) > 0.01 || Math.abs(rb.x - (dp.width - rd.x - rd.w)) > 0.01
                || Math.abs(rb.h - rd.h) > 0.01) { ok = false; detail += "arrow/trash not level; " }
        // The trash keeps a touch area of at least 40 px
        if (rd.w < 40 || rd.h < 40) { ok = false; detail += "trash " + rd.w + " px; " }
        detail += "buttons " + rb.y.toFixed(0) + ".." + (rb.y + rb.h).toFixed(0) + ", name " + rn.y.toFixed(0) + ".." + (rn.y + rn.h).toFixed(0)
                + ", distance " + rc.y.toFixed(0) + ".." + (rv.y + rv.h).toFixed(0) + ", switch " + rs.y.toFixed(0) + ".." + (rs.y + rs.h).toFixed(0)
                + ", start " + rt.y.toFixed(0) + ".." + (rt.y + rt.h).toFixed(0) + " of " + dp.height
        check("detail page: vertical order arrow/trash (level), two-line name block, total distance, reverse switch, start button -- nothing overlaps (240 px)",
              ok, detail)
    }
    // A fix `along` metres north of (50, 8) with 3 m accuracy and altitude
    // 647.8 m ellipsoidal (= 600 m MSL): for the recording (no track)
    function recFix(northM) {
        var g = geo(northM, 0)
        TestProbe.emitFix(g.lat, g.lon, 0, 647.8, true, 3)
    }
    // The recorded points of the app's recording (record.js)
    function recPoints() { return Rec.pointCount(app.recording) }
    // What "Save" on the settings page ends up in (main.qml: saveSettings)
    function saveHrSettings(hr, mode, age) {
        app.settingsDraft = { "unit": "metric", "hr": hr, "hrMode": mode,
                              "sex": "male", "age": age || 40, "weight": 75 }
        app.saveSettings()
    }
    // A reading for the app and the reference record (continuous mode):
    // false when the app has the sensor switched off
    function emitHr(bpm) {
        var t = Date.now()
        var delivered = TestProbe.emitHr(bpm)
        if (delivered)
            HR.onReading(root.hrRef, bpm, t)
        return delivered
    }
    // ... and for the once-a-minute mode (the measurement is stored directly)
    function emitHrOnce(bpm) {
        var t = Date.now()
        var delivered = TestProbe.emitHr(bpm)
        if (delivered)
            HR.storeSample(root.hrRef, bpm, t)
        return delivered
    }

    // Course-up mapping of the real canvas (1.4.13), checked without pixels
    // through metrics()/traceTrack()/courseUp: view radius 100 m around
    // (50, 8), i.e. 118 px per 100 m. geo(northM, eastM) is a position in
    // metres from the centre.
    readonly property real mPerDeg: Math.PI / 180 * 6371000
    function geo(northM, eastM) {
        return { "lat": 50.0 + northM / mPerDeg,
                 "lon": 8.0 + eastM / (mPerDeg * Math.cos(50 * Math.PI / 180)) }
    }
    function courseUpChecks() {
        var gN = geo(50, 0), gE = geo(0, 50)
        rotMap.centerPos = { "lat": 50.0, "lon": 8.0 }
        rotMap.viewRadius = 100
        rotMap.segments = []
        rotMap.rotationDeg = NaN
        var m = rotMap.metrics()
        check("course-up: no course -> north-up (east right, north up), no N marker",
              isNaN(rotMap.rotationDeg) && rotMap.courseUp === false
              && Math.abs(m.x(50.0, 8.0) - 120) < 1e-9 && Math.abs(m.y(50.0, 8.0) - 120) < 1e-9
              && m.x(gE.lat, gE.lon) > 120 && Math.abs(m.y(gE.lat, gE.lon) - 120) < 1e-9
              && m.y(gN.lat, gN.lon) < 120 && Math.abs(m.x(gN.lat, gN.lon) - 120) < 1e-9)
        rotMap.rotationDeg = 90
        m = rotMap.metrics()
        check("course-up 90 (walking east): east up, north to the left, centre fixed",
              Math.abs(m.x(gE.lat, gE.lon) - 120) < 1e-9 && m.y(gE.lat, gE.lon) < 120
              && Math.abs(m.y(gN.lat, gN.lon) - 120) < 1e-9 && m.x(gN.lat, gN.lon) < 120
              && Math.abs(m.x(50.0, 8.0) - 120) < 1e-9 && Math.abs(m.y(50.0, 8.0) - 120) < 1e-9)
        rotMap.rotationDeg = 180
        m = rotMap.metrics()
        check("course-up 180 (walking south): north is down, east is left",
              m.y(gN.lat, gN.lon) > 120 && Math.abs(m.x(gN.lat, gN.lon) - 120) < 1e-9
              && m.x(gE.lat, gE.lon) < 120 && Math.abs(m.y(gE.lat, gE.lon) - 120) < 1e-9)
        // The lat/lon box of the view is the circumscribing box of the turned
        // rectangle: a point 1.3 radii east of the centre is outside the
        // north-up square (culled) but on the square turned by 45 degrees.
        var far = geo(0, 130)
        rotMap.rotationDeg = NaN
        m = rotMap.metrics()
        check("north-up box: 130 m east (1.3 radii) is outside -> culled", far.lon > m.maxLon)
        rotMap.rotationDeg = 45
        m = rotMap.metrics()
        var fx = m.x(far.lat, far.lon), fy = m.y(far.lat, far.lon)
        check("course-up 45: the box of the turned view contains 130 m east, and the point lies on the canvas",
              far.lon <= m.maxLon && far.lon >= m.minLon && far.lat <= m.maxLat && far.lat >= m.minLat
              && fx > 0 && fx < 240 && fy > 0 && fy < 240, "x=" + fx.toFixed(1) + " y=" + fy.toFixed(1))
        check("course-up 45: the box is the circumscribing box (larger than the north-up one)",
              m.maxLon - m.minLon > 2 * (100 + 8 * 100 / 118) / (mPerDeg * Math.cos(50 * Math.PI / 180)))
        rotMap.segments = [[geo(0, 125), geo(0, 130)]]
        var recTurned = pathRecorder()
        rotMap.traceTrack(recTurned, rotMap.metrics())
        rotMap.rotationDeg = NaN
        var recNorth = pathRecorder()
        rotMap.traceTrack(recNorth, rotMap.metrics())
        check("course-up 45: a segment on the turned edge is drawn; north-up it is culled",
              recTurned.cmds.length >= 2 && recNorth.cmds.length === 0,
              "turned=" + recTurned.cmds.length + " north-up=" + recNorth.cmds.length)
        rotMap.segments = []
        // Direction arrow while walking on the track: moved ahead of the dot
        // along the track -- in the turned map as well (the track here runs
        // north; with course 90 "ahead" is to the left)
        rotMap.segments = [[{ "lat": 50.0, "lon": 8.0 }, geo(600, 0)]]     // from the centre 600 m north
        rotMap.hasFix = true
        rotMap.nearestPoint = { "lat": 50.0, "lon": 8.0, "nextLat": geo(1, 0).lat, "nextLon": 8.0,
                                "seg": 0, "idx": 0, "t": undefined }
        rotMap.rotationDeg = NaN
        var apN = rotMap.arrowPlacement()
        rotMap.rotationDeg = 90
        var apE = rotMap.arrowPlacement()
        check("course-up: the direction arrow walks ahead of the dot in the turned map too (ahead = left at course 90)",
              apN && apN.hasDir && apN.shifted && apN.clear && apN.y < 120 - rotMap.dotRadiusPx && Math.abs(apN.x - 120) < 0.5
              && Math.abs(Math.cos(apN.ang)) < 1e-6 && Math.abs(Math.sin(apN.ang) + 1) < 1e-6
              && apE && apE.hasDir && apE.shifted && apE.clear && apE.x < 120 - rotMap.dotRadiusPx && Math.abs(apE.y - 120) < 0.5
              && Math.abs(Math.cos(apE.ang) + 1) < 1e-6 && Math.abs(Math.sin(apE.ang)) < 1e-6
              && Math.abs((120 - apE.x) - (120 - apN.y)) < 0.5,
              apN && apE ? "north-up y=" + apN.y.toFixed(1) + " ang=" + apN.ang.toFixed(3)
                             + " | 90 x=" + apE.x.toFixed(1) + " ang=" + apE.ang.toFixed(3) : "null")
        rotMap.nearestPoint = null
        rotMap.hasFix = false
        rotMap.segments = []
        rotMap.rotationDeg = 90
        check("course-up: courseUp is set with a course", rotMap.courseUp === true)
        rotMap.rotationDeg = 0
        check("course-up: course 0 (walking north) is course-up too", rotMap.courseUp === true)
        rotMap.rotationDeg = NaN
        check("back to north-up: courseUp false", rotMap.courseUp === false)
    }

    Loader {
        id: loader
        anchors.fill: parent
        source: "qml/main.qml"
    }

    Connections {
        target: loader.item
        function onCourseChanged() { root.courseChanges++ }
    }

    // Isolated copy of the real TrackCanvas for the course-up mapping tests
    // (1.4.13): rotation, lat/lon box of the turned view, north marker
    TrackCanvas {
        id: rotMap
        width: 240
        height: 240
    }

    // The six turn symbols (2.2.0) in isolation, for the direction of the
    // turn line per kind and the size in em (checkTurnSymbols), and the
    // finish flag (2.3.0)
    Item {
        visible: false
        TurnIcon { id: tiSlightLeft; kind: "slightLeft"; fontPx: 16 }
        TurnIcon { id: tiLeft; kind: "left"; fontPx: 16 }
        TurnIcon { id: tiSharpLeft; kind: "sharpLeft"; fontPx: 16 }
        TurnIcon { id: tiSlightRight; kind: "slightRight"; fontPx: 16 }
        TurnIcon { id: tiRight; kind: "right"; fontPx: 16 }
        TurnIcon { id: tiSharpRight; kind: "sharpRight"; fontPx: 16 }
        TurnIcon { id: tiFinish; kind: "finish"; fontPx: 16 }
    }

    function checkTurnSymbols() {
        var items = [tiSlightLeft, tiLeft, tiSharpLeft, tiSlightRight, tiRight, tiSharpRight]
        var degs = [-45, -90, -135, 45, 90, 135]
        var ok = true, detail = ""
        for (var i = 0; i < items.length; i++) {
            if (Math.abs(items[i].branchDeg - degs[i]) > 1e-9 || items[i].isFlag) {
                ok = false
                detail += items[i].kind + "=" + items[i].branchDeg + " " + items[i].isFlag + " "
            }
        }
        check("turn symbols: the six kinds draw the turn line at -45/-90/-135 (left) and 45/90/135 deg (right) from the direction of travel",
              ok, detail)
        check("turn symbols: about 1.25 em wide and 1 em high (16 px font: 20 x 16 px), turn line half the height, lines 2 px",
              tiLeft.implicitWidth === 20 && tiLeft.implicitHeight === 16 && tiLeft.lineWidthPx === 2 && tiLeft.stemPx === 8,
              tiLeft.implicitWidth + "x" + tiLeft.implicitHeight + " line " + tiLeft.lineWidthPx + " stem " + tiLeft.stemPx)
        check("turn symbols: 'finish' is the flag (no turn line, branch 0), the same size as the turns",
              tiFinish.isFlag === true && tiFinish.branchDeg === 0 && tiFinish.implicitWidth === 20 && tiFinish.implicitHeight === 16,
              tiFinish.kind + " flag=" + tiFinish.isFlag + " branch=" + tiFinish.branchDeg)
    }

    Timer {
        id: runner
        interval: 300
        running: true
        repeat: true
        onTriggered: root.next()
    }

    // Delivers a fix between two steps. 10.5 s after the previous fix: the
    // alarm is evaluated at most every 10 s, and fixes need >= 800 ms spacing.
    Timer {
        id: lateFix
        interval: 10500
        property real fixLat: NaN
        property real fixLon: NaN
        property var fixAcc: undefined
        onTriggered: TestProbe.emitFix(fixLat, fixLon, 0, undefined, undefined, fixAcc)
    }

    // Layout check for the 240x240 round display: a label must fit into the
    // circle at its vertical centre line. The status block sits in the top
    // right corner like the bottom labels (its box corner hangs over the
    // bezel, the glyph ink does not); the two bottom labels keep their
    // 1.2.0 margins on purpose and are only logged.
    function checkInside(page, name, infoOnlyBottom) {
        var cx = page.width / 2, cy = page.height / 2, r = Math.min(page.width, page.height) / 2
        var ok = true
        var labels = collect(page, isLabel)
        for (var i = 0; i < labels.length; i++) {
            var c = labels[i]
            if (c.text === "" || !c.visible)
                continue
            var gx = c.x, gy = c.y, p = c.parent, hidden = false
            while (p && p !== page) {
                gx += p.x; gy += p.y
                if (!p.visible) hidden = true
                p = p.parent
            }
            if (hidden)
                continue
            var yc = gy + c.height / 2
            var halfW = Math.sqrt(Math.max(0, r * r - (yc - cy) * (yc - cy)))
            var bottom = infoOnlyBottom && yc >= cy
            console.log("SMOKE geometry:", JSON.stringify(c.text), "x=" + gx.toFixed(1),
                        "y=" + gy.toFixed(1), "w=" + c.width.toFixed(1), "h=" + c.height.toFixed(1),
                        "fontPx=" + c.font.pixelSize.toFixed(1),
                        "bezelX=" + (cx - halfW).toFixed(1) + ".." + (cx + halfW).toFixed(1),
                        bottom ? "(info only)" : "(checked)")
            if (bottom)
                continue
            if (gx < cx - halfW - 1.5 || gx + c.width > cx + halfW + 1.5)
                ok = false
        }
        check(name, ok)
    }

    // 12 m east of the on-track point (between 10 and 15 m: yellow); the
    // test track runs north, so only a sideways offset leaves it
    readonly property real lonNear: 8.0 + 12 / (111195 * Math.cos(50.0005 * Math.PI / 180))
    // Arrow placement while 12 m beside the track (checked one step later,
    // after the grey dot check).
    property var arrowBeside: null

    function next() {
        switch (step++) {
        case 0:
            check("app loaded", app !== null && app.track === null)
            // The host test has no catalog: the texts are the raw IDs, and
            // "id-title-app" is wider than the real "GPXHike" of the title
            // bar -- the catalog would deliver the latter (geometry checks)
            byName(selectPage(), "brandLabel").text = "GPXHike"
            check("battery polling on at start (display on)", gpxFiles.polling === true)
            check("flat mesh animates on the track list", app.flatMesh !== null && app.flatMesh.animated === true)
            check("no right indicator without navigation page", app.rightIndicVisible === false)
            app.selectTrack({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 1:
            check("nav page pushed, track parsed", navPage() !== null && app.track !== null
                  && app.track.pointCount === 5)
            checkInside(navPage(), "nav page: labels inside the round display", true)
            check("flat mesh frozen on the navigation page", app.flatMesh.animated === false)
            check("right indicator hints at the stats page", app.rightIndicVisible === true)
            check("gps interval 2 Hz (500 ms) with display on", app.gpsIntervalMs === 500)
            check("sources inactive before start", TestProbe.positionSource.active === false
                  && TestProbe.satelliteSource.active === false)
            // Start and finish symbols: first point of the first segment and
            // last point of the last segment, both inside the overview.
            var cv1 = canvas()
            check("markers: start = first, goal = last track point",
                  cv1.trackStart && cv1.trackStart.lat === 50.0 && cv1.trackStart.lon === 8.0
                  && cv1.trackGoal && cv1.trackGoal.lat === 50.0 && Math.abs(cv1.trackGoal.lon - 8.0010) < 1e-9)
            var mp1 = cv1.markerPositions(cv1.metrics())
            check("markers: both on screen in the overview",
                  mp1.start && mp1.start.on === true && mp1.goal && mp1.goal.on === true)
            var aic0 = collect(navPage(), function(o) { return o.objectName === "altitudeIcon" })
            check("mountain icon: hidden as long as there is no altitude",
                  aic0.length === 1 && aic0[0].visible === false)
            check("track lengths: 2 segments with connector (~264 m)",
                  app.trackLengths.total > 262 && app.trackLengths.total < 266,
                  "total=" + (app.trackLengths ? app.trackLengths.total.toFixed(1) : "n/a"))
            check("elevation: <ele> parsed, profile with one entry per vertex (600, 630, 700, 650, 620), no projected position yet",
                  app.track.segments[0][1].ele === 630 && app.trackElev !== null && app.trackElev.length === 5
                  && app.trackElev[2].ele === 700 && app.trackElev[4].ele === 620
                  && Math.abs(app.trackElev[1].along - 55.6) < 0.5 && isNaN(app.trackAlong)
                  && app.elevThresholdM === 10 && app.elevFarM === 2000,
                  app.trackElev ? JSON.stringify(app.trackElev) : "null")
            check("top row: forward arrow next to the clock",
                  collect(navPage(), function(o) { return o.iconName === "ios-arrow-forward" }).length === 1)
            check("status block: font l(6.5) = 15.6 px", findLabel(navPage(), "77 %") !== null
                  && Math.abs(findLabel(navPage(), "77 %").font.pixelSize - 15.6) < 0.6, "px=" + (findLabel(navPage(), "77 %") ? findLabel(navPage(), "77 %").font.pixelSize : -1))
            // The next-turn display (2.2.0): the six symbols, and the row
            // on the page hidden before the navigation starts
            checkTurnSymbols()
            checkTurnRow("next turn: hidden before the start (no navigation)", false, "", "left")
            check("next turn: no turn ahead computed yet", isNaN(app.turnAheadM) && app.turnKind === "")
            // Course-up mapping of the canvas (1.4.13) on an isolated copy
            courseUpChecks()
            check("app: no course yet -> map north-up", isNaN(app.course) && isNaN(canvas().rotationDeg)
                  && canvas().courseUp === false)
            checkButtonsOnTop(navPage(), "navigation page")
            // Zoom toggle: first press zooms out to 500 m (animated, 700 ms)
            app.toggleZoom()
            runner.interval = 1000
            break
        case 2:
            runner.interval = 300
            check("zoom toggle: zoomed out to 500 m", app.zoomManual === true && app.zoomFar === true
                  && Math.abs(app.viewRadius - 500) < 0.5, "r=" + app.viewRadius)
            app.updateScale(5000)
            check("manual zoom ignores the automatic zoom", Math.abs(app.viewRadius - 500) < 0.5)
            app.toggleZoom()                // second press: zoom in to 50 m
            runner.interval = 1000
            break
        case 3:
            runner.interval = 1000
            check("zoom toggle: zoomed in to 50 m", app.zoomFar === false
                  && Math.abs(app.viewRadius - 50) < 0.5, "r=" + app.viewRadius)
            // Automatic zoom (not manual) is limited to 50 m at the bottom.
            // The Behaviour animates assignments, so give it a step.
            app.zoomManual = false
            app.viewRadius = 200
            break
        case 4:
            app.updateScale(1)
            // Statistics page before the start (1.8.0-r2): "to go" shows the
            // whole track, the elevation figures the whole track too
            TestProbe.swipeLeft()
            break
        case 5:
            checkButtonsOnTop(topLayer(), "stats page before the start")
            check("stats page before the start: elapsed/walked/speed/time left '--', to go = whole track (0.3 km), + Hm = whole track",
                  stack().layers.length === 2 && topLayer() !== navPage() && rowsOf(topLayer()).length === 7
                  && rowsOf(topLayer())[0].valueText === "--" && rowsOf(topLayer())[1].valueText === "--"
                  && rowsOf(topLayer())[2].valueText === Units.fmtKm(false, app.trackLengths.total)
                  && rowsOf(topLayer())[3].valueText === "100 m" && rowsOf(topLayer())[4].valueText === "80 m"
                  && rowsOf(topLayer())[5].valueText === "--" && rowsOf(topLayer())[6].valueText === "--",
                  rowsOf(topLayer()).length === 7 ? rowsOf(topLayer()).map(function(r) { return r.valueText }).join(" | ") : "rows")
            topLayer().pop()
            runner.interval = 300
            check("automatic zoom never closer than 50 m", Math.abs(app.viewRadius - 50) < 0.5,
                  "r=" + app.viewRadius)
            app.zoomManual = true          // back to the toggle's state (50 m)
            check("back on the navigation page after the early statistics visit", stack().layers.length === 1 && topLayer() === navPage())
            app.startNavigation()
            // Simulate a fatal start error of the geoclue master client
            // (Qt 6: UnknownSourceError = 2) -> the app must recreate the source
            TestProbe.positionSource.sourceError = 2
            break
        case 6:
            check("navigating (no keep-alive helper: the launcher patch alone)",
                  app.navigating === true && typeof gpxFiles.setResumeFlag === "undefined"
                  && typeof gpxFiles.hasResumeFlag === "undefined")
            check("fatal source error -> source switched off for recreation",
                  app.gpsEnabled === false && TestProbe.positionSource.active === false
                  && app.gpsRestarts === 1, "enabled=" + app.gpsEnabled + " restarts=" + app.gpsRestarts)
            TestProbe.positionSource.sourceError = 0
            runner.interval = 2000
            break
        case 7:
            runner.interval = 300
            check("source recreated after 1.5 s", app.gpsEnabled === true
                  && TestProbe.positionSource.active === true
                  && TestProbe.positionSource.updateInterval === 500)
            check("accuracy: \"--\" before the first trusted fix (navigating)",
                  accuracyLabel() !== null && accuracyLabel().text === "--" && accuracyLabel().visible === true)
            checkTurnRow("next turn: navigating without a fix yet -> hidden (no GPS fix)", false)
            check("satellite source active with display on", TestProbe.satelliteSource.active === true)
            TestProbe.emitFix(50.0005, 7.995, 3600 * 1000)   // 1 h old, ~350 m off track
            break
        case 8:
            check("stale cached fix ignored", app.hasFix === false, "hasFix=" + app.hasFix)
            TestProbe.emitSats(6, 4)
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true)   // on the track, with altitude (ellipsoidal: 600 m MSL after the geoid offset)
            runner.interval = 900
            break
        case 9:
            check("fresh fix accepted", app.hasFix === true && app.distanceToTrack < 1,
                  "dist=" + app.distanceToTrack)
            check("alarm armed after on-track fix", app.offTrack.state === 1)
            check("restart counter cleared by a fix", app.gpsRestarts === 0)
            check("position dot green on track (canvas bound)", app.positionColor === app.posColorOnTrack
                  && canvas().userColor === app.posColorOnTrack)
            check("SAT label: satellites with signal / in view, green with a reliable fix",
                  findLabel(navPage(), "SAT 4/6") !== null && findLabel(navPage(), "SAT 4/6").visible
                  && findLabel(navPage(), "SAT 4/6").color === app.posColorOnTrack)
            check("altitude current: remembered, label green", Math.abs(app.lastAltitude - 600) < 0.01
                  && app.altitudeCurrent === true && findLabel(navPage(), "600 m") !== null
                  && findLabel(navPage(), "600 m").color === app.posColorOnTrack)
            // Stub fidelity: the real QML coordinate type has no altitudeValid
            // (reading it is undefined). If someone "fixes" the stub by adding
            // it again, an app that relies on it would pass here and fail on
            // the watch -- as it did until 12.12.
            check("stub mirrors Qt: coordinate has no altitudeValid, Position has",
                  TestProbe.positionSource.position.coordinate.altitudeValid === undefined
                  && TestProbe.positionSource.position.altitudeValid === true)
            check("altitude: ellipsoidal 647.8 m shown as 600 m MSL (geoid 47.8 m)",
                  Math.abs(app.position.alt - 647.8) < 0.001 && app.position.altValid === true
                  && Math.abs(app.altitude - 600) < 0.001)
            // Accuracy of the fix below the SAT label (the stub's fixes carry
            // 5 m unless told otherwise): green with evidence.
            check("accuracy: ± 5 m shown in green under the SAT label",
                  findLabel(navPage(), "± 5 m") !== null
                  && findLabel(navPage(), "± 5 m").color === app.posColorOnTrack
                  && findLabel(navPage(), "± 5 m").visible === true,
                  findLabel(navPage(), "± 5 m") ? "y=" + findLabel(navPage(), "± 5 m").y.toFixed(1) : "missing")
            checkInside(navPage(), "nav page with SAT and accuracy: labels inside the round display", true)
            // Next turn (2.2.0): on track at 55.6 m, the test track's first
            // turn (end of segment 1, ~162 deg right into the connector) is
            // 55.6 m ahead: symbol "sharpRight" + "56 m" below the accuracy
            checkTurnRow("next turn: on track at 55.6 m the first turn (111 m, 162 deg right) 56 m ahead -- symbol sharpRight + \"56 m\" below the accuracy, same right margin and font size, inside the round display",
                         true, "56 m", "sharpRight", 135)
            check("next turn: app state -- distance 55.6 m, kind sharpRight, turn point still armed",
                  Math.abs(app.turnAheadM - 55.6) < 0.5 && app.turnKind === "sharpRight" && app.turnAlert.turns[0].armed === true,
                  "ahead=" + app.turnAheadM + " kind=" + app.turnKind)
            // Direction arrow: on the track the own-position dot sits on the
            // nearest point, so the arrow must have moved ahead along the
            // track (which runs north here) and keep clear of the dot.
            var apOn = canvas().arrowPlacement()
            var dOn = apOn ? Math.sqrt(Math.pow(apOn.x - canvas().width / 2, 2)
                                      + Math.pow(apOn.y - canvas().height / 2, 2)) : NaN
            check("arrow: on the track it moves ahead of the dot",
                  apOn !== null && apOn.onScreen === true && apOn.hasDir === true
                  && apOn.shifted === true && apOn.clear === true
                  && dOn >= canvas().dotRadiusPx + canvas().markerGapPx,
                  apOn ? "d=" + dOn.toFixed(1) + " px, shifted=" + apOn.shifted
                         + ", clear=" + apOn.clear : "null")
            check("arrow: ahead = up the track (north), on the track line",
                  apOn && apOn.y < canvas().height / 2 - canvas().dotRadiusPx
                  && Math.abs(apOn.x - canvas().width / 2) < 0.5,
                  apOn ? "x=" + apOn.x.toFixed(1) + " y=" + apOn.y.toFixed(1) + " ang=" + apOn.ang.toFixed(2) : "null")
            // Long legs (sparse track, or any track when zoomed in): the track
            // must lead out of the screen instead of vanishing. The first
            // segment of the test track runs north through our position; at
            // the 50 m view radius both of its ends (55.6 m) are off screen.
            var cv9 = canvas()
            var rec9 = pathRecorder()
            cv9.traceTrack(rec9, cv9.metrics())
            var yLo = Infinity, yHi = -Infinity, xDev = 0
            for (var k9 = 0; k9 < rec9.cmds.length; k9++) {
                yLo = Math.min(yLo, rec9.cmds[k9][2])
                yHi = Math.max(yHi, rec9.cmds[k9][2])
                xDev = Math.max(xDev, Math.abs(rec9.cmds[k9][1] - cv9.width / 2))
            }
            check("track: a long leg is clipped at the view edge, not dropped",
                  rec9.cmds.length >= 3 && Math.abs(yLo + cv9.edgeMarginPx) < 0.01
                  && Math.abs(yHi - cv9.height - cv9.edgeMarginPx) < 0.01 && xDev < 0.01,
                  "cmds=" + rec9.cmds.length + " y=" + yLo.toFixed(1) + ".." + yHi.toFixed(1)
                  + " viewRadius=" + app.viewRadius.toFixed(1))
            var mp9 = cv9.markerPositions(cv9.metrics())
            check("markers: off screen when zoomed in (start 56 m south, goal 111 m away)",
                  mp9.start && mp9.start.on === false && mp9.goal && mp9.goal.on === false)
            var aic9 = collect(navPage(), function(o) { return o.objectName === "altitudeIcon" })
            var altLbl9 = findLabel(navPage(), "600 m")
            check("mountain icon: shown with an altitude, left of the number, same colour",
                  aic9.length === 1 && aic9[0].visible === true && altLbl9 !== null
                  && aic9[0].x >= 0 && aic9[0].x + aic9[0].width <= altLbl9.x + 0.01
                  && aic9[0].color === altLbl9.color,
                  aic9.length === 1 ? "x=" + aic9[0].x.toFixed(1) + " w=" + aic9[0].width
                                    + " label.x=" + (altLbl9 ? altLbl9.x.toFixed(1) : "?") : "missing")
            check("stats started at the first on-track fix (startAlong = nearest leg position, 55.6 m)",
                  app.stats.started === true && Math.abs(app.stats.startAlong - 55.6) < 0.5
                  && Math.abs(app.stats.walkedM) < 0.01, "startAlong=" + app.stats.startAlong)
            check("elevation: the projected position follows every fix with evidence (55.6 m along)",
                  Math.abs(app.trackAlong - 55.6) < 0.5, "along=" + app.trackAlong)
            check("stats: ~208 m to go (264 total - 56 along)", Stats.remaining(app.stats, app.trackLengths.total) > 205
                  && Stats.remaining(app.stats, app.trackLengths.total) < 220,
                  "rem=" + Stats.remaining(app.stats, app.trackLengths.total).toFixed(1))
            TestProbe.emitFix(50.0005, lonNear, 0, 647.8, true)  // 12 m beside the track
            runner.interval = 900
            break
        case 10:
            check("position dot yellow 10-15 m beside the track", app.distanceToTrack > 10
                  && app.distanceToTrack < 15 && app.positionColor === app.posColorNear
                  && canvas().userColor === app.posColorNear, "dist=" + app.distanceToTrack.toFixed(1))
            // Course from the positions needs 2.5 x accuracy: 12 m with 5 m
            // accuracy stay under the 12.5 m -> no course yet, map north-up
            check("course-up app: 12 m with 5 m accuracy is below the 12.5 m needed -> still north-up",
                  isNaN(app.course), "course=" + app.course)
            check("distance label: whole metres, colour of the dot",
                  findLabel(navPage(), "12 m") !== null && findLabel(navPage(), "12 m").color === app.posColorNear)
            // 2.2.0: not on track (12 m > 10 m) -> the next-turn row goes
            checkTurnRow("next turn: 12 m beside the track (not on track) -> hidden", false)
            // 1.9.0: the distance really walked (odometer over the fixes). 12 m
            // in 0.9 s with 5 m accuracy: under the 12.5 m step / a jump -- nothing
            check("stats: the 12 m sideways jump of the test is no way walked (odometer since 1.9.0)",
                  Math.abs(app.stats.walkedM) < 0.01, "walked=" + app.stats.walkedM)
            arrowBeside = canvas().arrowPlacement()
            TestProbe.emitSats(3, 0)                               // reception lost
            TestProbe.emitFix(50.0005, lonNear, 0, undefined, undefined, NaN)   // no accuracy = no evidence
            runner.interval = 900
            break
        case 11:
            check("position dot grey without evidence (no accuracy)", app.positionColor === app.posColorNoRecv
                  && app.fixReliable === false
                  && canvas().userColor === app.posColorNoRecv)
            check("satellites without signal: 0 usable shown, none with signal",
                  app.satsUsable === 0 && app.satsInView === 3 && findLabel(navPage(), "SAT 0/3") !== null,
                  "usable=" + app.satsUsable + " inView=" + app.satsInView)
            check("accuracy: without evidence the label falls back to \"--\" in grey, like SAT",
                  accuracyLabel() !== null && accuracyLabel().text === "--"
                  && accuracyLabel().color === app.posColorNoRecv
                  && findLabel(navPage(), "± 5 m") === null,
                  accuracyLabel() ? accuracyLabel().text + " " + accuracyLabel().color : "missing")
            checkTurnRow("next turn: fix without evidence (no GPS fix to trust) -> hidden, state cleared", false)
            check("next turn: without evidence the app state is cleared", isNaN(app.turnAheadM) && app.turnKind === "")
            // Before that: 12 m beside the track the nearest point is far
            // enough from the centre for the arrow to stay where it is.
            check("arrow: beside the track it stays on the nearest point",
                  arrowBeside !== null && arrowBeside.shifted === false && arrowBeside.clear === true,
                  arrowBeside ? "shifted=" + arrowBeside.shifted + ", clear=" + arrowBeside.clear : "null")
            check("altitude stale: last value kept, label grey", app.altitudeCurrent === false
                  && Math.abs(app.lastAltitude - 600) < 0.01
                  && findLabel(navPage(), "600 m") !== null && findLabel(navPage(), "600 m").color === app.posColorNoRecv)
            TestProbe.emitSats(6, 4)
            TestProbe.emitFix(50.0100, 8.0000, 0, undefined, undefined, 8)   // ~1 km off, < 10 s later
            runner.interval = 300
            break
        case 12:
            check("position dot red off track", app.positionColor === app.posColorOff)
            // The plugin emits empty lists when its request timed out: not "0 sats"
            TestProbe.emitSats(0, 0)
            check("empty satellite update (gap) keeps the last counts",
                  app.satsInView === 6 && app.satsInUse === 4)
            check("off track within 10 s: throttled, no alarm", TestProbe.buzzCount === 0
                  && app.offTrackAlert === false, "buzz=" + TestProbe.buzzCount)
            check("stats: the 1 km jump of the test is implausible (25 km/h limit) -- nothing walked",
                  Math.abs(app.stats.walkedM) < 0.01, "walked=" + app.stats.walkedM.toFixed(1))
            check("stats: ~157 m to go from the segment end",
                  Stats.remaining(app.stats, app.trackLengths.total) > 150
                  && Stats.remaining(app.stats, app.trackLengths.total) < 165)
            checkTurnRow("next turn: 1 km off track -> hidden", false)
            runner.interval = 10500
            break
        case 13:
            runner.interval = 900
            // The display-off GPS rate kicks in after 30 s (no GNSS engine
            // reconfiguration on every wrist movement); shortened here.
            app.gpsSlowAfterMs = 300
            // No further fix until case 16: the receiver "stops delivering"
            // (indoors). The fix timeout (15 s) is shortened for the test
            // (below the 900 ms until the next check).
            app.fixTimeoutOverrideMs = 400
            TestProbe.emitFix(50.0101, 8.0000, 0, undefined, undefined, 8)   // evaluated now (slightly moved)
            break
        case 14:
            runner.interval = 300
            check("alarm: two buzzes, alert shown", TestProbe.buzzCount === 2 && app.offTrackAlert === true,
                  "buzz=" + TestProbe.buzzCount)
            check("no fix for a while -> reception lost: SAT and dot grey, position kept",
                  app.fixTimedOut === true && app.fixReliable === false && app.hasFix === true
                  && isFinite(app.distanceToTrack)
                  && findLabel(navPage(), "SAT 4/6").color === app.posColorNoRecv
                  && app.positionColor === app.posColorNoRecv && canvas().userColor === app.posColorNoRecv
                  && app.altitudeCurrent === false, "timedOut=" + app.fixTimedOut)
            // 12.12.: indoors the receiver simply stops delivering; the last
            // green accuracy ("± 8 m" from the fix before) must not stick.
            check("accuracy: no fix for a while -> \"--\" in grey (not the last green value)",
                  accuracyLabel() !== null && accuracyLabel().text === "--"
                  && accuracyLabel().color === app.posColorNoRecv,
                  accuracyLabel() ? accuracyLabel().text + " " + accuracyLabel().color : "missing")
            checkTurnRow("next turn: no fix for a while (fix timeout) -> hidden", false)
            check("elapsed counts play time since the first on-track fix",
                  Stats.elapsed(app.stats, Date.now()) > 8000, "elapsed=" + Stats.elapsed(app.stats, Date.now()))
            // Short display-off phases keep the 1 s rate (no GNSS engine
            // reconfiguration on every wrist movement)
            TestProbe.setDisplayOn(false)
            check("display off: gps stays at 2 Hz right away", app.gpsIntervalMs === 500)
            runner.interval = 1200
            break
        case 15:
            check("display off > 30 s -> gps 10 s", app.gpsIntervalMs === 10000
                  && TestProbe.positionSource.updateInterval === 10000)
            check("display off -> satellite source keeps running (no 0/0 on wake)",
                  TestProbe.satelliteSource.active === true)
            check("display off -> nav page/canvas gated", navPage().displayOn === false
                  && canvas().repaintEnabled === false)
            check("display off -> battery polling off", gpxFiles.polling === false)
            // The only keep-alive: lipstick's compositor patch skips windows
            // that override system gestures, so the flag must survive the
            // display-off phase untouched.
            check("display off while a track is loaded: override flag stays set (launcher keeps the app)",
                  app.overridesSystemGestures === true && app.displayOffWithTrack === true)
            check("no extra buzz while alerted", TestProbe.buzzCount === 2)
            check("hike record persisted on display-off", typeof gpxFiles.settings["hike"] === "string"
                  && gpxFiles.settings["hike"].indexOf("walkedM") > 0)
            runner.interval = 10500
            break
        case 16:
            runner.interval = 300
            TestProbe.setDisplayOn(true)
            app.fixTimeoutOverrideMs = 0
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true)   // back on the track
            break
        case 17:
            check("back on track: alert cleared, armed", app.offTrackAlert === false && app.offTrack.state === 1)
            // Course over ground (heading.js): the fix before was 1 km north,
            // this one is back on the track -> first course: south (180),
            // and the app's canvas turns accordingly (course-up)
            check("course-up app: 1 km south of the last fix -> course 180, map follows (course-up)",
                  Math.abs(app.course - 180) < 0.5 && canvas().rotationDeg === app.course
                  && canvas().courseUp === true,
                  "course=" + app.course)
            check("wake after display-off: app still there, same instance, override flag still set",
                  app.displayOffWithTrack === false && app.overridesSystemGestures === true
                  && app.track !== null && app.navigating === true)
            check("position dot green again", app.positionColor === app.posColorOnTrack)
            checkTurnRow("next turn: back on track (fix at 55.6 m again) -> shown again: sharpRight, \"56 m\"", true, "56 m", "sharpRight", 135)
            check("fix back: timeout cleared, SAT green again",
                  app.fixTimedOut === false && app.fixReliable === true
                  && findLabel(navPage(), "SAT 4/6").color === app.posColorOnTrack)
            check("stats: the 1 km jumps back and forth of the test are no way walked (0 m)", Math.abs(app.stats.walkedM) < 0.01,
                  "walked=" + app.stats.walkedM.toFixed(1))
            app.pauseNavigation()
            break
        case 18:
            check("paused: sources off, alarm reset", app.navigating === false
                  && TestProbe.positionSource.active === false && app.offTrack.state === 0)
            checkTurnRow("next turn: paused -> hidden (no current fix while paused)", false)
            check("paused: map north-up again (user's wish, 1.4.15)",
                  isNaN(app.course) && isNaN(canvas().rotationDeg) && canvas().courseUp === false,
                  "course=" + app.course)
            // Paused = no current fix (1.5.2): like a reception loss, dot,
            // altitude and distance grey; the position itself stays (map centre)
            check("paused: position dot, altitude and distance grey like on a reception loss (1.5.2)",
                  app.fixReliable === false && app.hasFix === true
                  && app.positionColor === app.posColorNoRecv && canvas().userColor === app.posColorNoRecv
                  && app.altitudeCurrent === false && Math.abs(app.lastAltitude - 600) < 0.01
                  && findLabel(navPage(), "600 m") !== null
                  && findLabel(navPage(), "600 m").color === app.posColorNoRecv
                  && byName(navPage(), "distanceLabel") !== null
                  && byName(navPage(), "distanceLabel").text !== ""
                  && byName(navPage(), "distanceLabel").color === app.posColorNoRecv,
                  "altitude colour=" + (findLabel(navPage(), "600 m") ? findLabel(navPage(), "600 m").color : "?"))
            check("paused: elapsed time frozen", !isFinite(app.stats.playSinceMs) && app.stats.elapsedMs > 15000,
                  "elapsedMs=" + app.stats.elapsedMs)
            root.pausedElapsed = app.stats.elapsedMs
            // The forward arrow opens the statistics page (the swipe follows below)
            collect(navPage(), function(o) { return o.iconName === "ios-arrow-forward" })[0].clicked(null)
            break
        case 19:
            check("forward arrow opens the stats page", stack().layers.length === 2
                  && topLayer() !== navPage())
            check("stats page covers the map: no repaint, right indicator off",
                  navPage().covered === true && canvas().repaintEnabled === false
                  && app.rightIndicVisible === false && app.flatMesh.animated === false)
            check("overrides stay set (app stays resident on the stats page)",
                  app.overridesSystemGestures === true)
            checkStatsPage(topLayer())
            // Back chevron on the statistics page (1.5.1): the way back
            // without the swipe
            check("stats page: back chevron present", byName(topLayer(), "backButton") !== null
                  && byName(topLayer(), "backButton").iconName === "ios-arrow-back")
            // Settings page (1.6.0): the cog opens it (checked below); the
            // back chevron is exercised after the settings rounds.
            check("stats page: cog present", byName(topLayer(), "settingsButton") !== null
                  && byName(topLayer(), "settingsButton").iconName === "ios-settings")
            // 1.8.0: the cog a bit smaller (l(16) = 38.4 px instead of the
            // IconButton's 48 px), the back chevron unchanged; r2: the cog's
            // centre on the arrow's centre line and equally far from its
            // edge (it sat higher in r1)
            var cog19 = byName(topLayer(), "settingsButton"), back19 = byName(topLayer(), "backButton")
            check("stats page: cog smaller than the standard icon button (l(16) = 38.4 px), back chevron 48 px",
                  Math.abs(cog19.width - 38.4) < 0.6 && Math.abs(cog19.height - 38.4) < 0.6
                  && back19.width === 48,
                  "cog=" + cog19.width + " back=" + back19.width)
            check("stats page: cog and back arrow share the centre line and sit equally far from their edges (level, r2)",
                  Math.abs((cog19.y + cog19.height / 2) - (back19.y + back19.height / 2)) < 0.01
                  && Math.abs((240 - (cog19.x + cog19.width / 2)) - (back19.x + back19.width / 2)) < 0.01,
                  "cog y=" + cog19.y.toFixed(1) + " h=" + cog19.height + " centre x=" + (cog19.x + cog19.width / 2).toFixed(1)
                  + ", arrow y=" + back19.y.toFixed(1) + " h=" + back19.height + " centre x=" + (back19.x + back19.width / 2).toFixed(1))
            // Elevation figures (1.8.0) are computed when the page is opened
            // and follow the projected position; the strings on the page are
            // bound to them. Far from the track (> 2 km) the whole track
            // counts; without elevation data the figures would be "--".
            var dSave = app.distanceToTrack
            app.distanceToTrack = 2500
            app.refreshElevation()
            check("elevation: more than 2 km from the track -> the whole track (up 100 m / down 80 m)",
                  app.elevUpText === "100 m" && app.elevDownText === "80 m"
                  && rowsOf(topLayer())[3].valueText === "100 m" && rowsOf(topLayer())[4].valueText === "80 m",
                  app.elevUpText + " " + app.elevDownText)
            app.distanceToTrack = dSave
            app.refreshElevation()
            check("elevation: back within 2 km -> from the projected position again (70 / 80 m)",
                  app.elevUpText === "70 m" && app.elevDownText === "80 m"
                  && rowsOf(topLayer())[3].valueText === "70 m")
            var teSave = app.trackElev
            app.trackElev = [{ "along": 0, "ele": NaN }, { "along": 100, "ele": NaN }]
            app.refreshElevation()
            check("elevation: a track without <ele> -> '--'",
                  app.elevUpText === "--" && app.elevDownText === "--"
                  && rowsOf(topLayer())[3].valueText === "--" && rowsOf(topLayer())[4].valueText === "--")
            app.trackElev = null
            app.refreshElevation()
            check("elevation: no profile (no track) -> '--'", app.elevUpText === "--" && app.elevDownText === "--")
            app.trackElev = teSave
            app.refreshElevation()
            check("elevation: profile back -> 70 / 80 m", app.elevUpText === "70 m" && app.elevDownText === "80 m")
            byName(topLayer(), "settingsButton").clicked(null)
            runner.interval = 600
            break
        // --- settings page (1.6.0): open, defaults, disabled rows, dirty, save, leave question
        case 20:
            check("cog opens the settings page one layer further right (3 layers, on top)",
                  stack().layers.length === 3 && topLayer() !== navPage()
                  && topLayer().dirty !== undefined && app.settingsItem === topLayer()
                  && app.settingsDirty === false)
            var sp0 = topLayer()
            check("settings page: back chevron, title, save button disabled and dimmed",
                  byName(sp0, "backButton") !== null && byName(sp0, "backButton").iconName === "ios-arrow-back"
                  && byName(sp0, "titleLabel") !== null && byName(sp0, "titleLabel").text === "id-settings-title"
                  && byName(sp0, "saveButton") !== null && byName(sp0, "saveButton").text === "id-settings-save"
                  && byName(sp0, "saveButton").enabled === false && byName(sp0, "saveButton").opacity < 0.5)
            check("settings page: defaults -- m / km, hr off, once a minute, male, 40 years, 75 kg",
                  sp0.unit === "metric" && sp0.hr === false && sp0.hrMode === "perMinute" && sp0.sex === "male"
                  && sp0.age === 40 && sp0.weight === 75
                  && byName(sp0, "unitRow").currentValue === "m / km"
                  && byName(sp0, "hrRow").checked === false
                  && byName(sp0, "modeValue").text === "id-settings-hr-minute"
                  && byName(sp0, "sexRow").currentValue === "id-settings-male"
                  && byName(sp0, "ageRowValue").text === "40 id-settings-years"
                  && byName(sp0, "weightRowValue").text === "75 kg",
                  byName(sp0, "ageRowValue").text + " | " + byName(sp0, "weightRowValue").text)
            check("settings page: hr off -> rate, sex, age and weight visible but disabled and dimmed",
                  byName(sp0, "modeRow").enabled === false && byName(sp0, "modeRow").opacity < 0.5
                  && byName(sp0, "sexRow").enabled === false && byName(sp0, "sexRow").opacity < 0.5
                  && byName(sp0, "ageRow").enabled === false && byName(sp0, "ageBlock").opacity < 0.5
                  && byName(sp0, "weightRow").enabled === false && byName(sp0, "weightBlock").opacity < 0.5
                  && byName(sp0, "unitRow").enabled === true)
            checkInside(sp0, "settings page: labels inside the round display", true)
            checkButtonsOnTop(sp0, "settings page")
            byName(sp0, "unitRow").clicked()            // m / km -> ft / mi
            break
        case 21:
            check("unit cycled to ft / mi: draft differs, save enabled, saved settings untouched",
                  topLayer().unit === "imperial" && byName(topLayer(), "unitRow").currentValue === "ft / mi"
                  && topLayer().dirty === true && app.settingsDirty === true
                  && app.settingsDraft !== null && app.settingsDraft.unit === "imperial"
                  && byName(topLayer(), "saveButton").enabled === true && byName(topLayer(), "saveButton").opacity === 1
                  && app.settings.unit === "metric", "draft=" + JSON.stringify(app.settingsDraft))
            byName(topLayer(), "hrRow").clicked()        // heart rate on
            break
        case 22:
            check("hr switch on: rate, sex, age and weight enabled and fully visible, draft.hr true",
                  topLayer().hr === true && byName(topLayer(), "hrRow").checked === true
                  && byName(topLayer(), "modeRow").enabled === true && byName(topLayer(), "modeRow").opacity === 1
                  && byName(topLayer(), "sexRow").enabled === true && byName(topLayer(), "ageRow").enabled === true
                  && byName(topLayer(), "weightRow").enabled === true
                  && app.settingsDraft.hr === true)
            byName(topLayer(), "modeRow").clicked()      // once a minute -> continuous
            byName(topLayer(), "sexRow").clicked()       // male -> female
            byName(topLayer(), "ageRow").increment()
            byName(topLayer(), "ageRow").increment()     // 40 -> 42
            byName(topLayer(), "weightRow").decrement()  // 75 -> 74
            break
        case 23:
            check("rate, sex, age and weight changed and reported to the app",
                  topLayer().hrMode === "continuous" && byName(topLayer(), "modeValue").text === "id-settings-hr-continuous"
                  && topLayer().sex === "female" && topLayer().age === 42 && topLayer().weight === 74
                  && app.settingsDraft.hrMode === "continuous" && app.settingsDraft.sex === "female"
                  && app.settingsDraft.age === 42 && app.settingsDraft.weight === 74,
                  JSON.stringify(app.settingsDraft))
            byName(topLayer(), "hrRow").clicked()        // heart rate off again
            break
        case 24:
            check("hr off again: rate/sex/age/weight disabled and dimmed again",
                  topLayer().hr === false && byName(topLayer(), "modeRow").enabled === false
                  && byName(topLayer(), "modeRow").opacity < 0.5 && byName(topLayer(), "sexRow").enabled === false
                  && byName(topLayer(), "ageRow").enabled === false && byName(topLayer(), "weightRow").enabled === false)
            byName(topLayer(), "backButton").clicked(null)   // leave with unsaved changes
            runner.interval = 600
            break
        case 25:
            var ovl = byName(app, "settingsQuestionOverlay")
            check("leaving with unsaved changes: page gone, 'Save?' question over the statistics page",
                  stack().layers.length === 2 && topLayer() !== navPage() && app.settingsItem === null
                  && ovl !== null && ovl.visible === true && ovl.text === "id-settings-save-question"
                  && app.settingsQuestion !== "" && app.settingsDirty === true)
            checkInside(app, "save question: labels inside the round display", true)
            byName(ovl, "noButton").clicked()            // Nein: discard
            break
        case 26:
            check("'Nein': question gone, settings unchanged, nothing persisted",
                  byName(app, "settingsQuestionOverlay").visible === false && app.settingsQuestion === ""
                  && app.settingsDirty === false && app.settingsDraft === null
                  && app.settings.unit === "metric" && app.settings.hr === false && app.settings.age === 40
                  && gpxFiles.settings["settings"] === undefined)
            byName(topLayer(), "settingsButton").clicked(null)   // reopen
            break
        case 27:
            check("reopened: the defaults again, nothing dirty",
                  topLayer().unit === "metric" && topLayer().hr === false && topLayer().age === 40
                  && topLayer().dirty === false && app.settingsDirty === false
                  && byName(topLayer(), "saveButton").enabled === false)
            byName(topLayer(), "unitRow").clicked()            // ft / mi
            byName(topLayer(), "hrRow").clicked()              // on
            byName(topLayer(), "ageRow").increment()           // 41
            break
        case 28:
            check("changed: save enabled", topLayer().dirty === true && byName(topLayer(), "saveButton").enabled === true)
            byName(topLayer(), "saveButton").clicked()         // Save
            break
        case 29:
            check("'Save': settings taken over, persisted, save disabled again, not dirty",
                  app.settings.unit === "imperial" && app.settings.hr === true && app.settings.age === 41
                  && app.settings.hrMode === "perMinute" && app.settings.sex === "male" && app.settings.weight === 75
                  && typeof gpxFiles.settings["settings"] === "string"
                  && gpxFiles.settings["settings"].indexOf('"age":41') > 0
                  && topLayer().dirty === false && byName(topLayer(), "saveButton").enabled === false
                  && app.settingsDirty === false && app.settingsDraft === null,
                  gpxFiles.settings["settings"])
            byName(topLayer(), "backButton").clicked(null)     // leave without further changes
            break
        case 30:
            check("leaving without changes: no question, still on the statistics page",
                  stack().layers.length === 2 && byName(app, "settingsQuestionOverlay").visible === false
                  && app.settingsQuestion === "" && app.settings.age === 41)
            byName(topLayer(), "settingsButton").clicked(null)   // reopen: the saved values
            break
        case 31:
            check("reopened after saving: the saved values (ft / mi, hr on -> rows enabled, 41 years)",
                  topLayer().unit === "imperial" && byName(topLayer(), "unitRow").currentValue === "ft / mi"
                  && topLayer().hr === true && byName(topLayer(), "modeRow").enabled === true
                  && byName(topLayer(), "ageRowValue").text === "41 id-settings-years"
                  && topLayer().weight === 75 && topLayer().dirty === false,
                  "unit=" + topLayer().unit + " cv=" + byName(topLayer(), "unitRow").currentValue + " hr=" + topLayer().hr
                  + " modeEn=" + byName(topLayer(), "modeRow").enabled + " age=" + byName(topLayer(), "ageRowValue").text
                  + " weight=" + topLayer().weight + " dirty=" + topLayer().dirty + " draft=" + JSON.stringify(app.settingsDraft))
            // App/watch restart: loadSettings() reads the persisted string
            gpxFiles.setSetting("settings", '{"unit":"imperial","age":500,"weight":10,"hr":true,"sex":"female"}')
            app.loadSettings()
            check("restart with a stored record: values restored, numbers clamped",
                  app.settings.unit === "imperial" && app.settings.age === 100 && app.settings.weight === 20
                  && app.settings.hr === true && app.settings.sex === "female")
            gpxFiles.setSetting("settings", "garbage{")
            app.loadSettings()
            check("restart with a garbage record: defaults", app.settings.unit === "metric" && app.settings.age === 40)
            gpxFiles.setSetting("settings", "")
            app.loadSettings()
            check("restart without a record: defaults, nothing dirty",
                  app.settings.unit === "metric" && app.settings.age === 40 && app.settingsDirty === false)
            byName(topLayer(), "backButton").clicked(null)
            break
        case 32:
            check("settings closed after the reload: no question, on the statistics page",
                  stack().layers.length === 2 && byName(app, "settingsQuestionOverlay").visible === false
                  && app.settingsQuestion === "" && app.settingsDraft === null)
            byName(topLayer(), "backButton").clicked(null)   // statistics page -> navigation page
            break
        // SETTINGS-CASES-4
        case 33:
            check("back on the navigation page", stack().layers.length === 1 && topLayer() === navPage()
                  && navPage().covered === false && canvas().repaintEnabled === true
                  && app.rightIndicVisible === true)
            TestProbe.swipeLeft()           // the gesture works as well
            break
        case 34:
            check("swipe left opens the stats page too", stack().layers.length === 2
                  && topLayer() !== navPage())
            topLayer().pop()
            break
        case 35:
            navPage().pop()                 // back to the track list: the hike goes on (1.5.0)
            break
        case 36:
            check("left the nav page with the hike running: track gone, mesh animates, record kept, stop button shown",
                  app.track === null && app.flatMesh.animated === true && app.rightIndicVisible === false
                  && app.hike.ongoing === true && app.hike.name === "Test Track"
                  && typeof gpxFiles.settings["hike"] === "string"
                  && selectPage() !== null && selectPage().hikeOngoing === true
                  && byName(selectPage(), "stopButton").visible === true
                  && selectPage().question === "")
            // Tapping the hike's track in the list (2.1.0: its detail page
            // opens; "Tour starten" there continues the hike from the
            // record). The switch is locked: the direction belongs to the
            // hike (not reversed here)
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            check("2.1: tapping the hike's track opens its details (switch locked, off), nothing loaded",
                  detailPage() !== null && stack().layers.length === 1 && detailPage().reverseLocked === true
                  && byName(detailPage(), "reverseRow").enabled === false && byName(detailPage(), "reverseRow").checked === false
                  && app.navPageOpen === false && app.track === null && app.question === "",
                  "layers=" + stack().layers.length + " locked=" + (detailPage() ? detailPage().reverseLocked : "?")
                  + " enabled=" + (detailPage() ? byName(detailPage(), "reverseRow").enabled : "?")
                  + " checked=" + (detailPage() ? byName(detailPage(), "reverseRow").checked : "?") + " question=" + app.question)
            detailPage().startRequested()
            runner.interval = 1000            // the zoom Behaviour animates back to the overview
            break
        case 37:
            runner.interval = 300
            check("(re)loaded track: whole track visible, zoom back to automatic",
                  app.zoomManual === false && app.zoomFar === false
                  && Math.abs(app.viewRadius - app.overview.radius) < 0.5,
                  "r=" + app.viewRadius.toFixed(1) + " overview=" + app.overview.radius.toFixed(1))
            check("hike continued from the record (paused): statistics and last position are back",
                  app.hike.ongoing === true && app.navigating === false && app.stats.started === true
                  && Math.abs(app.stats.walkedM) < 0.01 && app.stats.elapsedMs > 15000
                  && !isFinite(app.stats.playSinceMs)
                  && app.hasFix === true && app.fixReliable === false && app.position.reliable === false,
                  "walked=" + app.stats.walkedM.toFixed(0) + " elapsed=" + Math.round(app.stats.elapsedMs / 1000))
            check("course-up app: the re-opened track starts north-up", isNaN(app.course) && isNaN(canvas().rotationDeg))
            app.startNavigation()             // Play again: the hike goes on (no new begin)
            break
        case 38:
            check("restart: idle until on track", app.offTrack.state === 0)
            check("restart: north-up until the first course of this play phase", isNaN(app.course))
            // Play after a pause: the old position stays grey ("not current")
            // until the first new fix arrives, instead of turning green again
            check("restart: old position grey until the first new fix (1.5.2)",
                  app.fixTimedOut === true && app.fixReliable === false && app.hasFix === true
                  && app.positionColor === app.posColorNoRecv && app.altitudeCurrent === false)
            TestProbe.emitFix(50.0100, 8.0000, 0)                // off track immediately
            break
        case 39:
            check("off track at start -> no alarm (never on track in this play phase)",
                  TestProbe.buzzCount === 2 && app.offTrack.state === 0 && app.stats.started === true)
            // fixes need >= 800 ms spacing: the on-track fix comes via lateFix
            lateFix.fixLat = 50.0005; lateFix.fixLon = 8.0000; lateFix.fixAcc = undefined
            lateFix.restart()
            runner.interval = 12000                 // 1.5 s after the late fix
            break
        case 40:
            check("armed again for the evidence checks", app.offTrack.state === 1,
                  "state=" + app.offTrack.state)
            TestProbe.emitFix(50.0100, 8.0000, 0, undefined, undefined, NaN)   // 1 km off, NO accuracy
            runner.interval = 1100
            break
        case 41:
            check("fix without accuracy: no alarm, dot grey, no distance",
                  TestProbe.buzzCount === 2 && app.offTrackAlert === false && app.offTrack.state === 1
                  && app.positionColor === app.posColorNoRecv && !isFinite(app.distanceToTrack),
                  "buzz=" + TestProbe.buzzCount + " dist=" + app.distanceToTrack)
            TestProbe.emitFix(50.0099, 8.0000, 0, undefined, undefined, 80)   // coarse (80 m)
            runner.interval = 1100
            break
        case 42:
            check("fix with 80 m accuracy: no alarm", TestProbe.buzzCount === 2 && app.offTrack.state === 1)
            TestProbe.emitFix(50.0005, 8.000279, 0, undefined, undefined, 40)   // 20 m EAST of the track, 40 m accuracy
            runner.interval = 1100
            break
        case 43:
            check("20 m off with 40 m accuracy: no alarm (error circle), distance shown",
                  TestProbe.buzzCount === 2 && app.offTrack.state === 1
                  && isFinite(app.distanceToTrack) && app.distanceToTrack > 15 && app.distanceToTrack < 25,
                  "dist=" + app.distanceToTrack)
            // the alarm is evaluated at most every 10 s: wait, then go clearly off
            runner.interval = 10500
            break
        case 44:
            TestProbe.emitFix(50.0005, 8.001255, 0, undefined, undefined, 8)    // ~90 m EAST, 8 m accuracy
            runner.interval = 1100
            break
        case 45:
            check("90 m off with 8 m accuracy after > 10 s: alarm", TestProbe.buzzCount === 4
                  && app.offTrackAlert === true && app.offTrack.state === 2, "buzz=" + TestProbe.buzzCount)
            // Indoor fake fix (12.12.): the engine keeps "fixing" with 2 m
            // claimed accuracy while only two satellites have any signal.
            // The shortened fix timeout of the display-off tests would flag
            // "fix lost" between these 1.1 s steps: back to the real 15 s.
            app.fixTimeoutOverrideMs = 0
            TestProbe.emitSats(12, 2)
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2)   // on the track, "2 m"
            runner.interval = 1100
            break
        case 46:
            check("indoor fake fix (2 of 12 satellites with signal): grey, no distance, no alarm, height not current",
                  TestProbe.buzzCount === 4 && app.fixReliable === false
                  && app.positionColor === app.posColorNoRecv && canvas().userColor === app.posColorNoRecv
                  && !isFinite(app.distanceToTrack) && app.evidenceWhy === "only 2 satellites with signal"
                  && app.satsUsable === 2 && findLabel(navPage(), "SAT 2/12") !== null
                  && findLabel(navPage(), "SAT 2/12").color === app.posColorNoRecv
                  && app.altitudeCurrent === false,
                  "why=" + app.evidenceWhy + " usable=" + app.satsUsable + " buzz=" + TestProbe.buzzCount)
            check("accuracy: a fake fix's 2 m are NOT shown as trusted (\"--\", grey)",
                  accuracyLabel() !== null && accuracyLabel().text === "--"
                  && accuracyLabel().color === app.posColorNoRecv && app.accuracyCurrent === false,
                  accuracyLabel() ? accuracyLabel().text : "missing")
            // Frozen picture: enough signal, but from now on nothing changes
            // (indoors the list stood still for two hours). The frozen stub
            // emits a distinct, constant signal, so "changed" is exactly now.
            // The period is shortened here.
            app.fixFrozenOverrideMs = 1500
            TestProbe.satFrozen = true
            TestProbe.emitSats(6, 4)
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2)
            runner.interval = 1100
            break
        case 47:
            check("frozen picture just appeared: evidence (on track again)",
                  app.fixReliable === true && app.evidenceWhy === "" && isFinite(app.distanceToTrack)
                  && app.positionColor === app.posColorOnTrack,
                  "why=" + app.evidenceWhy)
            check("accuracy: the trusted fix's 2 m are shown in green",
                  app.accuracyCurrent === true && findLabel(navPage(), "± 2 m") !== null
                  && findLabel(navPage(), "± 2 m").color === app.posColorOnTrack)
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2)   // identical picture replayed
            runner.interval = 1100
            break
        case 48:
            check("identical picture for 1.1 s (under the limit): still evidence",
                  app.fixReliable === true && app.evidenceWhy === "", "why=" + app.evidenceWhy)
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2)   // identical picture replayed
            runner.interval = 1100
            break
        case 49:
            check("satellite picture frozen (unchanged > 1.5 s here): no evidence",
                  app.fixReliable === false && app.evidenceWhy === "satellite picture frozen"
                  && !isFinite(app.distanceToTrack) && app.positionColor === app.posColorNoRecv,
                  "why=" + app.evidenceWhy)
            check("accuracy: back to \"--\" in grey while there is no evidence",
                  app.accuracyCurrent === false && accuracyLabel() !== null && accuracyLabel().text === "--"
                  && accuracyLabel().color === app.posColorNoRecv)
            TestProbe.satFrozen = false
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2)   // picture moves again
            runner.interval = 1100
            break
        case 50:
            check("alive picture again: evidence is back",
                  app.fixReliable === true && app.evidenceWhy === "" && isFinite(app.distanceToTrack)
                  && app.positionColor === app.posColorOnTrack
                  && accuracyLabel() !== null && accuracyLabel().text === "± 2 m"
                  && accuracyLabel().color === app.posColorOnTrack, "why=" + app.evidenceWhy)
            // Receiver course (1.4.14): the stub delivers direction/speed like
            // the real Position type (geoclue Velocity interface). The course
            // so far is 180 from the positions (1 km jump south); 90 deg is a
            // large deviation -> pending, the map stays.
            root.courseChanges = 0
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2, 90, 1.2)
            runner.interval = 900
            break
        case 51:
            check("receiver course: a large deviation is pending first (map stays)",
                  Math.abs(app.course - 180) < 0.5 && app.heading.source === "positions"
                  && root.courseChanges === 0, "course=" + app.course)
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2, 92, 1.2)
            runner.interval = 900
            break
        case 52:
            check("receiver course: confirmed by the next fix -> taken (92), source receiver, map follows",
                  Math.abs(app.course - 92) < 0.5 && app.heading.source === "receiver"
                  && root.courseChanges === 1 && canvas().rotationDeg === app.course, "course=" + app.course)
            root.courseChanges = 0
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2, 300, 0.1)
            runner.interval = 900
            break
        case 53:
            check("receiver course: a large deviation at 0.1 m/s is pending (no speed gate), map stays, no signal",
                  Math.abs(app.course - 92) < 0.01 && root.courseChanges === 0 && isFinite(app.heading.pending), "changes=" + root.courseChanges)
            TestProbe.emitFix(50.0005, 8.0000, 0, 647.8, true, 2, 92, 1.2)
            runner.interval = 900
            break
        case 54:
            check("next sample back on the course: pending dropped, identical course -> no courseChanged (no journal spam)",
                  Math.abs(app.course - 92) < 0.01 && root.courseChanges === 0 && isNaN(app.heading.pending), "changes=" + root.courseChanges)
            // Stats page guard: a border swipe that finishes twice opens the
            // page once (13.12.: layers = 2/3/4 within 150 ms on the watch)
            TestProbe.swipeLeft()
            TestProbe.swipeLeft()
            runner.interval = 900
            break
        case 55:
            check("stats page opened once although the swipe finished twice", stack().layers.length === 2)
            topLayer().pop()
            runner.interval = 600
            break
        case 56:
            check("back on the navigation page after the guard test",
                  stack().layers.length === 1 && topLayer() === navPage())
            break

        // --- the hike (1.5.0): stop button, ending with summary, continuing ---
        case 57:
            root.walkedBefore = app.stats.walkedM
            navPage().pop()                 // back to the list: the hike goes on
            runner.interval = 600
            break
        case 58:
            check("list with a running hike: stop button visible with the track name, chevron top right, list below it",
                  selectPage() !== null && selectPage().hikeOngoing === true && selectPage().hikeName === "Test Track"
                  && byName(selectPage(), "stopButton").visible === true && app.track === null
                  && byName(selectPage(), "openButton") !== null && byName(selectPage(), "openButton").visible === true
                  && typeof gpxFiles.settings["hike"] === "string")
            byName(selectPage(), "openButton").clicked(null)   // the chevron: straight back to the map (IconButton stub = MouseArea)
            runner.interval = 600
            break
        case 59:
            check("chevron on the list -> track view of the hike (paused), statistics intact",
                  navPage() !== null && app.navigating === false && app.hike.ongoing === true
                  && app.question === "" && app.stats.started === true
                  && Math.abs(app.stats.walkedM - root.walkedBefore) < 0.01,
                  "walked=" + app.stats.walkedM.toFixed(0))
            navPage().pop()
            runner.interval = 600
            break
        case 60:
            check("back on the list: stop button and chevron again",
                  navPage() === null && selectPage().hikeOngoing === true
                  && byName(selectPage(), "stopButton").visible === true
                  && byName(selectPage(), "openButton").visible === true)
            selectPage().stopRequested()    // the stop button
            break
        case 61:
            check("stop button asks before ending (modal Ja/Nein), nothing ended yet",
                  app.question !== "" && selectPage().question === app.question
                  && byName(selectPage(), "questionOverlay").visible === true
                  && byName(selectPage(), "yesButton") !== null && byName(selectPage(), "noButton") !== null
                  && byName(selectPage(), "stopButton").visible === false
                  && byName(selectPage(), "openButton").visible === false
                  && app.hike.ongoing === true && typeof gpxFiles.settings["hike"] === "string",
                  "question=" + app.question)
            checkInside(selectPage(), "question overlay: its labels inside the round display", true)
            byName(selectPage(), "noButton").clicked()       // "Nein"
            runner.interval = 600
            break
        case 62:
            check("'Nein' -> back to the track view (paused), hike and statistics intact",
                  navPage() !== null && app.navigating === false && app.hike.ongoing === true
                  && app.question === "" && app.stats.started === true
                  && Math.abs(app.stats.walkedM - root.walkedBefore) < 0.01,
                  "walked=" + app.stats.walkedM.toFixed(0))
            navPage().pop()
            runner.interval = 600
            break
        case 63:
            selectPage().stopRequested()
            break
        case 64:
            check("question up again after 'Nein' and coming back", app.question !== "")
            // Expected figures of the summary (1.8.0) from the hike record
            // (app.stats is fresh since the navigation page was left; the
            // summary is built from the record, which is paused)
            var rec64 = JSON.parse(gpxFiles.settings["hike"])
            var st64 = Stats.restore(rec64.stats)
            root.summarySpeed = Units.fmtSpeed(false, Stats.speedKmh(st64, Date.now()))
            root.summaryStats = { "startAlong": st64.startAlong, "progress": st64.progress }
            // 1.9.0: the ascent/descent really walked come from the record
            root.summaryEle = st64.started ? Stats.elevationDone(st64) : { "up": NaN, "down": NaN }
            byName(selectPage(), "yesButton").clicked()      // "Ja"
            break
        case 65:
            check("'Ja' -> summary page, hike ended, record cleared, no stop button",
                  stack().layers.length === 1 && app.navItem === null && topLayer().durationText !== undefined
                  && app.hike.ongoing === false && gpxFiles.settings["hike"] === ""
                  && selectPage().hikeOngoing === false && app.question === ""
                  && byName(selectPage(), "stopButton").visible === false)
            var sp = topLayer()
            check("summary: track name, duration and kilometres of the hike",
                  sp.trackName === "Test Track" && /^\d+:\d\d h$/.test(sp.durationText)
                  && sp.walkedText === Units.fmtKm(false, root.walkedBefore),
                  sp.durationText + " " + sp.walkedText + " (walked " + root.walkedBefore.toFixed(0) + " m)")
            // 1.8.0: six rows -- duration, km, the elevation pair, speed,
            // the heart rate pair, calories. The hike went back and forth
            // around vertex 2 (start = end on the track): the covered
            // section is empty -> 0 m / 0 m; no heart rate was measured
            // -> "--". The track was not loaded any more (ended from the
            // list): the GPX was read again for the elevation.
            var srows = rowsOf(sp)
            check("summary: six rows in the order duration, km, + Hm up|down, avg speed, avg HR|max HR, calories",
                  srows.length === 6 && srows[0].caption === "id-stat-elapsed" && srows[1].caption === "id-stat-walked"
                  && srows[2].caption === "id-stat-ascent" && srows[2].caption2 === "id-stat-descent"
                  && srows[3].caption === "id-stat-avgspeed" && srows[3].caption2 === ""
                  && srows[4].caption === "id-stat-avghr" && srows[4].caption2 === "id-stat-maxhr"
                  && srows[5].caption === "id-stat-calories", "rows=" + srows.length)
            check("summary: duration and kilometres in the rows, average speed = km / play time",
                  srows[0].valueText === sp.durationText && srows[1].valueText === sp.walkedText
                  && srows[3].valueText === root.summarySpeed && /^\d+\.\d km\/h$/.test(srows[3].valueText),
                  srows[3].valueText)
            // 1.9.0: ascent/descent really walked (the test went back and forth
            // between 630 m and 700 m several times: far more than the
            // section between start and end position, which is 0 / 0 here)
            check("summary: ascent and descent really walked from the record (back and forth counted, far more than the empty section)",
                  root.summaryStats.startAlong === root.summaryStats.progress
                  && root.summaryEle.up > 100 && root.summaryEle.down > 100
                  && srows[2].valueText === Units.fmtEle(false, root.summaryEle.up)
                  && srows[2].valueText2 === Units.fmtEle(false, root.summaryEle.down),
                  srows[2].valueText + " / " + srows[2].valueText2 + " (expected " + Units.fmtEle(false, root.summaryEle.up)
                  + " / " + Units.fmtEle(false, root.summaryEle.down) + ")")
            check("summary: without a heart rate measurement avg HR, max HR and calories are '--'",
                  srows[4].valueText === "--" && srows[4].valueText2 === "--" && srows[5].valueText === "--",
                  srows[4].valueText + " / " + srows[4].valueText2 + " / " + srows[5].valueText)
            checkSummaryPairs(sp, srows)
            checkButtonsOnTop(sp, "summary page")
            checkInside(sp, "summary page: labels inside the round display", false)
            byName(sp, "okButton").clicked()
            runner.interval = 600
            break
        case 66:
            check("'OK' -> back to the track list, no hike, no stop button",
                  stack().layers.length === 0 && navPage() === null && selectPage() !== null
                  && selectPage().hikeOngoing === false && app.track === null)
            // App start with an unfinished hike: a record lies in the settings
            gpxFiles.setSetting("hike", JSON.stringify({
                "trackPath": "/tmp/test.gpx", "trackName": "Test Track",
                "startedMs": Date.now() - 7200000, "savedAtMs": Date.now(),
                "stats": { "started": true, "progress": 100, "refProgress": 100,
                           "walkedM": 2345, "elapsedMs": 1800000 },
                "lastLat": 50.0005, "lastLon": 8.0, "lastAltMsl": 600 }))
            app.checkHikeAtStart()
            break
        case 67:
            // (qsTrId has no catalog in the host test, so the %1 of the
            // question stays unreplaced here; the record is checked instead)
            check("app start with an unfinished hike: question up with the record, list blocked",
                  app.question !== "" && app.pendingRecord !== null && app.pendingRecord.trackPath === "/tmp/test.gpx"
                  && byName(selectPage(), "questionOverlay").visible === true && app.hike.ongoing === false
                  && navPage() === null, "question=" + app.question)
            selectPage().no()                 // not continued
            break
        case 68:
            check("'Nein' at start: hike dropped, record cleared, track list free",
                  app.question === "" && app.hike.ongoing === false && gpxFiles.settings["hike"] === ""
                  && navPage() === null && selectPage().hikeOngoing === false
                  && byName(selectPage(), "questionOverlay").visible === false)
            gpxFiles.setSetting("hike", JSON.stringify({
                "trackPath": "/tmp/test.gpx", "trackName": "Test Track",
                "startedMs": Date.now() - 7200000, "savedAtMs": Date.now(),
                "stats": { "started": true, "progress": 100, "refProgress": 100,
                           "walkedM": 2345, "elapsedMs": 1800000 },
                "lastLat": 50.0005, "lastLon": 8.0, "lastAltMsl": 600 }))
            app.checkHikeAtStart()
            break
        case 69:
            selectPage().yes()                // continue the hike
            runner.interval = 600
            break
        case 70:
            check("'Ja' at start: track view with all data (statistics, last position, altitude), paused, grey",
                  navPage() !== null && app.navigating === false && app.hike.ongoing === true
                  // named like the start screen: the file name ("test" from
                  // /tmp/test.gpx), not the stored GPX <name> "Test Track"
                  && app.hike.name === "test" && app.question === ""
                  && Math.abs(app.stats.walkedM - 2345) < 0.01 && app.stats.elapsedMs === 1800000
                  && app.hasFix === true && app.position.lat === 50.0005 && app.position.lon === 8.0
                  && app.fixReliable === false && Math.abs(app.lastAltitude - 600) < 0.01
                  && isNaN(app.course) && canvas().courseUp === false
                  && findLabel(navPage(), "id-paused") !== null && findLabel(navPage(), "id-paused").visible)
            check("record of the continued hike still there", typeof gpxFiles.settings["hike"] === "string"
                  && JSON.parse(gpxFiles.settings["hike"]).trackPath === "/tmp/test.gpx")
            navPage().pop()
            runner.interval = 600
            break
        case 71:
            // Another track while a hike runs: the hike has to be ended first
            selectPage().selectRequested({ "name": "Other", "path": "/tmp/other.gpx" })
            check("another track while a hike runs -> end question, nothing loaded",
                  app.question !== "" && app.track === null && navPage() === null)
            selectPage().no()
            check("'Nein' -> stay on the list, hike untouched", app.question === "" && app.hike.ongoing === true
                  && app.track === null && typeof gpxFiles.settings["hike"] === "string")
            // Unfinished hike whose track file is gone: record dropped on "Ja"
            app.endHike()
            gpxFiles.setSetting("hike", JSON.stringify({ "trackPath": "/missing/x.gpx", "trackName": "Gone" }))
            app.checkHikeAtStart()
            check("record without numbers parses (null-safe), name from the record",
                  app.question !== "" && app.pendingRecord !== null && app.pendingRecord.trackName === "Gone"
                  && (app.pendingRecord.lastLat !== app.pendingRecord.lastLat))
            break
        case 72:
            selectPage().yes()
            break
        case 73:
            check("'Ja' with the track file gone: error toast, hike dropped, list free",
                  app.loadError !== "" && app.question === "" && app.hike.ongoing === false
                  && gpxFiles.settings["hike"] === "" && navPage() === null)
            // --- heart rate (1.7.0) ------------------------------------------
            // At this point: no hike, settings = defaults (heart rate off,
            // once a minute, 40 years -> HFmax = 208 - 0.7 x 40 = 180)
            check("hr: HFmax from the default age (40 -> 180); measurement off, sensor never started",
                  app.settings.hrMax === 180 && app.hrWanted === false && app.hrSampling === false
                  && TestProbe.hrSensor !== null && TestProbe.hrSensor.active === false
                  && HR.count(app.hrRecord) === 0 && app.hrText === "--")
            // Shortened rhythm for the test (real: a new window every
            // minute, 15 s long)
            app.hrMinuteMs = 6000
            app.hrWindowMs = 5000
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            detailPage().startRequested()      // 2.1.0: via the detail page
            runner.interval = 1000
            break
        case 74:
            check("hr: measurement off: no heart on the navigation page (the row exists, hidden)",
                  navPage() !== null && hrRow() !== null && hrRow().visible === false
                  && heartIcon() !== null && heartIcon().name === "ios-heart"
                  && heartIcon().color === navPage().hrHeartColor
                  && Qt.colorEqual(navPage().hrHeartColor, "#9a9a9a"),
                  "row=" + (hrRow() ? hrRow().visible : "missing") + " icon=" + (heartIcon() ? heartIcon().name + " " + heartIcon().color : "missing")
                  + " hrHeartColor=" + navPage().hrHeartColor + " hrVisible=" + navPage().hrVisible + " hrWanted=" + app.hrWanted)
            app.startNavigation()             // Play: the hike begins, still without heart rate
            break
        case 75:
            check("hr: Play with the measurement off: sensor stays off, no heart, record empty",
                  app.navigating === true && app.hike.ongoing === true && app.hrWanted === false
                  && app.hrSampling === false && TestProbe.hrSensor.active === false
                  && hrRow().visible === false && HR.count(app.hrRecord) === 0)
            saveHrSettings(true, "perMinute", 40)     // switched on during the hike
            break
        case 76:
            check("hr: switched on during the hike (once a minute): the window opens at once, sensor on",
                  app.hrWanted === true && app.hrContinuous === false && app.hrWindow === true
                  && app.hrSampling === true && TestProbe.hrSensor.active === true)
            check("hr: heart row shown: '--' in grey until the first reading",
                  hrRow().visible === true && hrLabel().text === "--" && hrLabel().color === app.hrColorGrey
                  && app.hrText === "--" && app.hrColor === app.hrColorGrey)
            check("hr: the heart is red exactly while the sensor measures (r3: only then; the sensor is on for the window)",
                  Qt.colorEqual(app.hrHeartColor, "#ff5a4f") && Qt.colorEqual(heartIcon().color, "#ff5a4f")
                  && Qt.colorEqual(app.hrColorRed, "#ff5a4f"),
                  "heart=" + heartIcon().color + " app=" + app.hrHeartColor)
            check("hr: sizes since 1.8.0: heart l(7.5) = 18 px, value l(7) = 16.8 px (r3: 15.6 both; one step bigger as requested)",
                  Math.abs(heartIcon().width - 18) < 0.6 && Math.abs(heartIcon().height - heartIcon().width) < 0.01
                  && Math.abs(hrLabel().font.pixelSize - 16.8) < 0.6,
                  "heart=" + heartIcon().width + " font=" + hrLabel().font.pixelSize)
            var dLbl = byName(navPage(), "distanceLabel")
            check("hr: layout: heart left of the value, vertically centred, row above the distance label, right-aligned with it",
                  heartIcon().x >= 0 && heartIcon().x + heartIcon().width <= hrLabel().x
                  && Math.abs((heartIcon().y + heartIcon().height / 2) - (hrLabel().y + hrLabel().height / 2)) <= 1
                  && hrRow().y >= 0 && hrRow().y + hrRow().height <= dLbl.y
                  && Math.abs(hrRow().anchors.rightMargin - dLbl.anchors.rightMargin) < 0.01,
                  "heart x=" + heartIcon().x.toFixed(1) + " w=" + heartIcon().width + " label.x=" + hrLabel().x.toFixed(1)
                  + " row.y=" + hrRow().y.toFixed(1) + " h=" + hrRow().height.toFixed(1) + " dist.y=" + dLbl.y.toFixed(1))
            checkInside(navPage(), "navigation page with the heart rate: labels inside the round display", true)
            root.hrRef = HR.create()       // fed exactly like the app's record from here on
            // The minute raster (6 s here) must not open the next window
            // between the reading (next step) and the check 300 ms later --
            // otherwise "sensor off" would fail by chance (23.12.2026)
            var toBoundary76 = 6000 - (Date.now() % 6000)
            runner.interval = toBoundary76 < 1500 ? toBoundary76 + 400 : 300
            break
        case 77:
            if (root.hrPhase === 0) {
                root.hrPhase = 1
                check("hr: the reading is delivered (the sensor is on for the window)", emitHrOnce(124))   // 124 / 180 = 68.9 % -> green
                check("hr: reading 124 (69 % of HFmax 180): shown without unit, green; stored as the minute's value",
                      hrLabel().text === "124" && hrLabel().color === app.hrColorGreen && app.hrBpm === 124
                      && app.hrFresh === true && HR.count(app.hrRecord) === 1
                      && app.hrRecord.samples[0].bpm === 124 && app.hrRecord.mode === "perMinute")
                check("hr: once a minute: the window closes with the reading",
                      app.hrWindow === false && app.hrSampling === false && hrLabel().text === "124")
                check("hr: ... and the heart turns grey: nothing is measured between the windows (the fresh value keeps its colour)",
                      Qt.colorEqual(app.hrHeartColor, "#9a9a9a") && Qt.colorEqual(heartIcon().color, "#9a9a9a")
                      && hrLabel().color === app.hrColorGreen,
                      "heart=" + heartIcon().color + " value=" + hrLabel().color)
                runner.interval = 300       // the stub follows in the next step
                step = 77                   // second visit: sensor off, nothing delivered
                break
            }
            check("hr: ... the sensor is off until the next minute -- no reading reaches the app; the heart stays grey",
                  TestProbe.hrSensor.active === false && TestProbe.emitHr(120) === false
                  && app.hrBpm === 124 && HR.count(app.hrRecord) === 1
                  && Qt.colorEqual(heartIcon().color, "#9a9a9a") && hrLabel().text === "124"
                  && hrLabel().color === app.hrColorGreen)
            // The minute raster (6 s here) opens the next window by itself
            runner.interval = 3000
            break
        case 78:
            if (!app.hrWindow) {               // poll until the raster opens the window
                step = 78
                runner.interval = 200
                break
            }
            check("hr: the next minute opens a new window by itself (sensor on, heart red again); the value stays shown",
                  app.hrWindow === true && app.hrSampling === true && TestProbe.hrSensor.active === true
                  && Qt.colorEqual(heartIcon().color, "#ff5a4f")
                  && hrLabel().text === "124" && hrLabel().color === app.hrColorGreen)
            // Not worn: the sensor reports no value. The window gets no
            // reading and must close by its timeout (5 s here).
            check("hr: a reading without value is delivered but ignored",
                  TestProbe.emitHr(0) === true && app.hrBpm === 124 && HR.count(app.hrRecord) === 1)
            runner.interval = 200
            break
        case 79:
            if (app.hrWindow) {                // poll until the window timed out
                step = 79
                runner.interval = 200
                break
            }
            check("hr: a window without a value closes after its time: sensor off, the minute is skipped, value kept, heart grey",
                  app.hrSampling === false && TestProbe.hrSensor.active === false
                  && HR.count(app.hrRecord) === 1 && hrLabel().text === "124"
                  && Qt.colorEqual(heartIcon().color, "#9a9a9a") && hrLabel().color === app.hrColorGreen)
            runner.interval = 300
            break
        case 80:
            saveHrSettings(true, "continuous", 40)      // rate switched during the hike
            check("hr: switched to continuous during the hike: sensor on for the whole play phase, no window",
                  app.hrContinuous === true && app.hrSampling === true && app.hrWindow === false
                  && app.hrRecord.mode === "continuous")
            // root.hrRef stays; the rate switch is fed like the app does it
            HR.setMode(root.hrRef, "continuous")
            break
        case 81:
            check("hr: continuous: the sensor runs (stub follows hrSampling); every reading updates the display at once",
                  TestProbe.hrSensor.active === true && emitHr(104) && hrLabel().text === "104"
                  && hrLabel().color === app.hrColorBlue && app.hrBpm === 104 && app.hrRecord.acc !== null
                  && Qt.colorEqual(heartIcon().color, "#ff5a4f"),      // red the whole play phase
                  hrLabel().text + " " + hrLabel().color)     // 104 / 180 = 57.8 % -> 58 %: blue
            emitHr(124)                     // 68.9 % -> 69 %: green
            break
        case 82:
            check("hr: continuous: 124 bpm (69 %) green", hrLabel().text === "124" && hrLabel().color === app.hrColorGreen)
            emitHr(142)                     // 78.9 % -> 79 %: yellow
            break
        case 83:
            check("hr: continuous: 142 bpm (79 %) yellow", hrLabel().text === "142" && hrLabel().color === app.hrColorYellow)
            emitHr(160)                     // 88.9 % -> 89 %: red
            break
        case 84:
            check("hr: continuous: 160 bpm (89 %) red", hrLabel().text === "160" && hrLabel().color === app.hrColorRed)
            emitHr(103)                     // 57.2 % -> 57 %: below the zones, grey
            break
        case 85:
            check("hr: continuous: 103 bpm (57 %) grey again (below all zones)",
                  hrLabel().text === "103" && hrLabel().color === app.hrColorGrey)
            // The zones follow HFmax: 70 years -> 159; 103 bpm = 64.8 % -> blue
            saveHrSettings(true, "continuous", 70)
            check("hr: the zones follow the age in the settings (70 years -> HFmax 159: 103 bpm = 65 % blue)",
                  app.settings.hrMax === 159 && hrLabel().text === "103" && hrLabel().color === app.hrColorBlue)
            saveHrSettings(true, "continuous", 40)
            check("hr: ... and back (40 -> 180: grey)", app.settings.hrMax === 180 && hrLabel().color === app.hrColorGrey)
            emitHr(124)                     // green while the reading is current
            break
        case 86:
            check("hr: 124 bpm, current: green", hrLabel().text === "124" && hrLabel().color === app.hrColorGreen)
            app.hrBpmMs -= 20000             // the last reading is 20 s old now
            app.hrTick = Date.now()
            check("hr: no reading for 15 s (continuous): the last value stays, grey",
                  app.hrFresh === false && hrLabel().text === "124" && hrLabel().color === app.hrColorGrey)
            app.hrBpmMs = Date.now()         // current again
            app.hrTick = Date.now()
            check("hr: a current reading again: zone colour back",
                  app.hrFresh === true && hrLabel().color === app.hrColorGreen)
            // Pause: the partial minute is stored, the sensor goes off, the
            // heart disappears (not active while paused, like the SAT label)
            app.pauseNavigation()
            HR.flush(root.hrRef)
            check("hr: pause: measurement off, heart grey, the last value stays in grey (like the altitude in Pause); the partial minute stored (record identical to the reference)",
                  app.hrSampling === false && hrRow().visible === true
                  && Qt.colorEqual(app.hrHeartColor, "#9a9a9a") && Qt.colorEqual(heartIcon().color, "#9a9a9a")
                  && hrLabel().text === "124" && hrLabel().color === app.hrColorGrey && HR.count(app.hrRecord) >= 1
                  && HR.count(app.hrRecord) === HR.count(root.hrRef)
                  && JSON.stringify(app.hrRecord.samples) === JSON.stringify(JSON.parse(JSON.stringify(root.hrRef.samples))),
                  JSON.stringify(app.hrRecord.samples))
            break
        case 87:
            check("hr: paused: the sensor is off (the stub follows)",
                  app.navigating === false && TestProbe.hrSensor.active === false)
            app.startNavigation()           // Play again
            check("hr: Play again: '--' until the first new reading (a value from before the pause is not current), heart red again",
                  app.hrSampling === true && hrRow().visible === true && hrLabel().text === "--"
                  && hrLabel().color === app.hrColorGrey && Qt.colorEqual(heartIcon().color, "#ff5a4f"))
            break
        case 88:
            check("hr: Play again: the sensor is on", TestProbe.hrSensor.active === true && emitHr(150))
            break
        case 89:
            check("hr: new reading after Play: 150 bpm (83 %) yellow",
                  hrLabel().text === "150" && hrLabel().color === app.hrColorYellow)
            app.persistHike()
            var hrec = JSON.parse(gpxFiles.settings["hike"])
            check("hr: the hike record carries the heart rate course (JSON: mode, one value per minute)",
                  hrec.hr.mode === "continuous" && hrec.hr.samples.length === HR.count(app.hrRecord)
                  && hrec.hr.samples.length >= 1 && hrec.hr.samples[hrec.hr.samples.length - 1].bpm === HR.latest(app.hrRecord),
                  gpxFiles.settings["hike"])
            navPage().pop()                  // leave: the hike goes on
            break
        case 90:
            check("hr: back on the list with the hike running: sensor off",
                  selectPage() !== null && navPage() === null && app.hrSampling === false
                  && TestProbe.hrSensor.active === false && app.hrBpm === 0)      // the last value belonged to the page visit
            root.hrCountBefore = HR.count(app.hrRecord)
            app.hrRecord = HR.create()       // as after an app restart: only the record is left
            byName(selectPage(), "openButton").clicked(null)     // the chevron: back to the map (paused)
            break
        case 91:
            check("hr: hike continued from the record: the heart rate course is back, nothing measured while paused -- the row is shown grey with '--'",
                  navPage() !== null && app.hike.ongoing === true && app.navigating === false
                  && HR.count(app.hrRecord) === root.hrCountBefore && root.hrCountBefore >= 1
                  && app.hrRecord.mode === "continuous" && app.hrSampling === false
                  && TestProbe.hrSensor.active === false && hrRow().visible === true && hrLabel().text === "--"
                  && hrLabel().color === app.hrColorGrey && Qt.colorEqual(heartIcon().color, "#9a9a9a"))
            app.startNavigation()           // Play: continuous again
            break
        case 92:
            check("hr: Play after continuing: the sensor runs", TestProbe.hrSensor.active === true)
            saveHrSettings(false, "continuous", 40)     // switched off during navigation
            check("hr: switched off during navigation: measurement stops at once, heart gone, record kept",
                  app.hrWanted === false && app.hrSampling === false && hrRow().visible === false
                  && HR.count(app.hrRecord) === root.hrCountBefore)
            saveHrSettings(true, "perMinute", 40)       // on again, once a minute
            check("hr: switched on again: the measurement restarts at once (window open, '--' until a reading, heart red)",
                  app.hrWanted === true && app.hrWindow === true && app.hrSampling === true
                  && hrRow().visible === true && hrLabel().text === "--"
                  && Qt.colorEqual(heartIcon().color, "#ff5a4f"))
            break
        case 93:
            check("hr: ... and the sensor is on for the window", TestProbe.hrSensor.active === true)
            app.pauseNavigation()
            navPage().pop()
            break
        case 94:
            check("hr: leaving the page paused: sensor off", navPage() === null && app.hrSampling === false
                  && TestProbe.hrSensor.active === false)
            selectPage().stopRequested()    // end the hike
            break
        case 95:
            check("hr: the end question is up (as with every hike)", app.question !== "" && app.hike.ongoing === true)
            // Expected figures of the summary (1.8.0) from the heart rate
            // course of the hike: weighted average, maximum, calories
            // (Keytel, male 40 years 75 kg from the settings)
            root.summaryHr = { "avg": "" + Math.round(HR.avgWeighted(app.hrRecord)),
                               "max": "" + HR.max(app.hrRecord),
                               "kcal": Math.round(HR.kcal(app.hrRecord, app.settings.sex, app.settings.weight, app.settings.age)) + " kcal",
                               "count": HR.count(app.hrRecord) }
            byName(selectPage(), "yesButton").clicked()      // "Ja": end, summary
            break
        case 96:
            check("hr: hike ended: record cleared, heart rate course dropped, no sensor",
                  app.hike.ongoing === false && HR.count(app.hrRecord) === 0 && app.hrSampling === false
                  && TestProbe.hrSensor.active === false && gpxFiles.settings["hike"] === "")
            // The summary shows the heart rate figures and the calories of
            // the hike (statistics never started in this hike: no on-track
            // fix -> 0.0 km, speed and elevation "--", the duration counts
            // from the first Play)
            var sp96 = topLayer()
            var rows96 = rowsOf(sp96)
            // The test runs within one wall-clock minute: the readings of
            // the play phases were merged into ONE minute of the record
            // (129 bpm, weighted with the partial minutes), so one value
            check("summary: the heart rate course of the hike -> average (weighted), maximum and calories (Keytel)",
                  sp96.durationText !== undefined && rows96.length === 6 && root.summaryHr.count >= 1
                  && rows96[4].valueText === root.summaryHr.avg && rows96[4].valueText2 === root.summaryHr.max
                  && rows96[5].valueText === root.summaryHr.kcal && /^\d+ kcal$/.test(rows96[5].valueText)
                  && rows96[2].valueText === "--" && rows96[2].valueText2 === "--"
                  && rows96[1].valueText === "0.0 km" && rows96[3].valueText === "--"
                  && /^\d+:\d\d h$/.test(rows96[0].valueText),
                  "avg=" + (rows96.length === 6 ? rows96[4].valueText : "?") + " max=" + (rows96.length === 6 ? rows96[4].valueText2 : "?")
                  + " kcal=" + (rows96.length === 6 ? rows96[5].valueText : "?") + " | expected "
                  + root.summaryHr.avg + " " + root.summaryHr.max + " " + root.summaryHr.kcal
                  + " (" + root.summaryHr.count + " minutes)")
            checkSummaryPairs(sp96, rows96)
            checkButtonsOnTop(sp96, "summary page with heart rate")
            checkInside(sp96, "summary page with heart rate: labels inside the round display", false)
            // --- 1.9.0: distance really walked, turn alert, imperial units --
            // A new hike on the test track, which has two marked turns: the
            // end of segment 1 (111.2 m along: ~162 deg right into the
            // connector) and the start of segment 2 (228 m: ~72 deg left).
            // Walking north along segment 1 in plausible steps (3 m, later
            // 6 m per fix, accuracy 3 m -> an 8 m step counts) counts the
            // way; the junction at 111 m alerts 5 m before it.
            byName(sp96, "okButton").clicked()        // the summary goes (list free)
            check("summary dismissed: back on the track list", stack().layers.length === 0 && navPage() === null)
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            detailPage().startRequested()      // 2.1.0: via the detail page
            runner.interval = 1000
            break
        case 97:
            check("turn: the test track's turn points (end of segment 1 -> connector: ~162 deg right; connector -> segment 2: ~72 deg left), computed once on loading",
                  app.turnAlert.turns.length === 2 && Math.abs(app.turnAlert.turns[0].along - 111.2) < 0.2
                  && Math.abs(app.turnAlert.turns[1].along - 228.0) < 0.5 && app.turnAlert.turns[0].angle > 120
                  && app.turnAlert.turns[1].angle > 60 && app.turnAlert.turns[0].dir === 1 && app.turnAlert.turns[1].dir === -1
                  && app.turnAlert.turns[0].armed === true,
                  JSON.stringify(app.turnAlert.turns))
            app.startNavigation()
            TestProbe.emitSats(6, 4)
            walkTo(55.6)                 // vertex 2: statistics start, the first fix anchors
            break
        case 98:
            check("walk: statistics started at vertex 2 (630 m), nothing walked yet",
                  app.stats.started === true && Math.abs(app.stats.walkedM) < 0.01 && Math.abs(app.trackAlong - 55.6) < 0.5
                  && app.stats.eleUp === 0 && app.stats.eleDown === 0, "walked=" + app.stats.walkedM.toFixed(2))
            walkTo(58.6)                 // 3 m
            break
        case 99:
            check("walk: 3 m are under the 8 m step -- nothing counted", Math.abs(app.stats.walkedM) < 0.01)
            walkTo(61.6)                 // 6 m from the anchor
            break
        case 100:
            check("walk: 6 m still under the step", Math.abs(app.stats.walkedM) < 0.01)
            walkTo(64.6)                 // 9 m from the anchor in 3 s
            break
        case 101:
            check("walk: 9 m from the last counted point at 3 m/s count (9 m walked)",
                  Math.abs(app.stats.walkedM - 9) < 0.05, "walked=" + app.stats.walkedM.toFixed(2))
            walkTo(67.6)                 // 3 m from the new anchor
            break
        case 102:
            check("walk: the anchor moved with the counted step (3 m count nothing)", Math.abs(app.stats.walkedM - 9) < 0.05)
            walkTo(70.6)                 // 6 m
            break
        case 103:
            check("walk: 6 m count nothing", Math.abs(app.stats.walkedM - 9) < 0.05)
            walkTo(73.6)                 // 9 m
            break
        case 104:
            check("walk: 18 m walked after the second counted step", Math.abs(app.stats.walkedM - 18) < 0.05, "walked=" + app.stats.walkedM.toFixed(2))
            walkTo(79.6)                 // 6 m steps now
            break
        case 105:
            check("walk: 6 m count nothing (18 m)", Math.abs(app.stats.walkedM - 18) < 0.05)
            walkTo(85.6)                 // 12 m from the anchor in 2 s = 6 m/s
            break
        case 106:
            check("walk: 12 m in 2 s (6 m/s) count -- 30 m walked", Math.abs(app.stats.walkedM - 30) < 0.05, "walked=" + app.stats.walkedM.toFixed(2))
            walkTo(91.6)
            break
        case 107:
            check("walk: 6 m count nothing (30 m)", Math.abs(app.stats.walkedM - 30) < 0.05)
            walkTo(97.6)
            break
        case 108:
            check("walk: 42 m walked", Math.abs(app.stats.walkedM - 42) < 0.05, "walked=" + app.stats.walkedM.toFixed(2))
            root.buzzBefore = TestProbe.buzzCount
            walkTo(97.6)                // 13.6 m before the junction
            break
        case 109:
            check("turn alert: 13.6 m before the junction nothing (further than 12 m ahead, 2.2.0)",
                  TestProbe.buzzCount === root.buzzBefore && app.turnAlert.turns[0].armed === true)
            checkTurnRow("next turn: 13.6 m before the junction: sharpRight + \"14 m\" (whole metres under 100 m)",
                         true, "14 m", "sharpRight", 135)
            walkTo(103.6)                // 7.6 m before it
            break
        case 110:
            check("turn alert: 7.6 m before the junction -> ONE short vibration (inside the 12 m window since 2.2.0), the turn point disarmed",
                  TestProbe.buzzCount === root.buzzBefore + 1 && app.turnAlert.turns[0].armed === false,
                  "buzz=" + TestProbe.buzzCount + " before=" + root.buzzBefore)
            check("walk: 6 m from the anchor -- under the 8 m step, nothing counted (42 m)",
                  Math.abs(app.stats.walkedM - 42) < 0.05, "walked=" + app.stats.walkedM.toFixed(2))
            checkTurnRow("next turn: 7.6 m before: \"8 m\"; the display does not depend on the point being armed",
                         true, "8 m", "sharpRight", 135)
            walkTo(106.6)                // 9 m from the anchor: creeping towards the junction
            break
        case 111:
            check("turn alert: no second vibration at the same junction (creeping on)",
                  TestProbe.buzzCount === root.buzzBefore + 1)
            check("walk: 51 m walked (9 m step)", Math.abs(app.stats.walkedM - 51) < 0.05, "walked=" + app.stats.walkedM.toFixed(2))
            checkTurnRow("next turn: 4.6 m before: \"5 m\"", true, "5 m", "sharpRight", 135)
            // Units (1.9.0): switched to feet / miles during the navigation
            app.settingsDraft = { "unit": "imperial", "hr": false, "hrMode": "perMinute", "sex": "male", "age": 40, "weight": 75 }
            app.saveSettings()
            check("units: imperial -> the map's labels follow at once: altitude, accuracy, distance and scale in feet",
                  app.imperial === true && findLabel(navPage(), "1969 ft") !== null
                  && findLabel(navPage(), "± 10 ft") !== null && byName(navPage(), "distanceLabel").text === "0 ft"
                  && byName(navPage(), "scaleLabel") !== null && / ft$/.test(byName(navPage(), "scaleLabel").text)
                  && findLabel(navPage(), "600 m") === null,
                  "alt=" + (findLabel(navPage(), "1969 ft") !== null) + " scale=" + (byName(navPage(), "scaleLabel") ? byName(navPage(), "scaleLabel").text : "missing"))
            checkTurnRow("next turn: imperial units -> \"15 ft\" (4.6 m), same symbol", true, "15 ft", "sharpRight", 135)
            check("units: zoom levels 150 ft / 1500 ft (45.7 m / 457.2 m) instead of 50 m / 500 m",
                  Math.abs(app.minViewRadius - 45.72) < 1e-6 && Math.abs(app.zoomNearRadius - 45.72) < 1e-6
                  && Math.abs(app.zoomFarRadius - 457.2) < 1e-6)
            app.toggleZoom()             // zoomed out: 1500 ft (animated)
            break
        case 112:
            check("units: zoom toggle -> 1500 ft, the scale label shows it",
                  Math.abs(app.viewRadius - 457.2) < 0.5 && findLabel(navPage(), "1500 ft") !== null,
                  "r=" + app.viewRadius + " scale=" + (byName(navPage(), "scaleLabel") ? byName(navPage(), "scaleLabel").text : "missing"))
            walkTo(108.6)                // 2.6 m before the junction: creeping on
            TestProbe.swipeLeft()
            break
        case 113:
            var rowsU = rowsOf(topLayer())
            check("units: statistics page in feet / miles: walked 167 ft (51 m), to go in ft, + Hm in ft, speed in mph, altitude in ft",
                  stack().layers.length === 2 && rowsU.length === 7
                  && rowsU[1].valueText === "167 ft"
                  && rowsU[2].valueText === Units.fmtKm(true, Stats.remaining(app.stats, app.trackLengths.total))
                  && / ft$/.test(rowsU[2].valueText)
                  && rowsU[3].valueText === app.elevUpText && / ft$/.test(rowsU[3].valueText)
                  && rowsU[4].valueText === app.elevDownText && / ft$/.test(rowsU[4].valueText)
                  // the page's value comes from its last second tick (app.statsTick)
                  && rowsU[5].valueText === Units.fmtSpeed(true, Stats.speedKmh(app.stats, app.statsTick)) && / mph$/.test(rowsU[5].valueText)
                  && findLabel(topLayer(), "1969 ft") !== null,
                  rowsU.length === 7 ? rowsU.map(function(r) { return r.valueText }).join(" | ") : "rows")
            check("turn alert: creeping on to 2.6 m before the junction -> still no second vibration",
                  TestProbe.buzzCount === root.buzzBefore + 1, "buzz=" + TestProbe.buzzCount)
            checkTurnRow("next turn: 2.6 m before, imperial: \"9 ft\"", true, "9 ft", "sharpRight", 135)
            topLayer().pop()
            app.settingsDraft = { "unit": "metric", "hr": false, "hrMode": "perMinute", "sex": "male", "age": 40, "weight": 75 }
            app.saveSettings()
            break
        case 114:
            check("units: back to metric -> metres again (altitude, accuracy, distance, scale)",
                  app.imperial === false && findLabel(navPage(), "600 m") !== null
                  && findLabel(navPage(), "± 3 m") !== null && byName(navPage(), "distanceLabel").text === "0 m"
                  && byName(navPage(), "scaleLabel") !== null && / m$/.test(byName(navPage(), "scaleLabel").text)
                  && Math.abs(app.zoomFarRadius - 500) < 1e-6,
                  "scale=" + (byName(navPage(), "scaleLabel") ? byName(navPage(), "scaleLabel").text : "missing"))
            checkTurnRow("next turn: back to metric -> \"3 m\"", true, "3 m", "sharpRight", 135)
            app.pauseNavigation()
            navPage().pop()                 // back on the list: the hike goes on (paused)
            break
        // --- 2.0.0: reverse, delete, recording, fitbase ----------------------
        case 115:
            check("2.0: back on the list with the hike ongoing (stop button, chevron)",
                  navPage() === null && selectPage().hikeOngoing === true
                  && byName(selectPage(), "stopButton").visible === true && app.navigating === false)
            selectPage().stopRequested()    // end the hike of the 1.9.0 walk
            break
        case 116:
            check("2.0: the end question of the hike", app.question !== "" && app.questionKind === app.questionEnd)
            byName(selectPage(), "yesButton").clicked()
            break
        case 117:
            var sp117 = topLayer()
            check("2.0: summary of the hike (title 'Hike finished'), no workout without fitbase",
                  sp117.durationText !== undefined && sp117.titleText === "id-hike-summary"
                  && app.fitbaseOn === false && fitbase.workouts.length === 0 && app.hike.ongoing === false)
            byName(sp117, "okButton").clicked()
            break
        case 118:
            var bad118 = []
            var del118 = collect(selectPage(), function(o) { return o.objectName === "deleteButton" })
            if (stack().layers.length !== 0) bad118.push("layers " + stack().layers.length)
            if (selectPage().ongoing !== false) bad118.push("ongoing")
            if (byName(selectPage(), "titleBar") === null) bad118.push("no titleBar")
            if (byName(selectPage(), "brandLabel").text !== "GPXHike") bad118.push("brand " + byName(selectPage(), "brandLabel").text)
            if (byName(selectPage(), "brandIcon").name !== "ios-navigate-outline") bad118.push("brand icon " + byName(selectPage(), "brandIcon").name)
            if (byName(selectPage(), "titleLabel").text !== "id-title-select") bad118.push("title " + byName(selectPage(), "titleLabel").text)
            // 2.1.0: reverse switch and trash live on the detail page
            if (byName(selectPage(), "reverseRow") !== null) bad118.push("reverseRow still on the list")
            if (byName(selectPage(), "recordRow") === null) bad118.push("no recordRow")
            else if (byName(selectPage(), "recordRow").title !== "id-record-track" || byName(selectPage(), "recordRow").iconName !== "ios-recording")
                bad118.push("record row " + byName(selectPage(), "recordRow").title + " " + byName(selectPage(), "recordRow").iconName)
            if (del118.length !== 0) bad118.push("delete buttons on the list " + del118.length)
            if (byName(selectPage(), "recordButton").visible !== false) bad118.push("recordButton visible")
            if (app.reverseTracks !== false) bad118.push("app.reverseTracks " + app.reverseTracks + " " + app.reverseTrackPath)
            if (app.detailItem !== null || app.detailFile !== null) bad118.push("details open")
            check("2.1: list free: title bar with logo and 'GPXHike', 'Track selection', record row; reverse switch and trash are on the detail page now (none on the list)",
                  bad118.length === 0, bad118.join("; "))
            checkInside(selectPage(), "track list: labels inside the round display (title bar, rows)", false)
            checkButtonsOnTop(selectPage(), "track list")
            // The file for the total length is parsed once the page has slid
            // in (300 ms on the watch); the test steps take 300 ms
            app.detailParseDelayMs = 50
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 119:
            var dp119 = detailPage()
            var bad119 = []
            if (dp119 === null) bad119.push("no detail page")
            else {
                if (stack().layers.length !== 1 || topLayer() !== dp119 || app.detailItem !== dp119) bad119.push("layers " + stack().layers.length)
                if (dp119.trackFile === null || dp119.trackFile.path !== "/tmp/test.gpx") bad119.push("trackFile " + dp119.trackFile)
                if (byName(dp119, "nameLabel").text !== "Test Track") bad119.push("name " + byName(dp119, "nameLabel").text)
                if (byName(dp119, "distanceCaption").text !== "id-detail-distance") bad119.push("caption " + byName(dp119, "distanceCaption").text)
                if (byName(dp119, "distanceLabel").text !== "0.3 km" || !(app.detailDistanceM > 262 && app.detailDistanceM < 266))
                    bad119.push("distance " + byName(dp119, "distanceLabel").text + " " + app.detailDistanceM)
                if (byName(dp119, "reverseRow").checked !== false || byName(dp119, "reverseRow").enabled !== true
                        || byName(dp119, "reverseRow").text !== "id-reverse") bad119.push("reverse row")
                if (byName(dp119, "startButton").text !== "id-start-tour") bad119.push("start " + byName(dp119, "startButton").text)
                if (byName(dp119, "backButton").iconName !== "ios-arrow-back" || byName(dp119, "deleteButton").iconName !== "ios-trash-outline")
                    bad119.push("arrow / trash")
                if (byName(dp119, "questionOverlay").visible !== false || byName(dp119, "errorToast").visible !== false) bad119.push("overlay visible")
            }
            if (app.track !== null || app.navPageOpen !== false || selectPage().ongoing !== false) bad119.push("track loaded")
            check("2.1: a tap on a track opens its detail page (one layer, nothing loaded): file name, 'Total distance' 0.3 km (whole test track), reverse switch off, 'Tour starten', arrow and trash",
                  bad119.length === 0, bad119.join("; "))
            checkInside(dp119, "detail page: labels inside the round display", false)
            checkDetailLayout(dp119)
            checkButtonsOnTop(dp119, "detail page")
            byName(dp119, "reverseRow").clicked()      // reverse on: for THIS track
            break
        case 120:
            check("2.1: reverse on the detail page: app and page agree (the flag is valid for this track)",
                  app.reverseTracks === true && app.reverseTrackPath === "/tmp/test.gpx" && detailPage().reverse === true
                  && byName(detailPage(), "reverseRow").checked === true)
            detailPage().startRequested()
            break
        case 121:
            var cv121 = canvas()
            check("reverse: 'Tour starten' loads the track the other way round -- start = old goal, goal = old start, same length; the detail page made room (navigation page at depth 1)",
                  app.track !== null && app.track.reversed === true
                  && cv121.trackStart && cv121.trackStart.lon === 8.0010 && cv121.trackStart.lat === 50.0
                  && cv121.trackGoal && cv121.trackGoal.lon === 8.0 && cv121.trackGoal.lat === 50.0
                  && app.trackLengths.total > 262 && app.trackLengths.total < 266
                  && app.trackElev[0].ele === 620 && app.trackElev[1].ele === 650 && app.trackElev[4].ele === 600
                  && app.track.pointCount === 5
                  && stack().layers.length === 1 && navPage() === topLayer() && app.detailItem === null && app.detailFile === null)
            app.startNavigation()
            break
        case 122:
            check("reverse: the hike carries the flag (record and state)",
                  app.hike.ongoing === true && app.hike.reverse === true
                  && JSON.parse(gpxFiles.settings["hike"]).reverse === true && detailPage() === null)
            app.pauseNavigation()
            navPage().pop()
            break
        case 123:
            check("reverse: back on the list, hike ongoing (reversed), no detail page in between",
                  navPage() === null && selectPage().hikeOngoing === true && app.track === null && stack().layers.length === 0)
            selectPage().openRequested()      // the chevron: continue the hike
            break
        case 124:
            var cv124 = canvas()
            check("reverse: continuing the hike keeps the direction (reopened reversed, the switch is irrelevant now)",
                  navPage() !== null && app.track.reversed === true && cv124.trackStart.lon === 8.0010
                  && app.hike.reverse === true && app.navigating === false && stack().layers.length === 1)
            navPage().pop()
            selectPage().stopRequested()
            break
        case 125:
            check("2.0: the end question again (reversed hike)", app.questionKind === app.questionEnd)
            byName(selectPage(), "yesButton").clicked()
            break
        case 126:
            check("2.0: summary of the reversed hike", topLayer().durationText !== undefined && app.hike.ongoing === false)
            byName(topLayer(), "okButton").clicked()
            // The details of the same track again: the switch is remembered
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 127:
            check("2.1: reopening the details of the same track keeps its reverse switch (per track, for the session)",
                  detailPage() !== null && app.reverseTracks === true && byName(detailPage(), "reverseRow").checked === true)
            byName(detailPage(), "reverseRow").clicked()      // reverse off again
            check("reverse: switched off", app.reverseTracks === false && byName(detailPage(), "reverseRow").checked === false)
            detailPage().startRequested()
            break
        case 128:
            var cv128 = canvas()
            check("reverse: off -> the track in track order again (start = first point)",
                  app.track.reversed === false && cv128.trackStart.lon === 8.0 && cv128.trackGoal.lon === 8.0010
                  && app.trackElev[0].ele === 600 && stack().layers.length === 1 && navPage() === topLayer())
            navPage().pop()                 // no Play: nothing kept
            break
        case 129:
            check("2.0: list free after leaving without Play (no hike, no detail page)",
                  navPage() === null && selectPage().ongoing === false && app.hike.ongoing === false
                  && detailPage() === null && app.detailItem === null && stack().layers.length === 0)
            // Delete from the detail page: the question names the track, "Nein" keeps it
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 130:
            var dp130 = detailPage()
            check("2.1: details open for the delete question", dp130 !== null && stack().layers.length === 1)
            byName(dp130, "deleteButton").clicked(null)
            check("delete: the question is up over the DETAIL page with the track",
                  app.question !== "" && app.questionKind === app.questionDelete && app.pendingDelete !== null
                  && app.pendingDelete.path === "/tmp/test.gpx" && app.pendingDelete.name === "Test Track"
                  && byName(dp130, "questionOverlay").visible === true && byName(selectPage(), "questionOverlay").visible === true
                  && app.deleteQuestions === 1 && app.detailItem === dp130)
            detailPage().no()
            check("delete: 'Nein' keeps the track AND the page (question gone, nothing deleted)",
                  app.question === "" && app.pendingDelete === null && detailPage() === dp130
                  && stack().layers.length === 1 && gpxFiles.deleted.length === 0 && gpxFiles.files.length === 1
                  && byName(dp130, "questionOverlay").visible === false)
            detailPage().deleteRequested()
            break
        case 131:
            check("delete: the question is up again", app.questionKind === app.questionDelete && app.pendingDelete !== null)
            detailPage().yes()
            check("delete: 'Ja' deletes the file (GpxFileList::deleteTrack) and returns to the list -- the page of the deleted track is gone, the empty list shows the record button",
                  gpxFiles.deleted.length === 1 && gpxFiles.deleted[0] === "/tmp/test.gpx"
                  && gpxFiles.files.length === 0 && app.question === "" && app.loadError === "" && app.pendingDelete === null
                  && app.detailItem === null && app.detailFile === null && stack().layers.length === 0
                  && byName(selectPage(), "recordButton").visible === true
                  && collect(selectPage(), function(o) { return o.objectName === "deleteButton" }).length === 0)
            break
        case 132:
            check("delete: the detail page object is gone too, no trace left",
                  detailPage() === null && byName(selectPage(), "questionOverlay").visible === false)
            checkInside(selectPage(), "empty list: hint and record button inside the round display", true)
            gpxFiles.files = [{ "name": "Test Track", "path": "/tmp/test.gpx", "size": 1 }]
            break
        case 133:
            check("delete: the list shows the track again (file back), still without trash and reverse switch",
                  gpxFiles.files.length === 1 && byName(selectPage(), "recordButton").visible === false
                  && collect(selectPage(), function(o) { return o.objectName === "deleteButton" }).length === 0
                  && byName(selectPage(), "reverseRow") === null)
            // The back arrow of the detail page leads to the list
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 134:
            var dp134 = detailPage()
            check("2.1: details open again (for the back arrow)", dp134 !== null && stack().layers.length === 1 && app.detailItem === dp134
                  && byName(dp134, "reverseRow").checked === false)
            byName(dp134, "backButton").clicked(null)
            check("2.1: the back arrow closes the details at once (back on the list, nothing loaded, no question pending)",
                  app.detailItem === null && app.detailFile === null && stack().layers.length === 0
                  && app.question === "" && app.track === null)
            break
        case 135:
            check("2.1: the popped detail page is gone", detailPage() === null)
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 136:
            var dp136 = detailPage()
            check("2.1: details open (reverse on, then the hike starts from here)",
                  dp136 !== null && byName(dp136, "reverseRow").checked === false && app.reverseTracks === false)
            byName(dp136, "reverseRow").clicked()
            detailPage().startRequested()
            break
        case 137:
            check("2.1: 'Tour starten' loaded the track reversed, the detail page is gone (navigation page at depth 1)",
                  navPage() !== null && navPage() === topLayer() && app.track.reversed === true
                  && detailPage() === null && stack().layers.length === 1 && app.reverseTracks === true)
            app.startNavigation()
            app.pauseNavigation()
            navPage().pop()
            // The list: tapping the hike's own track leads to its details
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 138:
            var dp138 = detailPage()
            check("2.1: back on the list with the hike (dimmed, stop button as before), the hike's own track opens its details",
                  app.navPageOpen === false && app.track === null && app.hike.ongoing === true && app.hike.path === "/tmp/test.gpx"
                  && selectPage().hikeOngoing === true
                  && dp138 !== null && dp138.reverseLocked === true && stack().layers.length === 1),
            check("delete: a hike runs on this track: the switch is locked and shows the hike's direction (reversed), no reverse tap",
                  byName(dp138, "reverseRow").enabled === false && byName(dp138, "reverseRow").checked === true
                  && app.reverseTracks === true)
            byName(dp138, "deleteButton").clicked(null)
            check("delete: the track of the running hike is refused -- toast on the detail page, no question, nothing deleted",
                  app.loadError === "id-delete-hike-track" && app.question === "" && app.deleteQuestions === 2
                  && gpxFiles.deleted.length === 1 && gpxFiles.files.length === 1 && dp138.errorText === "id-delete-hike-track"
                  && app.detailItem === dp138)
            dp138.dismissError()
            check("2.1: the toast is dismissed", app.loadError === "" && dp138.errorText === "")
            detailPage().startRequested()      // continues the hike (paused)
            break
        case 139:
            var cv139 = canvas()
            check("2.1: 'Tour starten' on the hike's own track continues it (reopened reversed, paused, statistics kept), the detail page is gone",
                  navPage() !== null && navPage() === topLayer() && detailPage() === null && stack().layers.length === 1
                  && app.hike.ongoing === true && app.hike.reverse === true && app.track.reversed === true && cv139.trackStart.lon === 8.0010
                  && app.navigating === false)
            navPage().pop()
            selectPage().stopRequested()
            break
        case 140:
            check("2.0: ending the hike (question up)", app.questionKind === app.questionEnd && app.loadError === "")
            byName(selectPage(), "yesButton").clicked()
            break
        case 141:
            check("2.0: summary -> OK -> list free for the recording", topLayer().durationText !== undefined)
            byName(topLayer(), "okButton").clicked()
            break
        case 142:
            check("2.0: list free (no hike, no recording, no details); the reverse flag stays with its track for the session (switch on at the next visit)",
                  stack().layers.length === 0 && selectPage().ongoing === false && app.reverseTracks === true
                  && app.reverseTrackPath === "/tmp/test.gpx" && app.detailItem === null && detailPage() === null)
            app.detailParseDelayMs = 300
            selectPage().recordRequested()
            break
        case 143:
            var rp136 = recordPage()
            check("record: 'Track aufzeichnen' opens the record page and starts the recording at once (GPS on, resident, mesh frozen)",
                  rp136 !== null && stack().layers.length === 1 && app.recordPageOpen === true
                  && app.recording.ongoing === true && app.navigating === true
                  && TestProbe.positionSource.active === true && TestProbe.satelliteSource.active === true
                  && app.flatMesh.animated === false && app.overridesSystemGestures === true
                  && app.track === null && selectPage().recordingOngoing === true
                  && /^\d{4}-\d\d-\d\d_\d{6}$/.test(app.recording.name) && app.recording.dir === "/tmp/rec"
                  && typeof gpxFiles.settings["recording"] === "string", "name=" + app.recording.name)
            check("record: the page shows time, distance, elapsed time, altitude '--', SAT, 'Waiting for GPS', pause icon",
                  byName(rp136, "clockLabel").text.match(/^\d\d:\d\d$/) !== null
                  && byName(rp136, "distanceLabel").text === "0 m"
                  && byName(rp136, "elapsedLabel").text.match(/^\d:\d\d$/) !== null
                  && byName(rp136, "altitudeLabel").text === "--" && byName(rp136, "altitudeIcon").visible === false
                  && byName(rp136, "satsLabel").text.match(/^SAT \d+\/\d+$/) !== null && byName(rp136, "satsLabel").visible === true
                  && byName(rp136, "stateLabel").text === "id-searching-gps" && byName(rp136, "stateLabel").visible === true
                  && byName(rp136, "playPauseButton").iconName === "ios-pause"
                  && byName(rp136, "hrRow").visible === false)
            checkInside(rp136, "record page: labels inside the round display", false)
            checkButtonsOnTop(rp136, "record page")
            // 9 m per step at a plausible pace: 2 s between the fixes (< 7 m/s)
            runner.interval = 2000
            TestProbe.emitSats(6, 4)
            recFix(0)
            break
        case 144:
            var rp137 = recordPage()
            check("record: the first fix with evidence is recorded (altitude MSL); the distance stays 0 until a step",
                  rp137 !== null && recPoints() === 1 && app.recording.segs.length === 1
                  && Math.abs(app.recording.segs[0][0].ele - 600) < 1e-6 && app.recording.segs[0][0].lat === 50.0
                  && Math.abs(app.recordStats.walkedM) < 0.01 && byName(rp137, "distanceLabel").text === "0 m"
                  && byName(rp137, "altitudeLabel").text === "600 m" && Qt.colorEqual(byName(rp137, "altitudeLabel").color, app.hrColorGreen)
                  && byName(rp137, "altitudeIcon").visible === true && byName(rp137, "satsLabel").text === "SAT 4/6"
                  && byName(rp137, "stateLabel").visible === false && app.fixReliable === true)
            recFix(9)
            break
        case 145:
            var rp138 = recordPage()
            check("record: 9 m -> a second point and 9 m walked (odometer step 8 m)",
                  recPoints() === 2 && Math.abs(app.recordStats.walkedM - 9) < 0.05
                  && byName(rp138, "distanceLabel").text === "9 m", "walked=" + app.recordStats.walkedM.toFixed(2))
            recFix(12)
            break
        case 146:
            var rp139 = recordPage()
            check("record: 3 m more -> no point (under 4 m) and nothing walked (under the 8 m step)",
                  recPoints() === 2 && Math.abs(app.recordStats.walkedM - 9) < 0.05 && byName(rp139, "distanceLabel").text === "9 m")
            recFix(18)
            break
        case 147:
            var rp140 = recordPage()
            check("record: 6 m more -> third point, 18 m walked, elapsed running, one segment",
                  recPoints() === 3 && Math.abs(app.recordStats.walkedM - 18) < 0.05
                  && byName(rp140, "distanceLabel").text === "18 m" && app.recording.segs.length === 1
                  && byName(rp140, "elapsedLabel").text.match(/^\d:\d\d$/) !== null
                  && parseInt(byName(rp140, "elapsedLabel").text.split(":")[1]) >= 3,
                  "elapsed=" + byName(rp140, "elapsedLabel").text)
            recordPage().pauseRequested()
            break
        case 148:
            var rp141 = recordPage()
            check("record: pause -> GPS off, play icon, 'Paused', the record persisted with the points",
                  app.navigating === false && TestProbe.positionSource.active === false && rp141.recording === false
                  && byName(rp141, "playPauseButton").iconName === "ios-play" && byName(rp141, "stateLabel").text === "id-paused"
                  && byName(rp141, "stateLabel").visible === true
                  && JSON.parse(gpxFiles.settings["recording"]).segs[0].length === 3
                  && app.recording.ongoing === true)
            // Heart rate during the recording: continuous, on
            saveHrSettings(true, "continuous", 40)
            recordPage().startRequested()
            break
        case 149:
            var rp142 = recordPage()
            check("record: resume -> recording again, HR wanted, sensor on (continuous)",
                  app.navigating === true && rp142.recording === true && app.hrWanted === true && app.hrSampling === true
                  && TestProbe.hrSensor.active === true && byName(rp142, "hrRow").visible === true && byName(rp142, "hrLabel").text === "--")
            emitHr(130)
            break
        case 150:
            var rp143 = recordPage()
            check("record: a reading shows on the page and goes to the RECORDING's heart rate record (not the hike's)",
                  app.hrBpm === 130 && byName(rp143, "hrLabel").text === "130" && byName(rp143, "heartIcon").visible === true
                  && HR.count(app.hrRecord) === 0 && HR.count(app.recordHr) === 0 && app.recordHr.acc !== null && app.recordHr.acc.n === 1)
            TestProbe.emitSats(6, 4)
            recFix(24)
            break
        case 151:
            check("record: after the pause the way goes on in a NEW segment (4th point, 2 segments); 6 m are under the odometer step",
                  recPoints() === 4 && app.recording.segs.length === 2 && app.recording.segs[1].length === 1
                  && Math.abs(app.recordStats.walkedM - 18) < 0.05)
            recordPage().pop()              // back arrow: paused, goes on
            break
        case 152:
            check("record: leaving the page pauses: list with stop button, chevron and the recording's name; sensor off; record with HR course",
                  recordPage() === null && app.recordPageOpen === false && app.navigating === false
                  && TestProbe.positionSource.active === false && app.hrSampling === false
                  && selectPage().recordingOngoing === true && selectPage().hikeOngoing === false
                  && byName(selectPage(), "stopButton").visible === true && byName(selectPage(), "openButton").visible === true
                  && findLabel(selectPage(), app.recording.name) !== null
                  && JSON.parse(gpxFiles.settings["recording"]).segs.length === 2
                  && JSON.parse(gpxFiles.settings["recording"]).hr.samples.length === 1
                  && app.flatMesh.animated === true)
            // A track while a recording runs: the recording has to be ended first
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 153:
            check("record: a track chosen while recording -> end question for the recording, nothing loaded",
                  app.question !== "" && app.questionKind === app.questionEndRecordForOther && app.track === null
                  && navPage() === null && app.recording.ongoing === true)
            selectPage().no()
            check("record: 'Nein' -> stay on the list, recording untouched", app.question === "" && app.recording.ongoing === true)
            selectPage().openRequested()      // chevron: back to the record page (paused)
            break
        case 154:
            var rp147 = recordPage()
            check("record: the chevron reopens the page paused with the figures kept (distance, elapsed)",
                  rp147 !== null && rp147.recording === false && app.navigating === false
                  && byName(rp147, "distanceLabel").text === "18 m" && byName(rp147, "stateLabel").text === "id-paused"
                  && stack().layers.length === 1)
            recordPage().stopRequested()
            break
        case 155:
            var rp148 = recordPage()
            check("record: the stop button on the page asks here (overlay on the record page)",
                  app.questionKind === app.questionEndRecord && byName(rp148, "questionOverlay").visible === true)
            recordPage().no()
            break
        case 156:
            check("record: 'Nein' -> stays on the page (no second page), recording goes on paused",
                  app.question === "" && stack().layers.length === 1 && recordPage() !== null && app.recording.ongoing === true)
            root.summaryHr = { "kcal": Math.round(HR.kcal(app.recordHr, app.settings.sex, app.settings.weight, app.settings.age)) + " kcal",
                               "avg": "" + Math.round(HR.avgWeighted(app.recordHr)), "max": "" + HR.max(app.recordHr) }
            recordPage().stopRequested()
            break
        case 157:
            check("record: the question is up again", app.questionKind === app.questionEndRecord)
            recordPage().yes()
            break
        case 158:
            var sp151 = topLayer()
            var rows151 = rowsOf(sp151)
            var gpx151 = gpxFiles.written[app.lastGpxPath]
            check("record: 'Ja' -> the way is written as a GPX named after the start (2 segments, 4 points, altitude, creator)",
                  /^\/tmp\/rec\/\d{4}-\d\d-\d\d_\d{6}\.gpx$/.test(app.lastGpxPath)
                  && typeof gpx151 === "string" && (gpx151.match(/<trkseg>/g) || []).length === 2
                  && (gpx151.match(/<trkpt /g) || []).length === 4 && gpx151.indexOf("<ele>600.0</ele>") > 0
                  && gpx151.indexOf('creator="asteroid-gpxhike"') > 0 && gpx151.indexOf("<name>" + app.lastGpxPath.replace("/tmp/rec/", "").replace(".gpx", "") + "</name>") > 0,
                  "path=" + app.lastGpxPath)
            check("record: ... record cleared, page gone, summary 'Recording finished' with the figures of the recording",
                  app.recording.ongoing === false && gpxFiles.settings["recording"] === "" && recordPage() === null
                  && app.recordPageOpen === false && stack().layers.length === 1 && sp151.durationText !== undefined
                  && sp151.titleText === "id-record-summary" && /^\d{4}-\d\d-\d\d_\d{6}$/.test(sp151.trackName)
                  && rows151.length === 6 && rows151[1].valueText === "0.0 km" && rows151[2].valueText === "--" && rows151[2].valueText2 === "--"
                  && rows151[3].valueText !== "--" && /km\/h$/.test(rows151[3].valueText) && rows151[4].valueText === root.summaryHr.avg && rows151[4].valueText2 === root.summaryHr.max
                  && rows151[5].valueText === root.summaryHr.kcal && /^\d+ kcal$/.test(rows151[5].valueText)
                  && fitbase.workouts.length === 0 && app.navigating === false && TestProbe.hrSensor.active === false,
                  rows151.length === 6 ? rows151.map(function(r) { return r.valueText + "|" + r.valueText2 }).join(" ; ") + " expected avg " + root.summaryHr.avg + " max " + root.summaryHr.max + " kcal " + root.summaryHr.kcal : "rows")
            checkSummaryPairs(sp151, rows151)
            checkButtonsOnTop(sp151, "summary page of the recording")
            byName(sp151, "okButton").clicked()
            break
        case 159:
            check("record: back on the list: the new GPX shows up as a track (rescan), no recording",
                  stack().layers.length === 0 && gpxFiles.files.length === 2 && selectPage().recordingOngoing === false
                  && gpxFiles.files[1].path === app.lastGpxPath
                  && collect(selectPage(), function(o) { return o.objectName === "deleteButton" }).length === 0)
            // --- fitbase (2.0.0): personal data from there, backpack weight --
            fitbase.installed = true
            fitbase.personal = { "sex": "female", "age": 55, "weight": 70 }
            fitbase.resting = 55
            app.loadFitbase()
            break
        case 160:
            check("fitbase: installed -> sex, age, weight from fitbase; HFmax from its age; body weight + backpack (10) = 80; resting HR from its table",
                  app.fitbaseOn === true && app.personalSex === "female" && app.personalAge === 55 && app.hrMax === 170
                  && app.totalWeightKg === 80 && app.restBpm === 55 && app.settings.sex === "male" && app.settings.weight === 75)
            app.openSettings()
            break
        case 161:
            var st154 = topLayer()
            var pack154 = byName(st154, "packRow")
            check("settings with fitbase: note, personal rows read-only with fitbase's values, weight caption 'Body weight', backpack row (default 10, enabled with HR)",
                  st154.initialDraft !== undefined && byName(st154, "fitbaseNote").visible === true
                  && byName(st154, "fitbaseNote").text === "id-settings-from-fitbase"
                  && byName(st154, "sexRow").enabled === false && byName(st154, "sexRow").currentValue === "id-settings-female"
                  && byName(st154, "ageRow").enabled === false && byName(st154, "ageRow").value === 55
                  && byName(st154, "weightRow").enabled === false && byName(st154, "weightRow").value === 70
                  && byName(st154, "weightCaption").text === "id-settings-body-weight"
                  && byName(st154, "packBlock").visible === true && pack154 !== null && pack154.value === 10
                  && pack154.enabled === true && byName(st154, "packRow").min === 0 && byName(st154, "packRow").max === 40
                  && byName(st154, "saveButton").enabled === false && app.settingsDirty === false)
            pack154.increment()                  // 11 kg
            break
        case 162:
            var st155 = topLayer()
            check("settings with fitbase: changing the backpack weight makes the draft dirty (Save enabled)",
                  byName(st155, "packRow").value === 11 && st155.packKg === 11 && app.settingsDirty === true
                  && byName(st155, "saveButton").enabled === true)
            byName(st155, "saveButton").clicked()
            break
        case 163:
            check("settings with fitbase: saved -> pack 11 kg -> total weight 70 + 11 = 81 for the calorie formula",
                  app.settings.packKg === 11 && app.totalWeightKg === 81 && app.settingsDirty === false
                  && JSON.parse(gpxFiles.settings["settings"]).packKg === 11)
            topLayer().pop()
            break
        case 164:
            check("fitbase: back on the list after the settings page, settings saved",
                  stack().layers.length === 0 && app.settings.packKg === 11)
            // A second recording with fitbase installed -> workout export
            selectPage().recordRequested()
            TestProbe.emitSats(6, 4)
            recFix(0)
            emitHr(140)
            break
        case 165:
            check("record 2: running with fitbase, one point, HR reading shown",
                  recordPage() !== null && app.recording.ongoing === true && recPoints() === 1 && app.hrBpm === 140
                  && app.hrWanted === true)
            recFix(9)
            break
        case 166:
            check("record 2: two points, 9 m walked", recPoints() === 2 && Math.abs(app.recordStats.walkedM - 9) < 0.05)
            recordPage().stopRequested()     // pauses -> the heart rate minute is flushed
            break
        case 167:
            check("record 2: the question is up", app.questionKind === app.questionEndRecord)
            // The reading (140) becomes one minute of the record when the
            // recording ends (flush): one minute at 140 bpm, female 81 kg 55 y
            root.summaryHr = { "kcal": Math.round(HR.kcalPerMinute(140, "female", 81, 55)) + " kcal" }
            recordPage().yes()
            break
        case 168:
            var w161 = fitbase.workouts.length === 1 ? fitbase.workouts[0] : null
            check("fitbase: the finished recording went to the unified workout store (type hike): distance, duration, kcal (female, 70 + 11 kg, 55 y), TRIMP, HR course",
                  fitbase.workouts.length === 1 && w161 !== null && Math.abs(w161.distanceM - 9) < 1e-6 && w161.durationS > 0
                  && w161.endMs >= w161.startMs && w161.kcal >= 0 && isFinite(w161.trimp) && w161.trimp >= 0
                  && w161.hrAvg === 140 && w161.hrMax === 140 && w161.hr.length >= 1 && w161.hr[0].t >= 0 && w161.hr[0].bpm === 140,
                  JSON.stringify(w161))
            check("fitbase: the summary's calories use fitbase's data plus the backpack (female, 81 kg, 55 years)",
                  topLayer().durationText !== undefined && rowsOf(topLayer())[5].valueText === root.summaryHr.kcal,
                  "kcal=" + (rowsOf(topLayer()).length === 6 ? rowsOf(topLayer())[5].valueText : "?") + " expected " + root.summaryHr.kcal)
            byName(topLayer(), "okButton").clicked()
            break
        case 169:
            check("record 2: back on the list, three tracks now",
                  stack().layers.length === 0 && gpxFiles.files.length === 3 && selectPage().recordingOngoing === false)
            // App start with an unfinished recording: the continue question
            gpxFiles.setSetting("recording", JSON.stringify({
                "startedMs": Date.now() - 3600000, "name": "2026-12-22_130542", "dir": "/tmp/rec",
                "savedAtMs": Date.now(),
                "segs": [[{ "lat": 50.0, "lon": 8.0, "ele": 600, "ms": Date.now() - 3600000 },
                          { "lat": 50.001, "lon": 8.0, "ele": 601, "ms": Date.now() - 3590000 }]],
                "stats": { "started": true, "walkedM": 1500, "elapsedMs": 1200000 },
                "lastLat": 50.001, "lastLon": 8.0, "lastAltMsl": 601 }))
            app.checkHikeAtStart()
            break
        case 170:
            check("resume: app start with an unfinished recording -> the question (with the recording's name), list blocked",
                  app.question !== "" && app.questionKind === app.questionContinueRecord
                  && app.pendingRecordRecord !== null && app.pendingRecordRecord.name === "2026-12-22_130542"
                  && byName(selectPage(), "questionOverlay").visible === true && app.recording.ongoing === false
                  && recordPage() === null)
            selectPage().no()
            break
        case 171:
            check("resume: 'Nein' -> the recording is dropped (nothing saved)",
                  app.question === "" && app.recording.ongoing === false && gpxFiles.settings["recording"] === ""
                  && Object.keys(gpxFiles.written).length === 2)
            gpxFiles.setSetting("recording", JSON.stringify({
                "startedMs": Date.now() - 3600000, "name": "2026-12-22_130542", "dir": "/tmp/rec",
                "savedAtMs": Date.now(),
                "segs": [[{ "lat": 50.0, "lon": 8.0, "ele": 600, "ms": Date.now() - 3600000 },
                          { "lat": 50.001, "lon": 8.0, "ele": 601, "ms": Date.now() - 3590000 }]],
                "stats": { "started": true, "walkedM": 1500, "elapsedMs": 1200000 },
                "lastLat": 50.001, "lastLon": 8.0, "lastAltMsl": 601 }))
            app.checkHikeAtStart()
            selectPage().yes()
            break
        case 172:
            var rp165 = recordPage()
            check("resume: 'Ja' -> the record page, paused, with the points, distance, play time and the last altitude (grey)",
                  rp165 !== null && app.recording.ongoing === true && app.navigating === false && rp165.recording === false
                  && recPoints() === 2 && app.recording.name === "2026-12-22_130542"
                  && byName(rp165, "distanceLabel").text === "1.50 km" && byName(rp165, "elapsedLabel").text === "20:00"
                  && byName(rp165, "altitudeLabel").text === "601 m" && Qt.colorEqual(byName(rp165, "altitudeLabel").color, app.posColorNoRecv)
                  && app.position !== null && app.position.lat === 50.001 && app.fixReliable === false)
            recordPage().stopRequested()
            break
        case 173:
            check("resume: the question is up", app.questionKind === app.questionEndRecord)
            recordPage().yes()
            break
        case 174:
            var gpx167 = gpxFiles.written["/tmp/rec/2026-12-22_130542.gpx"]
            check("resume: ended -> GPX with the continued points written under the recording's name, workout with 1500 m",
                  typeof gpx167 === "string" && (gpx167.match(/<trkseg>/g) || []).length === 1
                  && (gpx167.match(/<trkpt /g) || []).length === 2 && gpx167.indexOf("<ele>601.0</ele>") > 0
                  && fitbase.workouts.length === 2 && fitbase.workouts[1].distanceM === 1500
                  && rowsOf(topLayer())[1].valueText === "1.5 km" && gpxFiles.settings["recording"] === "")
            byName(topLayer(), "okButton").clicked()
            break
        case 175:
            // A hike AND a recording not ended: one question at a time
            gpxFiles.setSetting("hike", JSON.stringify({
                "trackPath": "/tmp/test.gpx", "trackName": "Test Track", "startedMs": Date.now() - 7200000,
                "stats": { "started": true, "progress": 100, "walkedM": 2345, "elapsedMs": 1800000 },
                "lastLat": 50.0005, "lastLon": 8.0, "lastAltMsl": 600 }))
            gpxFiles.setSetting("recording", JSON.stringify({
                "startedMs": Date.now() - 3600000, "name": "2026-12-22_130000", "dir": "/tmp/rec",
                "segs": [[{ "lat": 50.0, "lon": 8.0, "ele": 600, "ms": Date.now() - 3600000 }]],
                "stats": { "started": true, "walkedM": 100, "elapsedMs": 60000 } }))
            app.checkHikeAtStart()
            break
        case 176:
            check("both pending: the recording is asked first", app.questionKind === app.questionContinueRecord && app.question !== "")
            selectPage().yes()
            break
        case 177:
            check("both pending: the recording's page is open, no question over it",
                  recordPage() !== null && app.question === "" && app.recording.ongoing === true && app.pendingRecord !== null)
            recordPage().pop()
            break
        case 178:
            check("both pending: leaving the record page -> the hike's question follows",
                  recordPage() === null && app.question !== "" && app.questionKind === app.questionContinue
                  && app.pendingRecord !== null && app.pendingRecord.trackPath === "/tmp/test.gpx")
            selectPage().no()
            break
        case 179:
            check("both pending: 'Nein' -> the hike dropped, the recording goes on (paused on the list)",
                  app.question === "" && app.hike.ongoing === false && gpxFiles.settings["hike"] === ""
                  && app.recording.ongoing === true && selectPage().recordingOngoing === true && selectPage().hikeOngoing === false)
            selectPage().stopRequested()
            break
        case 180:
            check("both pending: the stop button on the list ends the RECORDING (question)",
                  app.questionKind === app.questionEndRecord)
            byName(selectPage(), "yesButton").clicked()
            break
        case 181:
            check("both pending: the recording's summary (1 point -> saved), nothing left ongoing",
                  topLayer().durationText !== undefined && topLayer().titleText === "id-record-summary"
                  && app.recording.ongoing === false && app.hike.ongoing === false && gpxFiles.settings["recording"] === "")
            byName(topLayer(), "okButton").clicked()
            // Without fitbase: everything as before
            fitbase.installed = false
            app.loadFitbase()
            break
        case 182:
            check("fitbase: uninstalled again -> the settings' personal data (weight 75, male, 40)",
                  app.fitbaseOn === false && app.totalWeightKg === 75 && app.personalSex === "male" && app.hrMax === 180
                  && stack().layers.length === 0 && gpxFiles.files.length === 5)
            // --- 2.2.0: the next-turn display through a junction -----------------
            // A fresh hike on the test track (turns at 111 m right into the
            // connector and at 228 m left into segment 2): passing the first
            // junction switches the display to the second turn; off the
            // track and past the last turn it disappears
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            runner.interval = 1000
            break
        case 183:
            // The track's reverse switch may still be on from the 2.1.0 tests
            // (per track for the session): off again, so that the walk below
            // runs in track order
            if (app.reverseTracks)
                byName(detailPage(), "reverseRow").clicked()
            check("next turn: the test track in track order (reverse off)", app.reverseTracks === false
                  && app.reverseTrackPath === "/tmp/test.gpx", "reverse=" + app.reverseTracks)
            detailPage().startRequested()
            break
        case 184:
            check("next turn: fresh hike on the test track loaded, before Play: no turn ahead yet",
                  navPage() !== null && app.track !== null && isNaN(app.turnAheadM) && app.turnKind === "")
            checkTurnRow("next turn: fresh hike, before Play -> hidden", false)
            app.startNavigation()
            TestProbe.emitSats(6, 4)
            walkTo(55.6)                 // vertex 2: statistics start, the first fix anchors
            break
        case 185:
            root.buzzBefore = TestProbe.buzzCount
            checkTurnRow("next turn: fresh hike on track at 55.6 m: sharpRight + \"56 m\"", true, "56 m", "sharpRight", 135)
            // The page maps kind and distance by itself (the binding to the
            // app is broken here on purpose and restored right after): the
            // symbols the test track's geometry never shows "ahead" (the
            // connector between its two segments is no track piece for the
            // projection) and the 10 m raster
            navPage().turnKind = "left"
            navPage().turnAheadM = 82
            checkTurnRow("next turn: the page shows what it is given: left + \"82 m\" (turn line to the left)", true, "82 m", "left", -90)
            navPage().turnKind = "slightLeft"
            navPage().turnAheadM = 350
            checkTurnRow("next turn: the page shows what it is given: slightLeft + \"350 m\" (10 m raster)", true, "350 m", "slightLeft", -45)
            navPage().turnKind = "sharpLeft"
            navPage().turnAheadM = 1234
            checkTurnRow("next turn: the page shows what it is given: sharpLeft + \"1.2 km\"", true, "1.2 km", "sharpLeft", -135)
            navPage().turnKind = "right"
            navPage().turnAheadM = 0
            checkTurnRow("next turn: the page shows what it is given: right + \"0 m\"", true, "0 m", "right", 90)
            navPage().turnKind = "finish"
            navPage().turnAheadM = 2500
            checkTurnRow("next turn: the page shows what it is given: finish flag + \"2.5 km\" (no turn line)", true, "2.5 km", "finish", 0)
            navPage().turnKind = "slightRight"
            navPage().turnAheadM = 106
            checkTurnRow("next turn: the page shows what it is given: slightRight + \"110 m\"", true, "110 m", "slightRight", 45)
            navPage().turnKind = Qt.binding(function() { return app.turnKind })
            navPage().turnAheadM = Qt.binding(function() { return app.turnAheadM })
            checkTurnRow("next turn: the binding restored -> the app's values again: sharpRight + \"56 m\"", true, "56 m", "sharpRight", 135)
            walkTo(100)                  // 11.2 m before the junction: inside the 12 m window
            break
        case 186:
            check("turn alert: 11.2 m before the junction -> ONE vibration (12 m window since 2.2.0), the point disarmed",
                  TestProbe.buzzCount === root.buzzBefore + 1 && app.turnAlert.turns[0].armed === false,
                  "buzz=" + TestProbe.buzzCount + " before=" + root.buzzBefore)
            checkTurnRow("next turn: 11.2 m before: \"11 m\"", true, "11 m", "sharpRight", 135)
            // 1.8 m beyond the end of segment 1 (the junction): the projection
            // clamps to the end vertex -- the junction itself: 0 m
            var g186 = geo(113, 0)
            TestProbe.emitFix(g186.lat, g186.lon, 0, 647.8, true, 3)
            break
        case 187:
            check("next turn: at the junction (projection clamped to 111 m): 0 m, still the sharp turn to the right",
                  Math.abs(app.trackAlong - 111.2) < 0.5 && app.turnAheadM < 0.5 && app.turnKind === "sharpRight",
                  "along=" + app.trackAlong.toFixed(1) + " ahead=" + app.turnAheadM)
            checkTurnRow("next turn: at the junction: sharpRight + \"0 m\"", true, "0 m", "sharpRight", 135)
            check("turn alert: no second vibration while standing at the junction", TestProbe.buzzCount === root.buzzBefore + 1)
            // 35 % along the connector: 12.5 m east of the segment -> off the track
            var g187 = geo(111.2 * 0.65, 35.7 * 0.35)
            TestProbe.emitFix(g187.lat, g187.lon, 0, 647.8, true, 3)
            break
        case 188:
            check("next turn: 12.5 m beside the end of segment 1 -> off the track", app.distanceToTrack > 10
                  && app.distanceToTrack < 15 && isNaN(app.turnAheadM), "dist=" + app.distanceToTrack.toFixed(1))
            checkTurnRow("next turn: off the track -> hidden", false)
            // On to segment 2 (45 m along it = 237 m of the track): past the
            // last turn (228 m) -> no turn ahead any more
            var g188 = geo(0, 35.7 + 9.3)
            TestProbe.emitFix(g188.lat, g188.lon, 0, 647.8, true, 3)
            break
        case 189:
            var expText = Math.round(app.turnAheadM) + " m"
            check("next turn: past the last turn (237 m along, on segment 2) -> the finish flag with the distance to the goal (track length - along)",
                  Math.abs(app.trackAlong - 237.3) < 1.5 && app.turnKind === "finish"
                  && Math.abs(app.turnAheadM - (app.trackLength - app.trackAlong)) < 0.01,
                  "along=" + app.trackAlong.toFixed(1) + " ahead=" + app.turnAheadM.toFixed(1) + " kind=" + app.turnKind)
            checkTurnRow("next turn: past the last turn -> finish flag + \"" + expText + "\" to the goal", true, expText, "finish", 0)
            app.pauseNavigation()
            navPage().pop()
            break
        case 190:
            selectPage().stopRequested()      // end this hike cleanly
            break
        case 191:
            check("next turn: the hike of the display test -> the end question", app.question !== "" && app.questionKind === app.questionEnd)
            byName(selectPage(), "yesButton").clicked()
            break
        case 192:
            check("next turn: summary of the hike, nothing ongoing", topLayer().durationText !== undefined && app.hike.ongoing === false)
            byName(topLayer(), "okButton").clicked()
            break
        case 193:
            check("next turn: back on the track list, nothing left open", stack().layers.length === 0 && navPage() === null
                  && selectPage().hikeOngoing === false)
            // --- 2.3.0: reverse mode, the finish flag there, fix stamps on the
            // HAL's clock -------------------------------- A fresh hike on the test
            // track turned around (switch on the detail page): the junction
            // at the end of segment 2 now lies 36 m ahead as a turn to the
            // RIGHT (in track order it was left), past the last turn the
            // finish flag counts down to the old start
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
            runner.interval = 1000
            break
        case 194:
            if (app.reverseTracks !== true)
                byName(detailPage(), "reverseRow").clicked()
            check("reverse: the switch is on for the test track (the walk below runs the other way round)",
                  app.reverseTracks === true && detailPage().reverse === true, "reverse=" + app.reverseTracks)
            detailPage().startRequested()
            break
        case 195:
            check("reverse: the track loaded the other way round, before Play nothing ahead",
                  navPage() !== null && app.track !== null && app.track.reversed === true && isNaN(app.turnAheadM))
            checkTurnRow("reverse: fresh hike on the reversed track, before Play -> hidden", false)
            app.startNavigation()
            TestProbe.emitSats(6, 4)
            var g195 = geo(0, 57.2)       // 14.3 m along the reversed segment 2: 71.5 m east - 14.3 m (from the old goal westwards)
            TestProbe.emitFix(g195.lat, g195.lon, 0, 647.8, true, 3)
            break
        case 196:
            // Turns of the reversed track: 35.7 m (the junction, in track
            // order a left turn -> right now) and 152.5 m (the old first)
            check("reverse: on the reversed track 14.3 m along: the junction 21.4 m ahead as a turn to the RIGHT (mirrored)",
                  Math.abs(app.trackAlong - 14.3) < 0.3 && app.turnKind === "right" && Math.abs(app.turnAheadM - 21.4) < 0.3
                  && app.turnAlert.turns.length === 2 && Math.abs(app.turnAlert.turns[0].along - 35.7) < 0.3
                  && Math.abs(app.turnAlert.turns[1].along - 152.5) < 0.3,
                  "along=" + app.trackAlong.toFixed(1) + " ahead=" + app.turnAheadM.toFixed(1) + " kind=" + app.turnKind
                  + " turns=" + app.turnAlert.turns.map(function(t) { return t.along.toFixed(1) }).join("/"))
            checkTurnRow("reverse: right + \"21 m\"", true, "21 m", "right", 90)
            // The next fix with the HAL's clock: 1 h ahead of the system
            // clock (journal "age = -3608 s") -- fresh all the same, taken
            var g196 = geo(0, 51.5)       // 20 m along
            TestProbe.emitFix(g196.lat, g196.lon, -3608000, 647.8, true, 3)
            break
        case 197:
            check("fix stamp: a fix 1 h ahead of the system clock (HAL zone clock) is taken -- fresh by delivery, marked foreign",
                  Math.abs(app.trackAlong - 20) < 0.3 && app.hasFix === true && app.lastFix !== null
                  && app.lastFix.foreign === true && app.staleFixRejects === 0,
                  "along=" + app.trackAlong.toFixed(1) + " foreign=" + (app.lastFix ? app.lastFix.foreign : "?")
                  + " rejects=" + app.staleFixRejects)
            checkTurnRow("reverse: the fix with the HAL clock moved us to 20 m: right + \"16 m\"", true, "16 m", "right", 90)
            // Back on the system clock: its stamp is 1 h "older" than the
            // last one -- taken and re-anchored (until 2.2.0: dropped for an hour)
            var f197 = geo(0, 47.5)       // 24 m along
            TestProbe.emitFix(f197.lat, f197.lon, 0, 647.8, true, 3)
            // ... and the same position again within the same second: the
            // replayed cached position ("repeat") -- dropped right away
            TestProbe.emitFix(f197.lat, f197.lon, 0, 647.8, true, 3)
            break
        case 198:
            check("fix stamp: the stamps back on the system clock -> the fix is taken (re-anchored), not dropped as 'older'; the verbatim repeat of the same second was dropped ('repeat')",
                  Math.abs(app.trackAlong - 24) < 0.3 && app.lastFix !== null && app.lastFix.foreign === false
                  && app.staleFixRejects === 1, "along=" + app.trackAlong.toFixed(1) + " rejects=" + app.staleFixRejects
                  + " foreign=" + (app.lastFix ? app.lastFix.foreign : "?"))
            checkTurnRow("reverse: 24 m along: right + \"12 m\"", true, "12 m", "right", 90)
            // An older timestamp (5 s back, another place) is dropped as
            // before on the same clock ('older')
            TestProbe.emitFix(50.0, 7.9996, 5000, 647.8, true, 3)
            break
        case 199:
            check("fix stamp: an older timestamp is still dropped on the same clock ('older'); the position stayed",
                  app.staleFixRejects === 2 && Math.abs(app.trackAlong - 24) < 0.3,
                  "rejects=" + app.staleFixRejects + " along=" + app.trackAlong.toFixed(1))
            checkTurnRow("reverse: the dropped fixes did not move us: still right + \"12 m\"", true, "12 m", "right", 90)
            // Past the last turn of the reversed track (152.5 m): on the
            // reversed segment 1 at 241.7 m -> the finish flag with the
            // distance to the old start
            var g199 = geo(22.2, 0)
            TestProbe.emitFix(g199.lat, g199.lon, 0, 647.8, true, 3)
            break
        case 200:
            var expText2 = Math.round(app.turnAheadM) + " m"
            check("reverse: past the last turn (241.7 m along) -> the finish flag with the distance to the goal = the old start",
                  Math.abs(app.trackAlong - 241.7) < 1.5 && app.turnKind === "finish"
                  && Math.abs(app.turnAheadM - (app.trackLength - app.trackAlong)) < 0.01,
                  "along=" + app.trackAlong.toFixed(1) + " ahead=" + app.turnAheadM.toFixed(1) + " kind=" + app.turnKind)
            checkTurnRow("reverse: finish flag + \"" + expText2 + "\"", true, expText2, "finish", 0)
            // At the goal itself: 0 m with the flag
            TestProbe.emitFix(50.0, 8.0, 0, 647.8, true, 3)
            break
        case 201:
            check("reverse: at the goal (old start) the flag shows 0 m",
                  Math.abs(app.trackAlong - app.trackLength) < 0.01 && app.turnKind === "finish" && app.turnAheadM < 0.01,
                  "along=" + app.trackAlong.toFixed(2) + " total=" + app.trackLength.toFixed(2) + " ahead=" + app.turnAheadM)
            checkTurnRow("reverse: finish flag + \"0 m\" at the goal", true, "0 m", "finish", 0)
            app.pauseNavigation()
            navPage().pop()
            break
        case 202:
            selectPage().stopRequested()      // end this hike cleanly
            break
        case 203:
            check("reverse: the hike -> the end question", app.question !== "" && app.questionKind === app.questionEnd)
            byName(selectPage(), "yesButton").clicked()
            break
        case 204:
            check("reverse: summary of the hike, nothing ongoing", topLayer().durationText !== undefined && app.hike.ongoing === false)
            byName(topLayer(), "okButton").clicked()
            break
        case 205:
            check("reverse: back on the track list, nothing left open", stack().layers.length === 0 && navPage() === null
                  && selectPage().hikeOngoing === false)
            runner.stop()
            console.log(failures === 0 ? "SMOKE ALL PASSED" : "SMOKE " + failures + " FAILED")
            Qt.quit()
            break
        }
    }

    // A fix `along` metres along the test track's first segment (which runs
    // north from (50, 8)), with 3 m accuracy: an 8 m step of the odometer
    function walkTo(along) {
        var g = geo(along, 0)
        TestProbe.emitFix(g.lat, g.lon, 0, 647.8, true, 3)
    }

    // The caption/value rows of the statistics and summary pages (StatsRow
    // items, in order)
    function rowsOf(page) {
        return collect(page, function(o) { return o.valueText !== undefined && o.caption !== undefined })
    }

    // Labels of a row that are really shown (their ancestors too)
    function shownLabels(item) {
        var all = collect(item, isLabel), out = []
        for (var i = 0; i < all.length; i++) {
            var p = all[i].parent, hidden = false
            while (p && p !== item) {
                if (!p.visible)
                    hidden = true
                p = p.parent
            }
            if (!hidden && all[i].visible)
                out.push(all[i])
        }
        return out
    }

    // The two pair rows of the summary page (1.8.0): caption/value on the
    // left and on the right, nothing overlapping, the single-pair labels
    // of the row hidden. Labels: [left caption, left value, right caption,
    // right value] with x relative to their half.
    function checkSummaryPairs(sp, rows) {
        var ok = true, detail = ""
        for (var r = 2; r <= 4; r += 2) {
            var row = rows[r]
            if (!row) {
                ok = false
                detail += "row " + r + " missing; "
                continue
            }
            var l = shownLabels(row)
            var gx = function(lb) { return lb.x + lb.parent.x }
            if (l.length !== 4 || l[0].text !== row.caption || l[1].text !== row.valueText
                    || l[2].text !== row.caption2 || l[3].text !== row.valueText2) {
                ok = false
                detail += "row " + r + ": " + l.length + " shown labels (" + row.caption + " " + row.caption2 + "); "
            } else if (gx(l[1]) + l[1].width > gx(l[2]) + 0.01 || gx(l[3]) + l[3].width > row.width + 0.01
                       || gx(l[0]) < 0 || gx(l[2]) < gx(l[1]) + l[1].width) {
                ok = false
                detail += "row " + r + ": left value ends at " + (gx(l[1]) + l[1].width).toFixed(1)
                        + ", right caption at " + gx(l[2]).toFixed(1) + ", right value ends at "
                        + (gx(l[3]) + l[3].width).toFixed(1) + " of " + row.width.toFixed(1) + "; "
            }
        }
        check("summary: pair rows show caption/value twice side by side without overlap (single-pair labels hidden)", ok, detail)
    }

    // Items that take input: a MouseArea (buttons, has the clicked signal),
    // a Flickable/ListView (interactive property)
    function isInteractive(o) {
        return o !== null && o !== undefined && (typeof o.clicked === "function" || o.interactive !== undefined)
    }

    // Rectangle of an item in page coordinates (x, y, w, h)
    function pageRect(item, page) {
        var x = 0, y = 0, o = item
        while (o && o !== page) {
            x += o.x
            y += o.y
            o = o.parent
        }
        return { "x": x, "y": y, "w": item.width, "h": item.height }
    }

    // Buttons of a page that are COVERED by an interactive item lying on top
    // of them (1.8.0-r1: the Flickable of the statistics page filled the
    // page, was declared after the arrow and the cog and swallowed every
    // touch -- only the edge swipe worked; the smoke test called clicked()
    // directly and missed it). Stacking: by z, siblings with the same z in
    // declaration order; a sibling above any ancestor of the button counts.
    // Returns a description per covered button (empty = everything fine).
    function coveredButtons(page) {
        var out = []
        var buttons = collect(page, function(o) {
            return typeof o.clicked === "function" && o.iconName !== undefined
        })
        for (var i = 0; i < buttons.length; i++) {
            var b = buttons[i]
            var r = pageRect(b, page)
            var cx = r.x + r.w / 2, cy = r.y + r.h / 2
            var a = b
            while (a && a.parent && a !== page) {
                var p = a.parent, ch = p.children, idx = ch.indexOf(a)
                for (var j = 0; j < ch.length; j++) {
                    var s = ch[j]
                    if (s === a || s.visible === false || !isInteractive(s))
                        continue
                    var above = s.z > a.z || (s.z === a.z && j > idx)
                    if (!above)
                        continue
                    var sr = pageRect(s, page)
                    if (cx >= sr.x && cx <= sr.x + sr.w && cy >= sr.y && cy <= sr.y + sr.h)
                        out.push((b.objectName || b.iconName || "?") + " under " + (s.objectName || "") + " z=" + s.z)
                }
                a = p
            }
        }
        return out
    }

    function checkButtonsOnTop(page, label) {
        var covered = coveredButtons(page)
        check(label + ": no button covered by an item lying on top of it (1.8.0-r1: Flickable over arrow and cog)",
              covered.length === 0, covered.join("; "))
    }

    // Content of the stats page after a pause: clock, altitude, seven rows
    // (walked, to go, + Hm up/down, elapsed, avg speed, time left)
    function checkStatsPage(sp) {
        // Seven rows do not fit a round display in one piece (they scroll
        // there, 1.8.0): the bottom half is logged only
        checkInside(sp, "stats page: labels inside the round display", true)
        var list = byName(sp, "statsList")
        var rows = rowsOf(sp)
        check("stats page: rows in a Flickable, centred and all visible on the square 240 px (nothing to scroll)",
              list !== null && Math.abs(list.contentHeight - 240) < 0.01 && rows.length === 7
              && rows[6].y + rows[6].height + rows[6].parent.y <= 240 && rows[0].parent.y > 0
              && Math.abs(rows[0].parent.x - 24) < 0.6,
              list ? "contentHeight=" + list.contentHeight + " columnY=" + (rows.length ? rows[0].parent.y : "?")
                     + " columnX=" + (rows.length ? rows[0].parent.x : "?")
                     + " lastBottom=" + (rows.length === 7 ? rows[6].y + rows[6].height + rows[6].parent.y : "?") : "no list")
        check("stats page: seven caption/value rows in the order elapsed, walked, to go, + Hm up, + Hm down, avg speed, time left (r2: elapsed first)",
              rows.length === 7 && rows[0].caption === "id-stat-elapsed" && rows[1].caption === "id-stat-walked"
              && rows[2].caption === "id-stat-togo" && rows[3].caption === "id-stat-ascent"
              && rows[4].caption === "id-stat-descent" && rows[5].caption === "id-stat-avgspeed"
              && rows[6].caption === "id-stat-left", "rows=" + rows.length)
        if (rows.length === 7) {
            check("stats: elapsed h:mm (paused value kept)", /^\d+:\d\d h$/.test(rows[0].valueText)
                  && rows[0].valueText === Stats.fmtDuration(root.pausedElapsed), rows[0].valueText)
            // 1.9.0: really walked; the jumps of the test so far were implausible
            check("stats: walked 0.0 km (nothing plausible walked so far)", rows[1].valueText === "0.0 km", rows[1].valueText)
            check("stats: to go 0.2 km (from the projected position once the statistics started)", rows[2].valueText === "0.2 km", rows[2].valueText)
            check("stats: elevation still ahead from the projected position (vertex 2, 630 m): up 70 m / down 80 m",
                  rows[3].valueText === "70 m" && rows[4].valueText === "80 m", rows[3].valueText + " / " + rows[4].valueText)
            check("stats: avg speed = km walked / play time, one decimal, km/h (constant while paused)",
                  rows[5].valueText === Units.fmtSpeed(false, Stats.speedKmh(app.stats, Date.now()))
                  && /^\d+\.\d km\/h$/.test(rows[5].valueText), rows[5].valueText)
            check("stats: time left needs 60 s of data (--)", rows[6].valueText === "--", rows[6].valueText)
        }
        // 1.8.0-r2: the buttons must not be covered by the row list
        checkButtonsOnTop(sp, "stats page")
        var labels = collect(sp, isLabel)
        var hasClock = false, hasAlt = false
        for (var i = 0; i < labels.length; i++) {
            if (/^\d\d:\d\d$/.test(labels[i].text))
                hasClock = true
            if (labels[i].text === "600 m")
                hasAlt = (labels[i].color === app.posColorNoRecv)
        }
        check("stats page: current time", hasClock)
        // Paused while the stats page is opened in the test: the altitude is
        // shown in grey (no current fix since 1.5.2), not green
        check("stats page: altitude shown in grey while paused", hasAlt)
        var aicS = collect(sp, function(o) { return o.objectName === "altitudeIcon" })
        var altS = findLabel(sp, "600 m")
        check("stats page: mountain in front of the altitude",
              aicS.length === 1 && aicS[0].visible === true && altS !== null
              && aicS[0].x >= 0 && aicS[0].x + aicS[0].width <= altS.x + 0.01
              && Math.abs(aicS[0].y + aicS[0].height / 2 - (altS.y + altS.height / 2)) <= 1,
              aicS.length === 1 ? "icon x=" + aicS[0].x.toFixed(1) + " y=" + aicS[0].y.toFixed(1)
                                + " label x=" + (altS ? altS.x.toFixed(1) : "?")
                                + " y=" + (altS ? altS.y.toFixed(1) : "?") : "missing")
    }
}
