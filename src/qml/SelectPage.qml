/*
 * Copyright (C) 2026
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

// First page: pick one of the GPX files stored on the watch. While a hike
// is running (1.5.0) a stop button lies over the dimmed list: it asks
// whether to end the hike; the list itself stays usable (tapping the
// hike's track re-opens it). Questions ("end now?", "continue?") are shown
// as a modal overlay with "Ja"/"Nein" (QuestionOverlay.qml).
Item {
    id: page

    property string loadErrorText: ""
    // A hike is running (Play was pressed, main.qml: hike): stop button
    property bool hikeOngoing: false
    property string hikeName: ""
    // Non-empty: modal question with "Ja"/"Nein" over the list
    property string question: ""

    // Chevron margins like the navigation page's top row
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin

    signal selectRequested(var file)
    signal dismissError()
    signal stopRequested()
    signal openRequested()
    signal yes()
    signal no()

    ListView {
        id: trackList
        anchors.fill: parent
        clip: true
        spacing: 0
        model: gpxFiles.files
        visible: gpxFiles.files.length > 0

        header: Item { width: trackList.width; height: Dims.l(16) }
        footer: Item { width: trackList.width; height: Dims.l(16) }

        delegate: ListItem {
            width: trackList.width
            title: modelData.name
            iconName: "ios-map-outline"
            labelFontSize: Dims.l(8)
            onClicked: page.selectRequested(modelData)
        }
    }

    // No files found: explain where to put them
    Column {
        anchors.centerIn: parent
        spacing: Dims.h(3)
        visible: gpxFiles.files.length === 0
        width: parent.width - Dims.w(20)

        Icon {
            name: "ios-map-outline"
            width: Dims.l(20)
            height: width
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            font.pixelSize: Dims.l(6)
            //% "No GPX files found in:"
            text: qsTrId("id-no-gpx-files") + "\n" + gpxFiles.searchPathsHint
        }
    }

    // Loading errors (invalid GPX etc.) as a dismissible toast
    Rectangle {
        id: errorToast
        anchors.centerIn: parent
        width: parent.width * 0.86
        height: Math.max(errorLabel.implicitHeight + Dims.h(8), Dims.h(20))
        radius: Dims.l(6)
        color: "#cc202020"
        opacity: loadErrorText !== "" ? 1 : 0
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: 200 } }

        Label {
            id: errorLabel
            anchors.centerIn: parent
            width: parent.width - Dims.w(10)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            font.pixelSize: Dims.l(5)
            color: "#ff7a70"
            text: loadErrorText
        }

        MouseArea {
            anchors.fill: parent
            onClicked: page.dismissError()
        }
    }

    // Stop button over the list while a hike is running. The dim takes no
    // touches: the list stays usable below it.
    Rectangle {
        anchors.fill: parent
        color: "#73000000"
        visible: page.hikeOngoing && page.question === ""
    }
    // Chevron back to the track view of the hike (like the forward arrow of
    // the navigation page), top right; above the dim, below the question.
    IconButton {
        id: openButton
        objectName: "openButton"
        iconName: "ios-arrow-forward"
        visible: page.hikeOngoing && page.question === ""
        anchors {
            top: parent.top
            right: parent.right
            margins: page.cornerMargin
        }
        onClicked: page.openRequested()
    }
    StopButton {
        id: stopButton
        objectName: "stopButton"
        anchors.centerIn: parent
        visible: page.hikeOngoing && page.question === ""
        onClicked: page.stopRequested()
    }
    Label {
        anchors {
            top: stopButton.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.l(2)
        }
        width: Dims.w(70)
        visible: stopButton.visible
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: Dims.l(5)
        color: "#dddddd"
        style: Text.Outline
        styleColor: "#000000"
        text: page.hikeName
    }

    // Modal question, above everything else of the page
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