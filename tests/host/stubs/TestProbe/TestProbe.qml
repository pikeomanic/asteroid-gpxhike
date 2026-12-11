pragma Singleton
import QtQuick
import Nemo.Mce

// Test plumbing for the host smoke test: the stub types register their
// instances here, the harness injects GPS fixes / satellites / display state
// and counts vibration requests.
QtObject {
    property var positionSource: null
    property var satelliteSource: null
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
    // the receiver reports none, i.e. no evidence).
    function emitFix(lat, lon, ageMs, alt, altValid, acc) {
        var src = positionSource
        if (!src)
            return
        src.position = {
            "coordinate": { "isValid": isFinite(lat) && isFinite(lon),
                            "latitude": lat, "longitude": lon,
                            "altitude": alt === undefined ? NaN : alt,
                            "altitudeValid": altValid === undefined ? false : altValid },
            "timestamp": new Date(Date.now() - (ageMs || 0)),
            "horizontalAccuracy": acc === undefined ? 5 : acc
        }
    }

    function emitSats(inView, inUse) {
        var v = [], u = []
        for (var i = 0; i < inView; i++) v.push({})
        for (var j = 0; j < inUse; j++) u.push({})
        satelliteSource.satellitesInView = v
        satelliteSource.satellitesInUse = u
    }

    function setDisplayOn(on) {
        MceSim.display.state = on ? 1 : 0
    }
}
