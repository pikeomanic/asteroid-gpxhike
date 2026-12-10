pragma Singleton
import QtQuick

// Registry so the test harness can reach the MceDisplay/MceBatteryLevel
// instances created by main.qml/NavPage (ids are not visible from outside).
QtObject {
    property var display: null
    property var battery: null
}
