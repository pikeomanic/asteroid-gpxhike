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
import Nemo.Mce 1.0
import org.asteroid.controls
import org.asteroid.utils

import "units.js" as Units

// The recording screen (2.0.0): no map, only the figures of the recording
// -- large and centred: the time of day, the distance walked so far, the
// elapsed time (play time, pauses excluded) and the current altitude
// (GPS, mean sea level, with the mountain like on the navigation page:
// green with a current fix that carries one, grey for the last known
// value, "--" without one). Small in the top right corner the satellite
// info ("SAT usable/in view", green with a reliable fix) and below it the
// heart rate while the measurement is switched on (heart icon + bpm, like
// the navigation page). Top left the back arrow (leaves the page: the
// recording is paused and goes on), at the bottom small play/pause and
// stop buttons (stop asks "end the recording now?" -- QuestionOverlay).
// The state between the figures and the buttons: "Waiting for GPS" while
// recording without a reliable fix, "Paused" in pause.
//
// Units of distance and altitude: m / km or ft / mi (main.qml: imperial,
// units.js). The strings come ready-made from main.qml (tick there).
Item {
    id: page

    // Set by the LayerStack like for every layer
    property int depth
    property var pop

    // Imperial units (feet / miles) instead of m / km (1.9.0)
    property bool imperial: false
    // The play phase runs: points are recorded (GPS and heart rate on)
    property bool recording: false
    // Distance walked so far, elapsed time, altitude (strings/values from
    // main.qml); altitudeCurrent: from a reliable, recent 3D fix
    property string distanceText: "0 m"
    property string elapsedText: "0:00"
    property real altitude: NaN
    property bool altitudeCurrent: false
    // Reception: SAT usable / in view; fixReliable only drives the colour
    property int satsInView: 0
    property int satsUsable: 0
    property bool fixReliable: false
    // Positioning plugin problems (main.qml: gpsError)
    property string gpsErrorText: ""
    // Heart rate (1.7.0) like the navigation page: shown while the
    // measurement is switched on; heart red only while the sensor measures
    property bool hrVisible: false
    property string hrText: "--"
    property color hrColor: "#9a9a9a"
    property color hrHeartColor: "#9a9a9a"
    // Non-empty: modal question ("end the recording now?") over the page
    property string question: ""

    signal startRequested()
    signal pauseRequested()
    signal stopRequested()
    signal yes()
    signal no()

    readonly property color colorGreen: "#8aff5e"
    readonly property color colorGrey: "#9a9a9a"

    // Padding that keeps controls inside the bezel on round screens
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin
    readonly property real labelCornerMargin: DeviceSpecs.hasRoundScreen ? Dims.w(12) : Dims.w(5)
    readonly property real statusFontSize: Dims.l(6.5)

    // Back arrow: leaves the page -- the recording is paused and goes on
    // (main.qml: leaveRecordPage; the stop button on the list ends it)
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

    // Time of day (top centre, large)
    WallClock {
        id: wallClock
        // Minutes are enough for the HH:mm display and save wake-ups.
        updateFrequency: WallClock.Minute
    }

    Label {
        id: clockLabel
        objectName: "clockLabel"
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(6)
        }
        font.pixelSize: Dims.l(9)
        font.bold: true
        color: "#ffffff"
        style: Text.Outline
        styleColor: "#000000"
        text: Qt.formatDateTime(wallClock.time, "HH:mm")
    }

    // Satellite reception (top right corner, small): satellites with
    // signal / in view, green with a reliable, recent fix, grey without
    // reception (like the position dot of the map)
    Label {
        id: satsLabel
        objectName: "satsLabel"
        anchors {
            top: parent.top
            right: parent.right
            topMargin: Dims.h(17)
            rightMargin: page.labelCornerMargin
        }
        font.pixelSize: page.statusFontSize
        color: page.fixReliable ? page.colorGreen : page.colorGrey
        opacity: 0.9
        style: Text.Outline
        styleColor: "#000000"
        text: "SAT " + page.satsUsable + "/" + page.satsInView
    }

    // Heart rate below the satellites (shown while the measurement is
    // switched on): heart red while the sensor measures, grey otherwise;
    // the value in its zone colour, grey without a current reading
    Row {
        id: hrRow
        objectName: "hrRow"
        visible: page.hrVisible
        spacing: Dims.l(1)
        anchors {
            top: satsLabel.bottom
            right: parent.right
            topMargin: Dims.l(1)
            rightMargin: page.labelCornerMargin
        }

        Icon {
            id: heartIcon
            objectName: "heartIcon"
            anchors.verticalCenter: parent.verticalCenter
            name: "ios-heart"
            width: Dims.l(7)
            height: width
            color: page.hrHeartColor
        }

        Label {
            id: hrLabel
            objectName: "hrLabel"
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: page.statusFontSize
            font.bold: true
            color: page.hrColor
            style: Text.Outline
            styleColor: "#000000"
            text: page.hrText
        }
    }

    // Distance walked so far (the largest figure), elapsed play time and
    // the current altitude, centred -- only these four figures, as the
    // user wished. Text outline: readable over the animated mesh.
    Label {
        id: distanceLabel
        objectName: "distanceLabel"
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(34)
        }
        font.pixelSize: Dims.l(13)
        font.bold: true
        color: "#ffffff"
        style: Text.Outline
        styleColor: "#000000"
        text: page.distanceText
    }

    Label {
        id: elapsedLabel
        objectName: "elapsedLabel"
        anchors {
            top: distanceLabel.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(0.5)
        }
        font.pixelSize: Dims.l(11)
        font.bold: true
        color: "#ffffff"
        style: Text.Outline
        styleColor: "#000000"
        text: page.elapsedText
    }

    // Altitude: green while the current fix provides one, grey for the
    // last known value, "--" if there never was one; the mountain in front
    Row {
        id: altitudeRow
        objectName: "altitudeRow"
        anchors {
            top: elapsedLabel.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(0.5)
        }
        spacing: Dims.l(1)

        MountainIcon {
            id: altitudeIcon
            objectName: "altitudeIcon"
            visible: isFinite(page.altitude)
            anchors.verticalCenter: parent.verticalCenter
            color: altitudeLabel.color
            fontPx: Dims.l(11)
        }

        Label {
            id: altitudeLabel
            objectName: "altitudeLabel"
            font.pixelSize: Dims.l(11)
            font.bold: true
            color: !isFinite(page.altitude) ? page.colorGrey
                   : (page.altitudeCurrent ? page.colorGreen : page.colorGrey)
            style: Text.Outline
            styleColor: "#000000"
            text: isFinite(page.altitude) ? Units.fmtAlt(page.imperial, page.altitude) : "--"
        }
    }

    // State between the figures and the buttons: a positioning problem in
    // red, otherwise "Waiting for GPS" while recording without a reliable
    // fix (nothing is recorded then) and "Paused" in pause
    Label {
        id: stateLabel
        objectName: "stateLabel"
        anchors {
            top: altitudeRow.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(0.5)
        }
        width: Dims.w(68)
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Dims.l(4.5)
        color: page.gpsErrorText !== "" ? "#ff7a70" : "#ffffff"
        opacity: 0.9
        style: Text.Outline
        styleColor: "#000000"
        text: page.gpsErrorText !== "" ? page.gpsErrorText
              //% "Waiting for GPS"
              : (page.recording ? qsTrId("id-searching-gps")
                                 //% "Paused"
                                : qsTrId("id-paused"))
        visible: page.gpsErrorText !== "" || !page.fixReliable
    }

    // The controls, small, at the bottom: play/pause and stop. The stop
    // button asks first (question overlay below).
    Row {
        id: controls
        objectName: "controls"
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Dims.h(2)
        }
        spacing: Dims.l(4)

        IconButton {
            id: playPauseButton
            objectName: "playPauseButton"
            iconName: page.recording ? "ios-pause" : "ios-play"
            width: Dims.l(15)
            height: width
            onClicked: page.recording ? page.pauseRequested() : page.startRequested()
        }

        StopButton {
            id: stopButton
            objectName: "stopButton"
            width: Dims.l(15)
            height: width
            onClicked: page.stopRequested()
        }
    }

    // Modal question ("end the recording now?"), above everything else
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
