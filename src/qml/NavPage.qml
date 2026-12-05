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

import "gpx.js" as GPXJS

// Navigation page: track map centered on the own position, distance to the
// track, start/pause control and back button.
Item {
    id: page

    property int depth
    property var pop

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

    signal startRequested()
    signal pauseRequested()

    // Padding that keeps controls inside the bezel on round screens
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin
    readonly property real labelCornerMargin: DeviceSpecs.hasRoundScreen ? Dims.w(12) : Dims.w(5)
    readonly property real labelBottomMargin: DeviceSpecs.hasRoundScreen ? Dims.h(13) : Dims.h(4)

    TrackCanvas {
        id: map
        anchors.fill: parent
        segments: page.track ? page.track.segments : []
        waypoints: page.track ? page.track.waypoints : []
        centerPos: page.viewCenter
        viewRadius: page.viewRadius
        nearestPoint: page.nearestPoint
        hasFix: page.hasFix
    }

    PageHeader {
        text: page.track ? (page.track.name !== "" ? page.track.name
                                                   : (page.track.fileName || "")) : ""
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
        font.pixelSize: Dims.l(5)
        font.bold: true
        color: "#ffd23f"
        style: Text.Outline
        styleColor: "#000000"
        text: page.hasFix ? GPXJS.fmtDist(page.distanceToTrack) : ""
    }

    // Current view radius as scale reference (bottom left, small font)
    Label {
        id: scaleLabel
        anchors {
            left: parent.left
            bottom: parent.bottom
            leftMargin: page.labelCornerMargin
            bottomMargin: page.labelBottomMargin
        }
        font.pixelSize: Dims.l(4)
        color: "#ffffff"
        opacity: 0.55
        style: Text.Outline
        styleColor: "#000000"
        text: page.viewCenter ? GPXJS.fmtDist(page.viewRadius) : ""
    }

    // Satellite reception indicator (top right, under the pause button):
    // satellites in view / used in fix. 0/0 = receiver gets no signal.
    Label {
        id: satsLabel
        visible: page.navigating
        anchors {
            top: parent.top
            right: parent.right
            topMargin: Dims.l(26)
            rightMargin: page.labelCornerMargin
        }
        font.pixelSize: Dims.l(4.5)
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

            SequentialAnimation on opacity {
                loops: Animation.Infinite
                NumberAnimation { from: 1; to: 0.15; duration: 900; easing.type: Easing.InOutQuad }
                NumberAnimation { from: 0.15; to: 1; duration: 900; easing.type: Easing.InOutQuad }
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