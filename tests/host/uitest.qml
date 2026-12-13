import QtQuick
import TestProbe
import "qml"
import "qml/stats.js" as Stats

// Host smoke test for the real QML UI (main.qml, NavPage.qml, StatsPage.qml,
// TrackCanvas.qml) against the stub modules in tests/host/stubs. Loads the
// copied QML tree produced by run.sh, drives a navigation session (track
// selection, zoom toggle, start, stale/fresh/off-track fixes, dot colours,
// altitude, statistics, stats page, display off/on, pause) and checks the
// observable state of the app and the stub sources.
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

    property string gpxText:
        '<?xml version="1.0" encoding="UTF-8"?>' +
        '<gpx version="1.1" creator="test">' +
        '<trk><name>Test Track</name><trkseg>' +
        '<trkpt lat="50.0000" lon="8.0000"></trkpt>' +
        '<trkpt lat="50.0005" lon="8.0000"></trkpt>' +
        '<trkpt lat="50.0010" lon="8.0000"></trkpt>' +
        '</trkseg><trkseg>' +
        '<trkpt lat="50.0000" lon="8.0005"></trkpt>' +
        '<trkpt lat="50.0000" lon="8.0010"></trkpt>' +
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
        function setBatteryPolling(on) { polling = on }
        function refreshBattery() {}
        function rescan() {}
        function readTextFile(path) { return path.indexOf("/missing/") === 0 ? "" : root.gpxText }
        function settingValue(key, def) { return settings[key] !== undefined ? settings[key] : def }
        function setSetting(key, value) { var s = settings; s[key] = value; settings = ({}) ; settings = s }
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
            check("top row: forward arrow next to the clock",
                  collect(navPage(), function(o) { return o.iconName === "ios-arrow-forward" }).length === 1)
            check("status block: font l(6.5) = 15.6 px", findLabel(navPage(), "77 %") !== null
                  && Math.abs(findLabel(navPage(), "77 %").font.pixelSize - 15.6) < 0.6, "px=" + (findLabel(navPage(), "77 %") ? findLabel(navPage(), "77 %").font.pixelSize : -1))
            // Course-up mapping of the canvas (1.4.13) on an isolated copy
            courseUpChecks()
            check("app: no course yet -> map north-up", isNaN(app.course) && isNaN(canvas().rotationDeg)
                  && canvas().courseUp === false)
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
            break
        case 5:
            runner.interval = 300
            check("automatic zoom never closer than 50 m", Math.abs(app.viewRadius - 50) < 0.5,
                  "r=" + app.viewRadius)
            app.zoomManual = true          // back to the toggle's state (50 m)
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
            check("stats: 12 m below the dead band, nothing counted",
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
            check("stats: walked ~56 m to the end of segment 1",
                  app.stats.walkedM > 50 && app.stats.walkedM < 62, "walked=" + app.stats.walkedM.toFixed(1))
            check("stats: ~157 m to go from the segment end",
                  Stats.remaining(app.stats, app.trackLengths.total) > 150
                  && Stats.remaining(app.stats, app.trackLengths.total) < 165)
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
            check("fix back: timeout cleared, SAT green again",
                  app.fixTimedOut === false && app.fixReliable === true
                  && findLabel(navPage(), "SAT 4/6").color === app.posColorOnTrack)
            check("stats: walking back counts too (2 x ~56 m)", app.stats.walkedM > 100 && app.stats.walkedM < 125,
                  "walked=" + app.stats.walkedM.toFixed(1))
            app.pauseNavigation()
            break
        case 18:
            check("paused: sources off, alarm reset", app.navigating === false
                  && TestProbe.positionSource.active === false && app.offTrack.state === 0)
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
            byName(sp0, "unitRow").clicked()            // m / km -> yd / mi
            break
        case 21:
            check("unit cycled to yd / mi: draft differs, save enabled, saved settings untouched",
                  topLayer().unit === "imperial" && byName(topLayer(), "unitRow").currentValue === "yd / mi"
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
            byName(topLayer(), "unitRow").clicked()            // yd / mi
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
            check("reopened after saving: the saved values (yd / mi, hr on -> rows enabled, 41 years)",
                  topLayer().unit === "imperial" && byName(topLayer(), "unitRow").currentValue === "yd / mi"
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
            // Tapping the hike's track in the list (the list's handler
            // continues the hike from the record)
            selectPage().selectRequested({ "name": "Test Track", "path": "/tmp/test.gpx" })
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
                  && app.stats.walkedM > 100 && app.stats.elapsedMs > 15000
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
                  && sp.walkedText === Stats.fmtKm(root.walkedBefore),
                  sp.durationText + " " + sp.walkedText + " (walked " + root.walkedBefore.toFixed(0) + " m)")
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
            runner.stop()
            console.log(failures === 0 ? "SMOKE ALL PASSED" : "SMOKE " + failures + " FAILED")
            Qt.quit()
            break;
        }
    }

    // Content of the stats page after a pause: clock, altitude, four rows
    function checkStatsPage(sp) {
        checkInside(sp, "stats page: labels inside the round display", false)
        var rows = collect(sp, function(o) { return o.valueText !== undefined })
        check("stats page: four caption/value rows", rows.length === 4, "rows=" + rows.length)
        if (rows.length === 4) {
            check("stats: walked 0.1 km", rows[0].valueText === "0.1 km", rows[0].valueText)
            check("stats: to go 0.2 km", rows[1].valueText === "0.2 km", rows[1].valueText)
            check("stats: elapsed h:mm (paused value kept)", /^\d+:\d\d h$/.test(rows[2].valueText)
                  && rows[2].valueText === Stats.fmtDuration(root.pausedElapsed), rows[2].valueText)
            check("stats: time left needs 60 s of data (--)", rows[3].valueText === "--", rows[3].valueText)
        }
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
