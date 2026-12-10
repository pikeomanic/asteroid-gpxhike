import QtQuick
import TestProbe

// Host-test stand-in for Nemo.Ngf NonGraphicalFeedback: counts play() calls
// (the real one asks the ngfd daemon to run the haptic event).
QtObject {
    property string event: ""
    property bool connected: true
    property int status: 0
    function play() { TestProbe.buzz(event) }
    function pause() {}
    function resume() {}
    function stop() {}
}
