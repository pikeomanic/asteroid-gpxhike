/*
 * Copyright (C) 2026 Heino Schneider <Pikeomanic@users.noreply.github.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import QtQuick
import org.asteroid.controls
import org.asteroid.utils

// Detail screen of a track (2.1.0, user's wish): a tap on the track list no
// longer loads the track at once but opens this page one layer to the
// right. More room than a list row: the file name up to two lines, below
// it the total length of the track ("Gesamtstrecke", main.qml parses the
// file once the page has slid in), the "reverse" switch (the track is
// walked the other way round -- per track, it moved here from the list),
// and "Tour starten" at the bottom, which loads the track and shows the
// map (the navigation page takes the place of this page on the stack, so
// the back gesture of the map leads to the track list as before).
// Back to the list: the arrow top left or the usual swipe from the right
// edge (the LayerStack pops the page itself). Top right the trash icon:
// the delete question comes as a modal overlay (QuestionOverlay.qml, like
// on the list); "Ja" deletes the file and returns to the list, "Nein"
// keeps the page. The track of a running hike: the direction belongs to
// the hike (switch locked, shows the hike's direction) and the file is
// not deleted (toast, see main.qml); "Tour starten" continues the hike.
Item {
    id: page

    // Set by the LayerStack like for every layer
    property int depth
    property var pop

    // The track: { name, path } (main.qml: detailFile)
    property var trackFile: null
    // Total length of the track, ready-made (main.qml: units.js, m / km
    // or ft / mi); "--" until it is computed or without a readable file
    property string distanceText: "--"
    // "reverse": this track is loaded the other way round (main.qml:
    // reverseTracks, remembered per track for the session)
    property bool reverse: false
    // The track of a running hike: the direction was fixed with the
    // hike's start -- the switch shows it and takes no taps
    property bool reverseLocked: false
    property bool hikeReverse: false
    // Non-empty: modal question over the page ("delete the track?")
    property string question: ""
    // Loading problems as a dismissible toast (main.qml: loadError)
    property string errorText: ""

    signal startRequested()
    signal deleteRequested()
    signal reverseToggled(bool on)
    signal yes()
    signal no()
    signal dismissError()

    readonly property color colorGrey: "#9a9a9a"

    // Margins that keep the controls inside the bezel on round screens
    // (like the navigation page's top row)
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin
    readonly property real sideMargin: DeviceSpecs.hasRoundScreen ? Dims.w(10) : Dims.w(5)

    // Back arrow: to the track list without the edge swipe
    IconButton {
        id: backButton
        objectName: "backButton"
        iconName: "ios-arrow-back"
        anchors {
            top: parent.top
            left: parent.left
            margins: page.cornerMargin
        }
        onClicked: {
            if (page.pop)
                page.pop()
        }
    }

    // Trash: asks whether to delete the file (overlay below). Full
    // IconButton size (48 px) for the touch area, at the back arrow's
    // place of the right side, so the two look level.
    IconButton {
        id: deleteButton
        objectName: "deleteButton"
        iconName: "ios-trash-outline"
        anchors {
            top: parent.top
            right: parent.right
            margins: page.cornerMargin
        }
        onClicked: page.deleteRequested()
    }

    // The file name: a block of two lines below the two buttons (a short
    // name sits centred in it, so the rest of the page does not move)
    Label {
        id: nameLabel
        objectName: "nameLabel"
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: page.cornerMargin + backButton.height + Dims.h(1)
            leftMargin: page.sideMargin
            rightMargin: page.sideMargin
        }
        height: Dims.l(16)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        maximumLineCount: 2
        font.pixelSize: Dims.l(6.5)
        font.bold: true
        color: "#ffffff"
        text: page.trackFile ? page.trackFile.name : ""
    }

    // Total length of the track: small caption, large value
    Label {
        id: distanceCaption
        objectName: "distanceCaption"
        anchors {
            top: nameLabel.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(0.5)
        }
        font.pixelSize: Dims.l(5)
        color: page.colorGrey
        //% "Total distance"
        text: qsTrId("id-detail-distance")
    }
    Label {
        id: distanceLabel
        objectName: "distanceLabel"
        anchors {
            top: distanceCaption.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(0.5)
        }
        font.pixelSize: Dims.l(10)
        font.bold: true
        color: "#ffffff"
        text: page.distanceText
    }

    // "reverse": this track the other way round. Locked while a hike runs
    // on this track (then it shows the hike's direction); the row only
    // reports what the user set, not what the binding hands over.
    LabeledSwitch {
        id: reverseRow
        objectName: "reverseRow"
        anchors {
            top: distanceLabel.bottom
            left: parent.left
            right: parent.right
            topMargin: Dims.h(1.5)
        }
        height: Dims.l(12)
        iconSize: Dims.l(11)
        actionSlotPadding: Dims.l(4)
        labelFontSize: Dims.l(6)
        //% "reverse"
        text: qsTrId("id-reverse")
        checked: page.reverseLocked ? page.hikeReverse : page.reverse
        enabled: !page.reverseLocked
        opacity: page.reverseLocked ? 0.5 : 1.0
        onCheckedChanged: {
            if (!page.reverseLocked && checked !== page.reverse)
                page.reverseToggled(checked)
        }
    }

    // "Tour starten": loads the track and shows the map (main.qml:
    // startFromDetails -- the page makes room for the navigation page)
    TextButton {
        id: startButton
        objectName: "startButton"
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Dims.h(6)
        }
        width: Dims.w(42)
        //% "Start tour"
        text: qsTrId("id-start-tour")
        onClicked: page.startRequested()
    }

    // Loading errors (unreadable GPX, the track of the running hike is
    // not deleted) as a dismissible toast, like on the list
    Rectangle {
        id: errorToast
        objectName: "errorToast"
        anchors.centerIn: parent
        width: parent.width * 0.86
        height: Math.max(errorLabel.implicitHeight + Dims.h(8), Dims.h(20))
        radius: Dims.l(6)
        color: "#cc202020"
        opacity: page.errorText !== "" ? 1 : 0
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: 200 } }

        Label {
            id: errorLabel
            objectName: "errorLabel"
            anchors.centerIn: parent
            width: parent.width - Dims.w(10)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            font.pixelSize: Dims.l(5)
            color: "#ff7a70"
            text: page.errorText
        }

        MouseArea {
            anchors.fill: parent
            onClicked: page.dismissError()
        }
    }

    // Modal question ("delete the track?"), above everything else
    QuestionOverlay {
        id: questionOverlay
        objectName: "questionOverlay"
        anchors.fill: parent
        visible: page.question !== ""
        text: page.question
        //% "Yes"
        yesText: qsTrId("id-yes")
        //% "No"
        noText: qsTrId("id-no")
        onYes: page.yes()
        onNo: page.no()
    }
}
