import QtQuick
import TestProbe

// Host-test stand-in for org.asteroid.controls BorderGestureArea: same
// properties and signals as the real MouseArea based type, plus trigger()
// for the harness (the real one is driven by touch events).
MouseArea {
    id: area

    property bool acceptsRight: false
    property bool acceptsLeft: false
    property bool acceptsDown: false
    property bool acceptsUp: false
    property string gesture: ""
    property int value: 0
    property int max: 0
    property real progress: max > 0 ? Math.abs(value) / max : 0
    property bool active: gesture !== ""

    signal gestureStarted(string gesture)
    signal gestureFinished(string gesture)

    // Delivers a finished gesture as the real type does on release
    function trigger(name) {
        gesture = name
        gestureStarted(name)
        gestureFinished(name)
        gesture = ""
    }

    Component.onCompleted: TestProbe.registerGestureArea(area)
}
