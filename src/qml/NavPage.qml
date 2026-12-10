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
import Nemo.Mce 1.0
import org.asteroid.controls
import org.asteroid.utils

import "gpx.js" as GPXJS

// Navigation page: track map centered on the own position, distance to the
// track, start/pause control and back button. Top row: time (left) and
// battery, altitude and satellite count (right, following the round bezel).
Item {
    id: page

    property int depth
    property var pop

    // Altitude (meters) from the GPS position; altitudeAvailable is only
    // true with a 3D fix (see main.qml: minSatsForAltitude).
    property real altitude: NaN
    property bool altitudeAvailable: false

    property var track: null
    property var viewCenter: null
    property real viewRadius: 1000
    property bool hasFix: false
    property bool navigating: false
    property real distanceToTrack: NaN
    property var nearestPoint: null
    property string gpsErrorText: ""
    property int satsInView: 0
    property int satsInUse: 0
    // MCE display state (unknown = on): nothing is drawn while it is off
    property bool displayOn: true
    // The off-track alarm has fired: highlight the distance to the track
    property bool offTrackAlert: false

    signal startRequested()
    signal pauseRequested()

    // Padding that keeps controls inside the bezel on round screens
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin
    readonly property real labelCornerMargin: DeviceSpecs.hasRoundScreen ? Dims.w(12) : Dims.w(5)
    readonly property real labelBottomMargin: DeviceSpecs.hasRoundScreen ? Dims.h(13) : Dims.h(4)

    // Right margin for a label whose top edge is at topY, so that its
    // top-right corner sits just inside the round bezel. On a round screen
    // the lower a label is, the further right it may go; the labels of the
    // right column therefore follow the curve (staircase) instead of
    // sharing one margin, which would push them towards the center.
    function bezelRightMargin(topY) {
        if (!DeviceSpecs.hasRoundScreen)
            return Dims.l(16)
        var radius = Math.min(width, height) / 2 - Dims.l(1.5)
        var dy = height / 2 - topY
        if (dy <= 0)
            return Dims.l(1.5)
        return width / 2 - Math.sqrt(Math.max(0, radius * radius - dy * dy))
    }

    TrackCanvas {
        id: map
        anchors.fill: parent
        segments: page.track ? page.track.segments : []
        waypoints: page.track ? page.track.waypoints : []
        centerPos: page.viewCenter
        viewRadius: page.viewRadius
        nearestPoint: page.nearestPoint
        hasFix: page.hasFix
        repaintEnabled: page.displayOn
    }

    // Data sources for the status labels
    WallClock {
        id: wallClock
        // Minutes are enough for the HH:mm display and save wake-ups.
        updateFrequency: WallClock.Minute
    }
    MceBatteryLevel { id: batteryLevel }
    // MCE reports charge changes as signals; use them for an immediate
    // refresh of the value read from the kernel (see GpxFileList).
    Connections {
        target: batteryLevel
        function onPercentChanged() { gpxFiles.refreshBattery() }
    }

    IconButton {
        id: backButton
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

    // Current time, right next to the back button (top left)
    Label {
        id: clockLabel
        anchors {
            left: backButton.right
            leftMargin: Dims.w(1)
            verticalCenter: backButton.verticalCenter
        }
        font.pixelSize: Dims.l(7)
        font.bold: true
        color: "#ffffff"
        opacity: 0.9
        style: Text.Outline
        styleColor: "#000000"
        text: Qt.formatDateTime(wallClock.time, "HH:mm")
    }

    // Battery charge in percent (top right, inside the round bezel)
    Label {
        id: batteryLabel
        anchors {
            top: parent.top
            right: parent.right
            topMargin: Dims.l(15)
            rightMargin: page.bezelRightMargin(batteryLabel.anchors.topMargin)
        }
        font.pixelSize: Dims.l(5.5)
        color: "#ffffff"
        opacity: 0.85
        style: Text.Outline
        styleColor: "#000000"
        text: gpxFiles.batteryPercent >= 0 ? gpxFiles.batteryPercent + " %" : "-- %"
    }

    // Altitude from the GPS fix; "--" without a 3D fix (below the battery)
    Label {
        id: altitudeLabel
        anchors {
            top: batteryLabel.bottom
            right: parent.right
            topMargin: Dims.l(1)
            rightMargin: page.bezelRightMargin(altitudeLabel.y)
        }
        font.pixelSize: Dims.l(5.5)
        color: "#ffffff"
        opacity: 0.85
        style: Text.Outline
        styleColor: "#000000"
        text: page.altitudeAvailable && isFinite(page.altitude)
              ? Math.round(page.altitude) + " m" : "--"
    }

    IconButton {
        id: playPauseButton
        iconName: page.navigating ? "ios-pause" : "ios-play"
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Dims.iconButtonMargin
        }
        onClicked: page.navigating ? page.pauseRequested() : page.startRequested()
    }

    // Distance to the nearest point of the track (bottom right, small font)
    Label {
        id: distanceLabel
        anchors {
            right: parent.right
            bottom: parent.bottom
            rightMargin: page.labelCornerMargin
            bottomMargin: page.labelBottomMargin
        }
        font.pixelSize: Dims.l(6)
        font.bold: true
        color: page.offTrackAlert ? "#ff7a70" : "#ffd23f"
        style: Text.Outline
        styleColor: "#000000"
        text: page.hasFix ? GPXJS.fmtDist(page.distanceToTrack) : ""
    }

    // Current view radius as scale reference (bottom left)
    Label {
        id: scaleLabel
        anchors {
            left: parent.left
            bottom: parent.bottom
            leftMargin: page.labelCornerMargin
            bottomMargin: page.labelBottomMargin
        }
        font.pixelSize: Dims.l(5)
        color: "#ffffff"
        opacity: 0.55
        style: Text.Outline
        styleColor: "#000000"
        text: page.viewCenter ? GPXJS.fmtDist(page.viewRadius) : ""
    }

    // Satellite reception indicator (right column, below the altitude):
    // satellites in view / used in fix. 0/0 = receiver gets no signal.
    Label {
        id: satsLabel
        visible: page.navigating
        anchors {
            top: altitudeLabel.bottom
            right: parent.right
            topMargin: Dims.l(1)
            rightMargin: page.bezelRightMargin(satsLabel.y)
        }
        font.pixelSize: Dims.l(5.5)
        color: page.satsInUse > 0 ? "#8aff5e" : "#ffffff"
        opacity: 0.8
        style: Text.Outline
        styleColor: "#000000"
        text: "SAT " + page.satsInView + "/" + page.satsInUse
    }

    // Waiting for the first GPS fix
    Column {
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: Dims.h(18)
        }
        spacing: Dims.h(2)
        visible: page.navigating && !page.hasFix && page.gpsErrorText === ""

        Icon {
            id: gpsIcon
            anchors.horizontalCenter: parent.horizontalCenter
            name: "ios-locate-outline"
            width: Dims.l(16)
            height: width
            color: "#ffffff"

            // Pulse while waiting for the fix. A standalone animation with a
            // bound running property (instead of "Animation on opacity") so
            // it is guaranteed to stop while the icon is invisible: an
            // infinite animation on a hidden item would otherwise keep the
            // animation driver busy (battery).
            SequentialAnimation {
                id: gpsPulse
                running: gpsIcon.visible
                loops: Animation.Infinite
                NumberAnimation { target: gpsIcon; property: "opacity"; from: 1; to: 0.15; duration: 900; easing.type: Easing.InOutQuad }
                NumberAnimation { target: gpsIcon; property: "opacity"; from: 0.15; to: 1; duration: 900; easing.type: Easing.InOutQuad }
            }
        }

        Label {
            width: page.width - 2 * page.cornerMargin
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Dims.l(5)
            //% "Waiting for GPS"
            text: qsTrId("id-searching-gps")
                  + (page.navigating ? "\nSAT " + page.satsInView + "/" + page.satsInUse : "")
        }
    }

    // Positioning plugin problems
    Label {
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: Dims.h(18)
        }
        width: page.width - 2 * page.cornerMargin
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        font.pixelSize: Dims.l(5)
        color: "#ff7a70"
        visible: page.gpsErrorText !== ""
        text: page.gpsErrorText
    }

    // Paused
    Label {
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: Dims.h(18)
        }
        width: page.width - 2 * page.cornerMargin
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        font.pixelSize: Dims.l(6)
        color: "#ffffff"
        opacity: 0.9
        visible: !page.navigating && page.gpsErrorText === "" && page.hasFix
        //% "Paused"
        text: qsTrId("id-paused")
    }

    // Start hint
    Label {
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: Dims.h(18)
        }
        width: page.width - 2 * page.cornerMargin
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        font.pixelSize: Dims.l(6)
        color: "#ffffff"
        opacity: 0.9
        visible: !page.navigating && page.gpsErrorText === "" && !page.hasFix
        //% "Tap to start navigation"
        text: qsTrId("id-tap-play")
    }
}