import QtQuick

// Host-test stand-in for the asteroidapp Application type: just the
// surface used by main.qml (colors, gesture override flag).
Item {
    property color centerColor: "#000000"
    property color outerColor: "#000000"
    property bool overridesSystemGestures: false
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    function setOverridesSystemGestures(on) { overridesSystemGestures = on }
}
