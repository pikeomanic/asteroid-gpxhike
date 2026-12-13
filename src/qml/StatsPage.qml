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

// Statistics page of the current hike, opened with a swipe from the right
// edge to the left on the navigation page (and closed with the usual swipe
// back): current time, last known altitude (green while the fix provides
// one, otherwise grey), kilometres walked since the first on-track fix
// according to the projected track position, kilometres still to go to the
// end of the track, the time spent in play mode so far and the remaining
// time projected from the average speed (see stats.js). main.qml provides
// the display strings and refreshes them once a second while this page is
// visible; with the display off nothing runs here.
Item {
    id: page

    // Set by the LayerStack like for every layer
    property int depth
    property var pop

    // Ready-made display strings; main.qml re-evaluates them once a second
    // while this page is on top (the fields of the stats object do not
    // notify, and the durations depend on the current time).
    property string walkedText: "--"
    property string toGoText: "--"
    property string elapsedText: "--"
    property string timeLeftText: "--"
    property real altitude: NaN         // last known altitude
    property bool altitudeCurrent: false
    property bool displayOn: true

    // Cog top right -> settings page (main.qml pushes it)
    signal settingsRequested()

    readonly property color colorGreen: "#8aff5e"
    readonly property color colorGrey: "#9a9a9a"
    readonly property real valueFont: Dims.l(7.5)

    WallClock {
        id: wallClock
        // Minutes are enough for the HH:mm display and save wake-ups.
        updateFrequency: WallClock.Minute
    }

    // Cog (top right) opens the settings page (1.6.0): one layer further
    // right, see SettingsPage.qml. The clock of the content column sits
    // lower and centred, so nothing overlaps.
    IconButton {
        objectName: "settingsButton"
        iconName: "ios-settings"
        anchors {
            top: parent.top
            right: parent.right
            margins: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin
        }
        onClicked: page.settingsRequested()
    }

    // Chevron back to the navigation page without the swipe (1.5.1), top
    // left like the back arrow there. The clock of the content column sits
    // lower and centred, so nothing overlaps.
    IconButton {
        objectName: "backButton"
        iconName: "ios-arrow-back"
        anchors {
            top: parent.top
            left: parent.left
            margins: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin
        }
        onClicked: if (page.pop) page.pop()
    }

    Column {
        id: content
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -Dims.h(3)
        spacing: Dims.h(1)

        // Current time
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Dims.l(9)
            font.bold: true
            color: "#ffffff"
            style: Text.Outline
            styleColor: "#000000"
            text: Qt.formatDateTime(wallClock.time, "HH:mm")
        }

        // Last known altitude with a small mountain in front: green while
        // the current fix provides one. A hidden icon takes no space, so
        // "--" is centred on its own.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Dims.l(1)

            MountainIcon {
                objectName: "altitudeIcon"
                visible: isFinite(page.altitude)
                color: altitudeValue.color
                fontPx: page.valueFont
                anchors.verticalCenter: parent.verticalCenter
            }

            Label {
                id: altitudeValue
                font.pixelSize: page.valueFont
                font.bold: true
                color: page.altitudeCurrent ? page.colorGreen : page.colorGrey
                style: Text.Outline
                styleColor: "#000000"
                text: isFinite(page.altitude) ? Math.round(page.altitude) + " m" : "--"
            }
        }

        // Caption (left) / value (right) rows (StatsRow.qml)
        StatsRow {
            //% "Walked"
            caption: qsTrId("id-stat-walked")
            valueText: page.walkedText
        }
        StatsRow {
            //% "To go"
            caption: qsTrId("id-stat-togo")
            valueText: page.toGoText
        }
        StatsRow {
            //% "Elapsed"
            caption: qsTrId("id-stat-elapsed")
            valueText: page.elapsedText
        }
        StatsRow {
            //% "Time left"
            caption: qsTrId("id-stat-left")
            valueText: page.timeLeftText
        }
    }
}
