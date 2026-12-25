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

// First page (2.0.0 with a title bar): logo and app name "GPXHike" with
// "Trackauswahl" below, then the list of the GPX files on the watch and
// "Track aufzeichnen" as the last row (the recording mode, RecordPage.qml).
// Since 2.1.0 a tap on a track opens its detail page one layer to the
// right (TrackDetailPage.qml: file name, total length, "reverse", delete
// and "Tour starten") instead of loading it at once -- delete and the
// reverse switch moved there. While a hike or a recording is running
// (1.5.0 / 2.0.0) a stop button lies over the dimmed list: it asks
// whether to end it; the list itself stays usable (tapping the hike's
// track leads to its details, the chevron leads back to the hike or the
// recording). Questions ("end now?", "continue?") are shown as a modal
// overlay with "Ja"/"Nein" (QuestionOverlay.qml).
//
// "reverse" (user's wish, 2.0.0; on the detail page since 2.1.0): the
// track is walked the other way round (gpx.js reverseTrack: start and
// goal swap, the file is not touched). The flag belongs to the hike from
// its start on (hike.js), so continuing the hike keeps the direction.
// Standard: off.
Item {
    id: page

    property string loadErrorText: ""
    // A hike is running (Play was pressed, main.qml: hike): stop button
    property bool hikeOngoing: false
    property string hikeName: ""
    // A recording is running (2.0.0, main.qml: recording): stop button and
    // chevron like for a hike
    property bool recordingOngoing: false
    property string recordingName: ""
    // Non-empty: modal question with "Ja"/"Nein" over the list
    property string question: ""

    // What the stop button and the chevron refer to (main.qml handles the
    // recording first when both are ongoing -- a paused hike and an
    // interrupted recording): the name under the stop button follows
    readonly property bool ongoing: hikeOngoing || recordingOngoing
    readonly property string ongoingName: recordingOngoing ? recordingName : hikeName

    // Chevron margins like the navigation page's top row
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin

    // A track was tapped: main.qml opens its detail page (2.1.0)
    signal selectRequested(var file)
    signal dismissError()
    signal stopRequested()
    signal openRequested()
    signal recordRequested()
    signal yes()
    signal no()

    // Title bar: the app's icon (the launcher icon) and its name, below
    // it the page title. The gradient darkens towards the top like
    // PageHeader's, so the text stays readable over the animated mesh.
    Rectangle {
        id: header
        objectName: "titleBar"
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: Dims.h(21)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#cc000000" }
            GradientStop { position: 0.7; color: "#66000000" }
            GradientStop { position: 1.0; color: "#00000000" }
        }

        Row {
            id: brandRow
            objectName: "brandRow"
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Dims.h(3)
            }
            spacing: Dims.w(2)

            Icon {
                objectName: "brandIcon"
                name: "ios-navigate-outline"
                width: Dims.l(8)
                height: width
                anchors.verticalCenter: parent.verticalCenter
                color: "#ffffff"
            }

            Label {
                objectName: "brandLabel"
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Dims.l(7)
                font.bold: true
                color: "#ffffff"
                //% "GPXHike"
                text: qsTrId("id-title-app")
            }
        }

        Label {
            id: titleLabel
            objectName: "titleLabel"
            anchors {
                top: brandRow.bottom
                horizontalCenter: parent.horizontalCenter
                topMargin: Dims.h(0.5)
            }
            font.pixelSize: Dims.l(5.5)
            color: "#dddddd"
            //% "Track selection"
            text: qsTrId("id-title-select")
        }
    }

    // The list starts right below the title bar (2.1.0: the reverse
    // switch moved to the detail page)
    ListView {
        id: trackList
        objectName: "trackList"
        anchors {
            top: header.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        spacing: 0
        model: gpxFiles.files
        visible: gpxFiles.files.length > 0

        header: Item { width: trackList.width; height: Dims.l(2) }

        // A tap opens the detail page of the track (2.1.0); deleting
        // and "reverse" live there
        delegate: ListItem {
            width: trackList.width
            title: modelData.name
            iconName: "ios-map-outline"
            labelFontSize: Dims.l(8)
            onClicked: page.selectRequested(modelData)
        }

        // Last row: the recording mode (2.0.0). Part of the list, so it
        // costs the list no permanent room and is reached by scrolling.
        footer: ListItem {
            objectName: "recordRow"
            width: trackList.width
            //% "Record track"
            title: qsTrId("id-record-track")
            iconName: "ios-recording"
            labelFontSize: Dims.l(8)
            onClicked: page.recordRequested()
        }
    }

    // Without tracks the record button stands alone at the bottom (the
    // hint in the middle explains where tracks go)
    TextButton {
        id: recordButton
        objectName: "recordButton"
        visible: gpxFiles.files.length === 0
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Dims.h(8)
        }
        width: Dims.w(50)
        //% "Record track"
        text: qsTrId("id-record-track")
        onClicked: page.recordRequested()
    }

    // No files found: explain where to put them (a little above the
    // centre: the record button sits at the bottom)
    Column {
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: -Dims.h(8)
        }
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

    // Stop button over the list while a hike or a recording is running. The
    // dim takes no touches: the list stays usable below it.
    Rectangle {
        anchors.fill: parent
        color: "#73000000"
        visible: page.ongoing && page.question === ""
    }
    // Chevron back to the track view of the hike or to the recording
    // (like the forward arrow of the navigation page), top right; above
    // the dim, below the question.
    IconButton {
        id: openButton
        objectName: "openButton"
        iconName: "ios-arrow-forward"
        visible: page.ongoing && page.question === ""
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
        visible: page.ongoing && page.question === ""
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
        text: page.ongoingName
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