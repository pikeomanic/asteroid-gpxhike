import QtQuick
import "."

// Host-test stand-in for Nemo.Mce MceBatteryLevel: percent + change signal.
QtObject {
    property int percent: 100
    Component.onCompleted: MceSim.battery = this
}
