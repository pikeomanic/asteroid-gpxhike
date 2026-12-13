import QtQuick

// Host-test stand-in for OptionCycler: cycles through valueArray on click.
ListRow {
    id: root
    property var valueArray: []
    property string currentValue: ""
    property int valueFontSize: 14
    signal valueChanged(string value)
    onClicked: {
        var i = valueArray.indexOf(currentValue)
        valueChanged(valueArray[(i + 1) % valueArray.length])
    }
}
