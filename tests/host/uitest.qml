import QtQuick
import TestProbe

// Host smoke test for the real QML UI (main.qml, NavPage.qml,
// TrackCanvas.qml) against the stub modules in tests/host/stubs. Loads the
// copied QML tree produced by run.sh, drives a navigation session (track
// selection, start, stale/fresh/off-track fixes, display off/on, pause) and
// checks the observable state of the app and the stub sources.
// Run with tests/host/run.sh (takes ~30 s because the 10 s check rhythm of
// the off-track alarm is real time).
Item {
    id: root
    width: 240
    height: 240

    property int failures: 0
    property var app: loader.item
    property int step: 0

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
        function setBatteryPolling(on) { polling = on }
        function refreshBattery() {}
        function rescan() {}
        function setResumeFlag(on) { resumeFlag = on }
        function hasResumeFlag() { return false }
        function readTextFile(path) { return root.gpxText }
    }

    function check(name, cond, detail) {
        if (cond) {
            console.log("SMOKE PASS:", name)
        } else {
            failures++
            console.log("SMOKE FAIL:", name, detail !== undefined ? detail : "")
        }
    }

    // The pushed navigation page: the LayerStack is the only Item child of
    // the application root, its last layer is the NavPage.
    function navPage() {
        var stack = app.children[0]
        if (!stack || !stack.layers || stack.layers.length === 0)
            return null
        return stack.layers[stack.layers.length - 1]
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

    // Layout check for the 240x240 round display: the labels in the top half
    // (clock, right column) must keep their top-right corner inside the
    // circle (radius 120 around the center). The two bottom labels keep their
    // 1.2.0 margins on purpose (their box corners hang over the bezel, the
    // glyph ink sits inside) and are only logged.
    function checkGeometry() {
        var nav = navPage()
        var cx = nav.width / 2, cy = nav.height / 2, r = Math.min(nav.width, nav.height) / 2
        var ok = true
        for (var i = 0; i < nav.children.length; i++) {
            var c = nav.children[i]
            if (c.font === undefined || c.text === undefined || c.text === "")
                continue
            var topHalf = (c.y + c.height / 2) < cy
            var cornerX = (c.x + c.width / 2 >= cx) ? c.x + c.width : c.x
            var cornerY = topHalf ? c.y : c.y + c.height
            var d = Math.sqrt((cornerX - cx) * (cornerX - cx) + (cornerY - cy) * (cornerY - cy))
            console.log("SMOKE geometry:", JSON.stringify(c.text), "x=" + c.x.toFixed(1),
                        "y=" + c.y.toFixed(1), "w=" + c.width.toFixed(1), "h=" + c.height.toFixed(1),
                        "fontPx=" + c.font.pixelSize.toFixed(1), "cornerDist=" + d.toFixed(1),
                        topHalf ? "(checked)" : "(info only)")
            if (topHalf && d > r)
                ok = false
        }
        check("top-half label corners inside the round display", ok)
    }

    function next() {
        switch (step++) {
        case 0:
            check("app loaded", app !== null && app.track === null)
            check("battery polling on at start (display on)", gpxFiles.polling === true)
            app.selectTrack({ "name": "Test Track", "path": "/tmp/test.gpx" })
            break
        case 1:
            check("nav page pushed, track parsed", navPage() !== null && app.track !== null
                  && app.track.pointCount === 5)
            checkGeometry()
            check("gps interval 1 s with display on", app.gpsIntervalMs === 1000)
            check("sources inactive before start", TestProbe.positionSource.active === false
                  && TestProbe.satelliteSource.active === false)
            app.startNavigation()
            break
        case 2:
            check("navigating, resume flag set", app.navigating === true && gpxFiles.resumeFlag === true)
            check("position source active at 1 s", TestProbe.positionSource.active === true
                  && TestProbe.positionSource.updateInterval === 1000)
            check("satellite source active with display on", TestProbe.satelliteSource.active === true)
            // Simulate a fatal start error of the geoclue master client
            // (Qt 6: UnknownSourceError = 2) -> the app must recreate the source
            TestProbe.positionSource.sourceError = 2
            break
        case 3:
            check("fatal source error -> source switched off for recreation",
                  app.gpsEnabled === false && TestProbe.positionSource.active === false
                  && app.gpsRestarts === 1, "enabled=" + app.gpsEnabled + " restarts=" + app.gpsRestarts)
            TestProbe.positionSource.sourceError = 0
            runner.interval = 2000
            break
        case 4:
            runner.interval = 300
            check("source recreated after 1.5 s", app.gpsEnabled === true
                  && TestProbe.positionSource.active === true)
            TestProbe.emitFix(50.0005, 7.995, 3600 * 1000)   // 1 h old, ~350 m off track
            break
        case 5:
            check("stale cached fix ignored", app.hasFix === false, "hasFix=" + app.hasFix)
            TestProbe.emitFix(50.0005, 8.0000, 0)           // on the track
            break
        case 6:
            check("fresh fix accepted", app.hasFix === true && app.distanceToTrack < 1,
                  "dist=" + app.distanceToTrack)
            check("alarm armed after on-track fix", app.offTrack.state === 1)
            check("restart counter cleared by a fix", app.gpsRestarts === 0)
            TestProbe.emitFix(50.0100, 8.0000, 0)           // ~1 km off, but < 10 s later
            break
        case 7:
            check("off track within 10 s: throttled, no alarm", TestProbe.buzzCount === 0
                  && app.offTrackAlert === false, "buzz=" + TestProbe.buzzCount)
            runner.interval = 10500
            break
        case 8:
            runner.interval = 900
            TestProbe.emitFix(50.0100, 8.0000, 0)           // evaluated now
            break
        case 9:
            runner.interval = 300
            check("alarm: two buzzes, alert shown", TestProbe.buzzCount === 2 && app.offTrackAlert === true,
                  "buzz=" + TestProbe.buzzCount)
            TestProbe.setDisplayOn(false)
            break
        case 10:
            check("display off -> gps 10 s", app.gpsIntervalMs === 10000
                  && TestProbe.positionSource.updateInterval === 10000)
            check("display off -> satellite source off", TestProbe.satelliteSource.active === false)
            check("display off -> nav page/canvas gated", navPage().displayOn === false
                  && navPage().children[0].repaintEnabled === false)
            check("display off -> battery polling off", gpxFiles.polling === false)
            check("no extra buzz while alerted", TestProbe.buzzCount === 2)
            runner.interval = 10500
            break;
        case 11:
            runner.interval = 300
            TestProbe.emitFix(50.0005, 8.0000, 0)           // back on the track
            break;
        case 12:
            check("back on track: alert cleared, armed", app.offTrackAlert === false && app.offTrack.state === 1)
            app.pauseNavigation()
            break;
        case 13:
            check("paused: sources off, alarm reset, flag cleared", app.navigating === false
                  && TestProbe.positionSource.active === false && app.offTrack.state === 0
                  && gpxFiles.resumeFlag === false)
            TestProbe.setDisplayOn(true)
            app.startNavigation()
            break;
        case 14:
            check("restart: idle until on track", app.offTrack.state === 0)
            TestProbe.emitFix(50.0100, 8.0000, 0)           // off track immediately
            break;
        case 15:
            check("off track at start -> no alarm (never on track)", TestProbe.buzzCount === 2
                  && app.offTrack.state === 0)
            runner.stop()
            console.log(failures === 0 ? "SMOKE ALL PASSED" : "SMOKE " + failures + " FAILED")
            Qt.quit()
            break;
        }
    }
}
