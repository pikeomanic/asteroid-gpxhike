import QtQuick
import "."

// Host-test stand-in for Nemo.Mce MceDisplay. The real enum
// MceDisplay.DisplayOn is replaced by the literal 1 in the copied QML
// sources (see run.sh): state 1 = on, 0 = off.
QtObject {
    property bool valid: true
    property int state: 1
    Component.onCompleted: MceSim.display = this
}
