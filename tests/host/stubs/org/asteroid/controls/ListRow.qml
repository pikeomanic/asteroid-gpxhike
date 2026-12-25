import QtQuick

// Host-test stand-in for ListRow: label on the left (wraps, starts at the
// row margin like the real row), optional action slot on the right, click
// signal, enabled/opacity like the real row.
Item {
    id: root
    property alias text: label.text
    property Component actionComponent: null
    property alias actionArea: actionLoader
    property int labelFontSize: 12
    property int iconSize: 48
    // Like the real row: the action slot is iconSize + padding on each side
    property int actionSlotPadding: Dims.l(6)
    default property alias content: label.data
    signal clicked()
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    Label {
        id: label
        anchors {
            left: parent.left
            leftMargin: Dims.w(15)
            right: actionLoader.left
            top: parent.top
            bottom: parent.bottom
        }
        wrapMode: Text.Wrap
    }
    Loader { id: actionLoader; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: root.iconSize + 2 * root.actionSlotPadding; height: root.iconSize }
    MouseArea { anchors.fill: parent; enabled: root.enabled; onClicked: root.clicked() }
}
