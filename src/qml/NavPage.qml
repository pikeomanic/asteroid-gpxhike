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

// Navigation page: track map centered on the own position (north-up, or
// course-up once a course over ground is known, see course), distance to the
// track, start/pause control, zoom toggle and back button. Top row: time
// (left) and battery, altitude and satellite count (top right corner, same
// margins as the two bottom labels). A swipe from the right edge to the
// left opens the statistics page (StatsPage).
Item {
    id: page

    property int depth
    property var pop

    // Altitude (meters) from the GPS fix. altitudeCurrent is only true with
    // a reliable, recent fix that carries an altitude (HAL flag, see
    // main.qml: altitudeAvailable); otherwise the last known value is shown
    // in grey, "--" if there never was one.
    property real altitude: NaN
    property bool altitudeCurrent: false

    // Horizontal accuracy (metres) of the current fix with evidence: "± N m"
    // in green. accuracyCurrent is only true with a current fix that has
    // evidence (main.qml); otherwise "--" in grey, like the SAT label.
    property real accuracy: NaN
    property bool accuracyCurrent: false

    property var track: null
    property var viewCenter: null
    property real viewRadius: 1000
    property bool hasFix: false
    property bool navigating: false
    property real distanceToTrack: NaN
    property var nearestPoint: null
    // Colour of the own-position dot (see main.qml: positionColor)
    property color positionColor: "#9a9a9a"
    property string gpsErrorText: ""
    // SAT label "with signal / in view" and whether a reliable, recent fix
    // exists (main.qml: fixReliable). Only the latter drives the colour.
    // "With signal" is what the evidence check counts (fixevidence.js:
    // signal >= 20); the MTK HAL's "in use" mask is unreliable (0-2 while
    // the fix is 2 m accurate) and is only logged by the app.
    property int satsInView: 0
    property int satsUsable: 0
    property bool fixReliable: false
    // MCE display state (unknown = on): nothing is drawn while it is off
    property bool displayOn: true
    // The stats page lies on top of this layer: nothing to draw either
    property bool covered: false
   // Zoom toggle state (main.qml: toggleZoom)
    property bool zoomManual: false
    property bool zoomFar: false

    // Course over ground in degrees clockwise from north (main.qml: course,
    // heading.js, from the receiver / the GPS positions). While it is known
    // the map is course-up (direction of travel points up, the position dot
    // gets a beak); NaN = north-up.
    property real course: NaN
    readonly property color colorGreen: "#8aff5e"
    readonly property color colorGrey: "#9a9a9a"

    signal startRequested()
    signal pauseRequested()
    signal zoomToggleRequested()
    signal statsRequested()

    // Padding that keeps controls inside the bezel on round screens
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin
    readonly property real labelCornerMargin: DeviceSpecs.hasRoundScreen ? Dims.w(12) : Dims.w(5)
    readonly property real labelBottomMargin: DeviceSpecs.hasRoundScreen ? Dims.h(13) : Dims.h(4)
    // The status block sits in the top right corner like the two bottom
    // labels, mirrored: same distance from the right edge, the first line
    // as far from the top as the bottom labels are from the bottom.
    readonly property real statusTopMargin: labelBottomMargin + Dims.l(1)
    readonly property real statusFontSize: Dims.l(6.5)

    // Swipe from the right edge to the left: open the statistics page.
    // Presses outside the border strip are not accepted and reach the
    // buttons; the left edge belongs to the LayerStack's back gesture.
    BorderGestureArea {
        anchors.fill: parent
        acceptsLeft: true
        onGestureFinished: (gesture) => {
            if (gesture === "left")
                page.statsRequested()
        }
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
        userColor: page.positionColor
        rotationDeg: page.course
        repaintEnabled: page.displayOn && !page.covered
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

    // Top row: back arrow, current time, arrow to the statistics page (an
    // alternative to the swipe from the right edge). Left-aligned, because
    // the status block occupies the top right corner.
    Row {
        id: topRow
        spacing: Dims.w(1)
        anchors {
            top: parent.top
            left: parent.left
            margins: page.cornerMargin
        }

        IconButton {
            id: backButton
            iconName: "ios-arrow-back"
            onClicked: {
                if (page.pop)
                    page.pop()
            }
        }

        Label {
            id: clockLabel
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Dims.l(7)
            font.bold: true
            color: "#ffffff"
            opacity: 0.9
            style: Text.Outline
            styleColor: "#000000"
            text: Qt.formatDateTime(wallClock.time, "HH:mm")
        }

        IconButton {
            id: statsButton
            iconName: "ios-arrow-forward"
            onClicked: page.statsRequested()
        }
    }

    // Battery charge in percent (top right corner, above the altitude)
    Label {
        id: batteryLabel
        objectName: "statusLabel"
        anchors {
            top: parent.top
            right: parent.right
            topMargin: page.statusTopMargin
            rightMargin: page.labelCornerMargin
        }
        font.pixelSize: page.statusFontSize
        color: "#ffffff"
        opacity: 0.9
        style: Text.Outline
        styleColor: "#000000"
        text: gpxFiles.batteryPercent >= 0 ? gpxFiles.batteryPercent + " %" : "-- %"
    }

    // Altitude from the GPS fix: green while the current fix provides one,
    // grey for the last known value, "--" if there never was one. A small
    // mountain stands in front of the number (same colour).
    Label {
        id: altitudeLabel
        objectName: "statusLabel"
        anchors {
            top: batteryLabel.bottom
            right: parent.right
            topMargin: Dims.l(1)
            rightMargin: page.labelCornerMargin
        }
        font.pixelSize: page.statusFontSize
        color: !isFinite(page.altitude) ? page.colorGrey
               : (page.altitudeCurrent ? page.colorGreen : page.colorGrey)
        opacity: 0.9
        style: Text.Outline
        styleColor: "#000000"
        text: isFinite(page.altitude) ? Math.round(page.altitude) + " m" : "--"
    }

    MountainIcon {
        id: altitudeIcon
        objectName: "altitudeIcon"
        visible: isFinite(page.altitude)
        color: altitudeLabel.color
        fontPx: page.statusFontSize
        anchors {
            right: altitudeLabel.left
            rightMargin: Dims.l(1)
            verticalCenter: altitudeLabel.verticalCenter
        }
    }

    // Zoom toggle (bottom left, above the scale label, aligned with it):
    // switches between 500 m (zoomed out) and 50 m (zoomed in) and stays
    // there for the lifetime of the app. The icon shows what the next press
    // does. Not at the left edge: the swipe indicator sits there.
    IconButton {
        id: zoomButton
        iconName: page.zoomFar ? "ios-add-circle-outline" : "ios-remove-circle-outline"
        anchors {
            left: parent.left
            bottom: scaleLabel.top
            leftMargin: page.labelCornerMargin
            bottomMargin: Dims.l(2)
        }
        onClicked: page.zoomToggleRequested()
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

    // Distance to the nearest point of the track (bottom right, small font,
    // whole metres) in the colour of the position dot (grey = no reception,
    // green on track, yellow near, red off track).
    Label {
        id: distanceLabel
        objectName: "distanceLabel"
        anchors {
            right: parent.right
            bottom: parent.bottom
            rightMargin: page.labelCornerMargin
            bottomMargin: page.labelBottomMargin
        }
        font.pixelSize: Dims.l(6)
        font.bold: true
        color: page.positionColor
        style: Text.Outline
        styleColor: "#000000"
        text: page.hasFix ? GPXJS.fmtDistM(page.distanceToTrack) : ""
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

    // Satellite reception indicator (top right corner, below the altitude):
    // satellites in use / in view, green with a reliable, recent fix, grey
    // without reception (like the position dot).
    Label {
        id: satsLabel
        objectName: "statusLabel"
        visible: page.navigating
        anchors {
            top: altitudeLabel.bottom
            right: parent.right
            topMargin: Dims.l(1)
            rightMargin: page.labelCornerMargin
        }
        font.pixelSize: page.statusFontSize
        color: page.fixReliable ? page.colorGreen : page.colorGrey
        opacity: 0.9
        style: Text.Outline
        styleColor: "#000000"
        text: "SAT " + page.satsUsable + "/" + page.satsInView
    }

    // Horizontal accuracy of the fix (below the satellites): "± 12 m", green
    // with the current fix; without a current fix that has evidence (fix
    // timeout, too few satellites with signal) "--" in grey -- the same rule
    // as the SAT label. Only while navigating, like the SAT label.
    Label {
        id: accuracyLabel
        objectName: "accuracyLabel"
        visible: page.navigating
        anchors {
            top: satsLabel.bottom
            right: parent.right
            topMargin: Dims.l(1)
            rightMargin: page.labelCornerMargin
        }
        font.pixelSize: page.statusFontSize
        color: page.accuracyCurrent ? page.colorGreen : page.colorGrey
        opacity: 0.9
        style: Text.Outline
        styleColor: "#000000"
        text: (page.accuracyCurrent && isFinite(page.accuracy))
              ? "± " + Math.round(page.accuracy) + " m" : "--"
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
                  + (page.navigating ? "\nSAT " + page.satsUsable + "/" + page.satsInView : "")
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