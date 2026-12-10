import QtQuick
import TestProbe

// Host-test stand-in for QtPositioning SatelliteSource.
QtObject {
    id: src
    property string name: ""
    property bool active: false
    property int updateInterval: 0
    property bool valid: active
    property int sourceError: 0
    property var satellitesInView: []
    property var satellitesInUse: []
    Component.onCompleted: TestProbe.satelliteSource = src
}
