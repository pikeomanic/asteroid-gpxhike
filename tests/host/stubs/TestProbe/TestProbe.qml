pragma Singleton
import QtQuick
import Nemo.Mce

// Test plumbing for the host smoke test: the stub types register their
// instances here, the harness injects GPS fixes / satellites / display state
// and counts vibration requests.
QtObject {
    property var positionSource: null
    property var satelliteSource: null
    property var hrSensor: null
    property int buzzCount: 0
    // BorderGestureArea stubs register here; the harness triggers the one
    // with acceptsLeft (the NavPage's swipe-to-stats area).
    property var gestureAreas: []

    function registerGestureArea(area) {
        gestureAreas.push(area)
        gestureAreas = gestureAreas
    }

    // Delivers a "left" swipe as the real border gesture area does
    function swipeLeft() {
        for (var i = 0; i < gestureAreas.length; i++)
            if (gestureAreas[i].acceptsLeft)
                gestureAreas[i].trigger("left")
    }

    function buzz(event) {
        buzzCount++
        console.log("SMOKE buzz (" + event + ") #" + buzzCount)
    }

    // ageMs: how old the fix is (0 = fresh); simulates the plugin's replayed
    // cached position when > 0. acc: horizontal accuracy in meters (NaN =
    // the receiver reports none, i.e. no evidence). courseDeg/speedMps: the
    // receiver's course over ground and speed (geoclue Velocity interface;
    // omitted = not delivered, directionValid/speedValid false).
    // Mirrors Qt 6: the `coordinate` value type has NO altitudeValid
    // property (only latitude, longitude, altitude, isValid) -- reading it
    // yields undefined. `altitudeValid` exists on the Position object only.
    // (Until 12.12. this stub wrongly carried it on the coordinate, which
    // hid an app bug that kept the height from ever showing.)
    // The timestamp has whole seconds like the real plugin delivers them
    // (QtPositioning: fromSecsSinceEpoch); `ageMs` negative = a stamp AHEAD
    // of the system clock (the HAL's zone clock, fixstamp.js).
    function emitFix(lat, lon, ageMs, alt, altValid, acc, courseDeg, speedMps) {
        var src = positionSource
        if (!src)
            return
        var a = alt === undefined ? NaN : alt
        var course = courseDeg === undefined ? NaN : courseDeg
        var speed = speedMps === undefined ? NaN : speedMps
        // A real receiver delivers the satellite picture with every fix
        // (evidence check, fixevidence.js): keep it alive.
        if (satInView > 0)
            emitSats(satInView, satUsable)
        src.position = {
            "coordinate": { "isValid": isFinite(lat) && isFinite(lon),
                            "latitude": lat, "longitude": lon,
                            "altitude": a },
            "altitudeValid": altValid === undefined ? isFinite(a) : altValid,
            "timestamp": new Date(Math.floor((Date.now() - (ageMs || 0)) / 1000) * 1000),
            "horizontalAccuracy": acc === undefined ? 5 : acc,
            "direction": course,
            "directionValid": isFinite(course),
            "speed": speed,
            "speedValid": isFinite(speed)
        }
    }

    // Satellites for the evidence check (fixevidence.js): `usable` of the
    // `inView` satellites have a strong signal (the receiver's "in use"
    // list gets exactly those), the rest none or a trace. The signals
    // jitter from update to update like a tracking receiver's; with
    // satFrozen the identical picture is replayed (indoors the MTK HAL
    // reported 1/12 unchanged for two hours). inView 0 replays nothing and
    // keeps the last picture: that is the plugin's "empty list" gap.
    property int satInView: 0
    property int satUsable: 0
    property bool satFrozen: false
    property int satTick: 0

    function emitSats(inView, usable) {
        if (inView > 0) {
            satInView = inView
            satUsable = usable
        }
        var v = [], u = []
        var tick = satFrozen ? 0 : (++satTick % 3)
        for (var i = 0; i < satInView; i++) {
            var strong = i < satUsable
            v.push({ "signalStrength": strong ? (satFrozen ? 40 : 34 + tick) : (i % 2 ? 6 : 0) })
        }
        for (var j = 0; j < satUsable; j++)
            u.push(v[j])
        if (inView === 0) {
            // the gap: empty lists, the app keeps its last picture
            satelliteSource.satellitesInView = []
            satelliteSource.satellitesInUse = []
        } else {
            satelliteSource.satellitesInView = v
            satelliteSource.satellitesInUse = u
        }
    }

    function setDisplayOn(on) {
        MceSim.display.state = on ? 1 : 0
    }

    // Delivers a heart rate reading (bpm; 0 = no skin contact, as the
    // sensor reports it when the watch is not worn). Returns false when
    // the app has the sensor switched off: the real one is silent then.
    function emitHr(bpm) {
        return hrSensor ? hrSensor.emitReading(bpm) : false
    }
}
