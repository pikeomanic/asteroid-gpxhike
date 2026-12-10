import QtQuick

// Host-test stand-in for the asteroidapp Application type: just the
// surface used by main.qml (colors, indicators, gesture override flag) plus
// a FlatMesh-like child so that main.qml's findFlatMesh() is exercised.
Item {
    id: app
    property color centerColor: "#000000"
    property color outerColor: "#000000"
    property bool rightIndicVisible: false
    property bool leftIndicVisible: true
    property bool overridesSystemGestures: false
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    function setOverridesSystemGestures(on) { overridesSystemGestures = on }

    // FlatMesh stand-in (the real one animates while visible)
    Item {
        objectName: "flatMesh"
        property bool animated: true
        property color centerColor: app.centerColor
    }
}
