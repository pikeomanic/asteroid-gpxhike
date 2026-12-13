import QtQuick
import TestProbe

// Host-test stand-in for QtPositioning PositionSource. Fixes are injected by
// the test harness (TestProbe.emitFix); position is a plain JS object with
// the members main.qml reads, and every injected fix is a new object so the
// auto-generated positionChanged signal fires.
QtObject {
    id: src
    property string name: ""
    property int updateInterval: 0
    property bool active: false
    property int preferredPositioningMethods: 0
    property bool valid: active
    property int sourceError: 0
    property var position: {
        // coordinate mirrors the real QML value type (no altitudeValid);
        // altitudeValid lives on the Position object. So do the course and
        // the speed of the receiver (geoclue Velocity interface), which the
        // real Position type exposes as direction/directionValid and
        // speed/speedValid (Qt 6: both NaN resp. false when not delivered).
        "coordinate": { "isValid": false, "latitude": NaN, "longitude": NaN,
                        "altitude": NaN },
        "altitudeValid": false,
        "timestamp": new Date(0),
        "horizontalAccuracy": NaN,
        "direction": NaN,
        "directionValid": false,
        "speed": NaN,
        "speedValid": false
    }
    Component.onCompleted: TestProbe.positionSource = src
}
