pragma Singleton
import QtQuick

// Host-test stand-in for org.asteroid.utils DeviceSpecs (pike: round).
QtObject {
    property bool hasRoundScreen: true
    property int flatTireHeight: 0
    property real borderGestureWidth: 0.1
    property string machineName: "pike"
}
