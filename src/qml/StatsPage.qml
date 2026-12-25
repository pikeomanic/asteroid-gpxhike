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

// Statistics page of the current hike, opened with a swipe from the right
// edge to the left on the navigation page (and closed with the usual swipe
// back): current time, last known altitude (green while the fix provides
// one, otherwise grey), the kilometres really walked since the first
// on-track fix (1.9.0: an odometer over the GPS positions, stats.js --
// until 1.8.0 the projected track position), kilometres still to go to the
// end of the track, the ascent and descent still ahead ("+ Hm ↑/↓", 1.8.0,
// from the <ele> values of the track; computed by main.qml when this page
// is opened -- not per fix), the time spent in play mode so far, the
// average speed from distance and time (1.8.0) and the remaining time
// projected from it (see stats.js). main.qml provides the display strings
// in the unit of the settings (units.js) and refreshes them once a second
// while this page is visible; with the display off nothing runs here.
//
// The rows lie in a Flickable (1.8.0): seven rows do not fit a round
// display in one piece, there they scroll (the column is centred when it
// fits, as before; on the square Pike everything is visible at once).
Item {
    id: page

    // Set by the LayerStack like for every layer
    property int depth
    property var pop

    // Imperial units (feet / miles) for the altitude; the row values come
    // ready-made from main.qml (since 1.9.0)
    property bool imperial: false

    // Ready-made display strings; main.qml re-evaluates them once a second
    // while this page is on top (the fields of the stats object do not
    // notify, and the durations depend on the current time). The ascent/
    // descent strings are only recomputed when the page is opened.
    property string walkedText: "--"
    property string toGoText: "--"
    property string ascentText: "--"      // "+ Hm ↑" still to climb
    property string descentText: "--"     // "+ Hm ↓" still to descend
    property string elapsedText: "--"
    property string speedText: "--"       // "Ø Tempo"
    property string timeLeftText: "--"
    property real altitude: NaN         // last known altitude
    property bool altitudeCurrent: false
    property bool displayOn: true

    // Cog top right -> settings page (main.qml pushes it)
    signal settingsRequested()

    readonly property color colorGreen: "#8aff5e"
    readonly property color colorGrey: "#9a9a9a"
    readonly property real valueFont: Dims.l(7.5)
    // Chevron margins like the navigation page's top row
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin

    WallClock {
        id: wallClock
        // Minutes are enough for the HH:mm display and save wake-ups.
        updateFrequency: WallClock.Minute
    }

    // Chevron back to the navigation page without the swipe (1.5.1), top
    // left like the back arrow there. The clock of the content column sits
    // lower and centred, so nothing overlaps.
    // z: the scrollable row list below fills the whole page; declared
    // before the buttons it would lie ON TOP of them and swallow every
    // touch (1.8.0-r1: arrow and cog did nothing, only the edge swipe
    // worked) -- the buttons stay above it explicitly.
    IconButton {
        id: backButton
        objectName: "backButton"
        iconName: "ios-arrow-back"
        z: 1
        anchors {
            top: parent.top
            left: parent.left
            margins: page.cornerMargin
        }
        onClicked: if (page.pop) page.pop()
    }

    // Cog (top right) opens the settings page (1.6.0): one layer further
    // right, see SettingsPage.qml. The clock of the content column sits
    // lower and centred, so nothing overlaps. A bit smaller than the
    // standard IconButton (48 px) since 1.8.0, user's wish: l(16) = 38 px
    // on the Pike -- the touch area shrinks with it, still plenty. Its
    // centre sits exactly where the back arrow's centre is (same centre
    // line, same distance from the edge), so the two look level (r2).
    IconButton {
        objectName: "settingsButton"
        iconName: "ios-settings"
        width: Dims.l(16)
        height: width
        z: 1
        anchors {
            // same distance from the top edge as the arrow's CENTRE:
            // margin + half the size difference (deterministic; a
            // verticalCenter anchor landed 0.2 px off in the host test)
            top: parent.top
            topMargin: page.cornerMargin + (backButton.height - height) / 2
            right: parent.right
            rightMargin: page.cornerMargin + (backButton.width - width) / 2
        }
        onClicked: page.settingsRequested()
    }

    // The rows scroll when they do not fit (round displays); when they
    // fit, the column is centred like before (no scrolling possible:
    // contentHeight is then exactly the page height).
    Flickable {
        id: list
        objectName: "statsList"
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: content.height > height ? content.height : height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: content
            // centred (a little high, like before) while it fits
            x: (list.width - width) / 2
            y: Math.max(0, (list.height - height) / 2 - Dims.h(2))
            spacing: Dims.h(0.5)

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
                    text: isFinite(page.altitude) ? Units.fmtAlt(page.imperial, page.altitude) : "--"
                }
            }

            // Caption (left) / value (right) rows (StatsRow.qml). Order
            // since 1.8.0-r2 (user's wish): elapsed time first, then the
            // kilometres walked, like the summary page; "to go" shows the
            // whole track until the statistics start (main.qml).
            StatsRow {
                //% "Elapsed"
                caption: qsTrId("id-stat-elapsed")
                valueText: page.elapsedText
            }
            // Distance really walked (1.9.0: GPS odometer, stats.js) and
            // the way to the goal along the track; "to go" shows the whole
            // track until the statistics start (main.qml).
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
            // Ascent and descent still ahead (1.8.0): "+ Hm ↑" / "+ Hm ↓",
            // the usual short forms in German hiking guides. From the
            // <ele> values of the track between the projected position and
            // the goal (the whole track when the track is more than 2 km
            // away, or without a position), threshold 10 m against GPS
            // noise; "--" for a track without elevation data.
            StatsRow {
                //% "Ascent"
                caption: qsTrId("id-stat-ascent")
                valueText: page.ascentText
            }
            StatsRow {
                //% "Descent"
                caption: qsTrId("id-stat-descent")
                valueText: page.descentText
            }
            // Average speed so far: kilometres walked / play time (1.8.0)
            StatsRow {
                //% "Avg speed"
                caption: qsTrId("id-stat-avgspeed")
                valueText: page.speedText
            }
            StatsRow {
                //% "Time left"
                caption: qsTrId("id-stat-left")
                valueText: page.timeLeftText
            }
        }
    }
}
