import QtQuick

// Host-test stand-in for LabeledSwitch: toggles on click.
ListRow {
    id: root
    property bool checked: false
    onClicked: checked = !checked
    Switch { anchors.centerIn: parent; width: 48; height: 48; checked: root.checked }
}
