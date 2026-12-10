pragma Singleton
import QtQuick

// Host-test stand-in for org.asteroid.controls Dims: same percent-based
// scaling as the real singleton, but relative to a fixed 240 px (the offscreen
// Qt platform reports an 800x800 screen, the watch has 240x240).
QtObject {
    readonly property real screenSize: 240
    function w(number) { return (number / 100) * screenSize }
    function h(number) { return (number / 100) * screenSize }
    function l(number) { return (number / 100) * screenSize }
    property real iconButtonMargin: l(3)
    property real defaultFontSize: l(7)
}
