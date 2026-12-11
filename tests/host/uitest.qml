import QtQuick
import TestProbe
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
        property bool resumeFlag: false
        // QSettings stand-in
        property var settings: ({})
        function setBatteryPolling(on) { polling = on }
        function refreshBattery() {}
        function rescan() {}
        function setResumeFlag(on) { resumeFlag = on }
        function hasResumeFlag() { return false }
        function readTextFile(path) { return root.gpxText }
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
    function findLabel(item, text) {
        var all = collect(item, isLabel)
        for (var i = 0; i < all.length; i++)
            if (all[i].text === text)
                return all[i]
        return null
    }

    Loader {
        id: loader
        anchors.fill: parent
        source: "qml/main.qml"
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
            check("gps interval 1 s with display on", app.gpsIntervalMs === 1000)
            check("sources inactive before start", TestProbe.positionSource.active === false
                  && TestProbe.satelliteSource.active === false)
            check("track lengths: 2 segments with connector (~264 m)",
                  app.trackLengths.total > 262 && app.trackLengths.total < 266,
                  "total=" + (app.trackLengths ? app.trackLengths.total.toFixed(1) : "n/a"))
            check("top row: forward arrow next to the clock",
                  collect(navPage(), function(o) { return o.iconName === "ios-arrow-forward" }).length === 1)
            check("status block: font l(6.5) = 15.6 px", findLabel(navPage(), "77 %") !== null
                  && Math.abs(findLabel(navPage(), "77 %").font.pixelSize - 15.6) < 0.6, "px=" + (findLabel(navPage(), "77 %") ? findLabel(navPage(), "77 %").font.pixelSize : -1))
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
            check("navigating, resume flag set", app.navigating === true && gpxFiles.resumeFlag === true)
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
                  && TestProbe.positionSource.updateInterval === 1000)
            check("satellite source active with display on", TestProbe.satelliteSource.active === true)
            TestProbe.emitFix(50.0005, 7.995, 3600 * 1000)   // 1 h old, ~350 m off track
            break
        case 8:
            check("stale cached fix ignored", app.hasFix === false, "hasFix=" + app.hasFix)
            TestProbe.emitSats(6, 4)
            TestProbe.emitFix(50.0005, 8.0000, 0, 612.3, true)   // on the track, with altitude
            runner.interval = 900
            break
        case 9:
            check("fresh fix accepted", app.hasFix === true && app.distanceToTrack < 1,
                  "dist=" + app.distanceToTrack)
            check("alarm armed after on-track fix", app.offTrack.state === 1)
            check("restart counter cleared by a fix", app.gpsRestarts === 0)
            check("position dot green on track (canvas bound)", app.positionColor === app.posColorOnTrack
                  && canvas().userColor === app.posColorOnTrack)
            check("SAT label: in use / in view, green with a reliable fix",
                  findLabel(navPage(), "SAT 4/6") !== null && findLabel(navPage(), "SAT 4/6").visible
                  && findLabel(navPage(), "SAT 4/6").color === app.posColorOnTrack)
            check("altitude current: remembered, label green", Math.abs(app.lastAltitude - 612.3) < 0.01
                  && app.altitudeCurrent === true && findLabel(navPage(), "612 m") !== null
                  && findLabel(navPage(), "612 m").color === app.posColorOnTrack)
            check("stats started at the first on-track fix (startAlong = nearest leg position, 55.6 m)",
                  app.stats.started === true && Math.abs(app.stats.startAlong - 55.6) < 0.5
                  && Math.abs(app.stats.walkedM) < 0.01, "startAlong=" + app.stats.startAlong)
            check("stats: ~208 m to go (264 total - 56 along)", Stats.remaining(app.stats, app.trackLengths.total) > 205
                  && Stats.remaining(app.stats, app.trackLengths.total) < 220,
                  "rem=" + Stats.remaining(app.stats, app.trackLengths.total).toFixed(1))
            TestProbe.emitFix(50.0005, lonNear, 0, 612.3, true)  // 12 m beside the track
            runner.interval = 900
            break
        case 10:
            check("position dot yellow 10-15 m beside the track", app.distanceToTrack > 10
                  && app.distanceToTrack < 15 && app.positionColor === app.posColorNear
                  && canvas().userColor === app.posColorNear, "dist=" + app.distanceToTrack.toFixed(1))
            check("distance label: whole metres, colour of the dot",
                  findLabel(navPage(), "12 m") !== null && findLabel(navPage(), "12 m").color === app.posColorNear)
            check("stats: 12 m below the dead band, nothing counted",
                  Math.abs(app.stats.walkedM) < 0.01, "walked=" + app.stats.walkedM)
            TestProbe.emitSats(3, 0)                               // reception lost
            TestProbe.emitFix(50.0005, lonNear, 0, undefined, undefined, NaN)   // no accuracy = no evidence
            runner.interval = 900
            break
        case 11:
            check("position dot grey without evidence (no accuracy)", app.positionColor === app.posColorNoRecv
                  && app.fixReliable === false
                  && canvas().userColor === app.posColorNoRecv)
            check("altitude stale: last value kept, label grey", app.altitudeCurrent === false
                  && Math.abs(app.lastAltitude - 612.3) < 0.01
                  && findLabel(navPage(), "612 m") !== null && findLabel(navPage(), "612 m").color === app.posColorNoRecv)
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
            check("elapsed counts play time since the first on-track fix",
                  Stats.elapsed(app.stats, Date.now()) > 8000, "elapsed=" + Stats.elapsed(app.stats, Date.now()))
            // Short display-off phases keep the 1 s rate (no GNSS engine
            // reconfiguration on every wrist movement)
            TestProbe.setDisplayOn(false)
            check("display off: gps stays 1 s right away", app.gpsIntervalMs === 1000)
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
            check("no extra buzz while alerted", TestProbe.buzzCount === 2)
            check("stats record persisted on display-off", typeof gpxFiles.settings["hikeStats"] === "string"
                  && gpxFiles.settings["hikeStats"].indexOf("walkedM") > 0)
            runner.interval = 10500
            break
        case 16:
            runner.interval = 300
            TestProbe.setDisplayOn(true)
            app.fixTimeoutOverrideMs = 0
            TestProbe.emitFix(50.0005, 8.0000, 0, 612.3, true)   // back on the track
            break
        case 17:
            check("back on track: alert cleared, armed", app.offTrackAlert === false && app.offTrack.state === 1)
            check("position dot green again", app.positionColor === app.posColorOnTrack)
            check("fix back: timeout cleared, SAT green again",
                  app.fixTimedOut === false && app.fixReliable === true
                  && findLabel(navPage(), "SAT 4/6").color === app.posColorOnTrack)
            check("stats: walking back counts too (2 x ~56 m)", app.stats.walkedM > 100 && app.stats.walkedM < 125,
                  "walked=" + app.stats.walkedM.toFixed(1))
            app.pauseNavigation()
            break
        case 18:
            check("paused: sources off, alarm reset, flag cleared", app.navigating === false
                  && TestProbe.positionSource.active === false && app.offTrack.state === 0
                  && gpxFiles.resumeFlag === false)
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
            topLayer().pop()                // swipe back
            break
        case 20:
            check("back on the navigation page", stack().layers.length === 1 && topLayer() === navPage()
                  && navPage().covered === false && canvas().repaintEnabled === true
                  && app.rightIndicVisible === true)
            TestProbe.swipeLeft()           // the gesture works as well
            break
        case 21:
            check("swipe left opens the stats page too", stack().layers.length === 2
                  && topLayer() !== navPage())
            topLayer().pop()
            break
        case 22:
            navPage().pop()                 // back to the track list (leaves the hike)
            break
        case 23:
            check("left the nav page: track gone, mesh animates, stats record cleared", app.track === null
                  && app.flatMesh.animated === true && app.rightIndicVisible === false
                  && gpxFiles.settings["hikeStats"] === "")
            app.selectTrack({ "name": "Test Track", "path": "/tmp/test.gpx" })
            runner.interval = 1000            // the zoom Behaviour animates back to the overview
            break
        case 24:
            runner.interval = 300
            check("(re)loaded track: whole track visible, zoom back to automatic",
                  app.zoomManual === false && app.zoomFar === false
                  && Math.abs(app.viewRadius - app.overview.radius) < 0.5,
                  "r=" + app.viewRadius.toFixed(1) + " overview=" + app.overview.radius.toFixed(1))
            check("stats start anew for the new hike", app.stats.started === false)
            // A record of a hike that was interrupted (app killed) is restored...
            gpxFiles.setSetting("hikeStats", JSON.stringify({
                "trackPath": "/tmp/test.gpx", "savedAtMs": Date.now(),
                "stats": { "started": true, "progress": 100, "refProgress": 100,
                           "walkedM": 1234, "elapsedMs": 3600000 } }))
            app.restoreStats("/tmp/test.gpx")
            check("interrupted hike restored (as paused)", app.stats.started === true
                  && Math.abs(app.stats.walkedM - 1234) < 0.01 && app.stats.elapsedMs === 3600000
                  && !isFinite(app.stats.playSinceMs))
            // ...but not for another track or when it is older than 12 h
            app.restoreStats("/tmp/other.gpx")
            check("record of another track ignored", app.stats.started === false)
            gpxFiles.setSetting("hikeStats", JSON.stringify({
                "trackPath": "/tmp/test.gpx", "savedAtMs": Date.now() - 13 * 3600 * 1000,
                "stats": { "started": true, "walkedM": 5, "elapsedMs": 5 } }))
            app.restoreStats("/tmp/test.gpx")
            check("record older than 12 h ignored", app.stats.started === false)
            gpxFiles.setSetting("hikeStats", "")
            app.startNavigation()
            break
        case 25:
            check("restart: idle until on track", app.offTrack.state === 0)
            TestProbe.emitFix(50.0100, 8.0000, 0)                // off track immediately
            break
        case 26:
            check("off track at start -> no alarm (never on track)", TestProbe.buzzCount === 2
                  && app.offTrack.state === 0 && app.stats.started === false)
            // fixes need >= 800 ms spacing: the on-track fix comes via lateFix
            lateFix.fixLat = 50.0005; lateFix.fixLon = 8.0000; lateFix.fixAcc = undefined
            lateFix.restart()
            runner.interval = 12000                 // 1.5 s after the late fix
            break
        case 27:
            check("armed again for the evidence checks", app.offTrack.state === 1,
                  "state=" + app.offTrack.state)
            TestProbe.emitFix(50.0100, 8.0000, 0, undefined, undefined, NaN)   // 1 km off, NO accuracy
            runner.interval = 1100
            break
        case 28:
            check("fix without accuracy: no alarm, dot grey, no distance",
                  TestProbe.buzzCount === 2 && app.offTrackAlert === false && app.offTrack.state === 1
                  && app.positionColor === app.posColorNoRecv && !isFinite(app.distanceToTrack),
                  "buzz=" + TestProbe.buzzCount + " dist=" + app.distanceToTrack)
            TestProbe.emitFix(50.0099, 8.0000, 0, undefined, undefined, 80)   // coarse (80 m)
            runner.interval = 1100
            break
        case 29:
            check("fix with 80 m accuracy: no alarm", TestProbe.buzzCount === 2 && app.offTrack.state === 1)
            TestProbe.emitFix(50.0005, 8.000279, 0, undefined, undefined, 40)   // 20 m EAST of the track, 40 m accuracy
            runner.interval = 1100
            break
        case 30:
            check("20 m off with 40 m accuracy: no alarm (error circle), distance shown",
                  TestProbe.buzzCount === 2 && app.offTrack.state === 1
                  && isFinite(app.distanceToTrack) && app.distanceToTrack > 15 && app.distanceToTrack < 25,
                  "dist=" + app.distanceToTrack)
            // the alarm is evaluated at most every 10 s: wait, then go clearly off
            runner.interval = 10500
            break
        case 31:
            TestProbe.emitFix(50.0005, 8.001255, 0, undefined, undefined, 8)    // ~90 m EAST, 8 m accuracy
            runner.interval = 1100
            break
        case 32:
            check("90 m off with 8 m accuracy after > 10 s: alarm", TestProbe.buzzCount === 4
                  && app.offTrackAlert === true && app.offTrack.state === 2, "buzz=" + TestProbe.buzzCount)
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
            if (labels[i].text === "612 m")
                hasAlt = (labels[i].color === app.posColorOnTrack)
        }
        check("stats page: current time", hasClock)
        check("stats page: altitude shown in green", hasAlt)
    }
}
