import QtQuick
import "."

// Host-test stand-in: a clickable icon (the real one sizes itself via Dims).
MouseArea {
    id: button
    property alias iconName: icon.name
    property color iconColor: "#ffffff"
    width: 48
    height: 48
    Icon {
        id: icon
        anchors.fill: parent
    }
}
