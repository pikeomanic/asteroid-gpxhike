import QtQuick

// Host-test stand-in for IntSelector: value between min and max in steps of
// stepSize; the harness drives it with increment()/decrement() (the real
// control has -/+ buttons and a scrubber).
ListRow {
    id: root
    property int min: 0
    property int max: 100
    property int stepSize: 10
    property string unitMarker: "%"
    property int value: 0
    property bool valueLabelVisible: true
    function increment() { root.value = Math.min(max, root.value + stepSize) }
    function decrement() { root.value = Math.max(min, root.value - stepSize) }
    Label { objectName: (root.objectName ? root.objectName : "selector") + "Value"; anchors.centerIn: parent; text: root.value + root.unitMarker }
}
