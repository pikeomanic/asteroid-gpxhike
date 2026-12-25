import QtQuick
import TestProbe

// Host-test stand-in for QtSensors HrmSensor (the watch's PPG sensor; the
// real type is what asteroid-health and asteroid-skedaddle use too).
// `active` is bound by the app (main.qml: hrSampling) and tells the test
// whether the sensor is switched on. Readings are injected by the harness
// (TestProbe.emitHr) and -- like the real sensor delivers them -- only
// arrive while the sensor is active. `reading` is reassigned to a new
// object on every emission, so the auto-generated readingChanged signal
// fires.
QtObject {
    id: sensor
    property bool active: false
    property int error: 0
    // QHrmSensor::Status: NoContact 0, Unreliable 1, AccuracyLow 2, ...
    property int status: 0
    property var reading: ({ "bpm": 0 })

    function emitReading(bpm) {
        if (!active)
            return false
        reading = { "bpm": bpm }
        return true
    }

    Component.onCompleted: TestProbe.hrSensor = sensor
}
