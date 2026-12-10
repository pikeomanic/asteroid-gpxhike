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

import "stats.js" as Stats

// Statistics page of the current hike, opened with a swipe from the right
// edge to the left on the navigation page (and closed with the usual swipe
// back): current time, last known altitude (green while the fix provides
// one, otherwise grey), kilometres walked since the first on-track fix
// according to the projected track position, kilometres still to go to the
// end of the track, the time spent in play mode so far and the remaining
// time projected from the average speed (see stats.js). The values are
// re-read once a second while the page is visible; with the display off
// nothing runs here.
Item {
    id: page

    // Set by the LayerStack like for every layer
    property int depth
    property var pop

    property var stats                  // stats.js state object
    property real totalM: NaN           // length of the track in meters
    property real altitude: NaN         // last known altitude
    property bool altitudeCurrent: false
    property bool displayOn: true

    // Ticked once a second so that the durations (and the inner fields of
    // the stats object, which do not notify) are refreshed.
    property real nowMs: 0

    readonly property color colorGreen: "#8aff5e"
    readonly property color colorGrey: "#9a9a9a"
    readonly property real captionFont: Dims.l(6)
    readonly property real valueFont: Dims.l(7.5)
    readonly property real rowHeight: Dims.l(9.5)
    readonly property real rowWidth: Dims.w(80)

    WallClock {
        id: wallClock
        // Minutes are enough for the HH:mm display and save wake-ups.
        updateFrequency: WallClock.Minute
    }

    Timer {
        interval: 1000
        running: page.visible && page.displayOn
        repeat: true
        triggeredOnStart: true
        onTriggered: page.nowMs = Date.now()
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

        // Last known altitude: green while the current fix provides one
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: page.valueFont
            font.bold: true
            color: page.altitudeCurrent ? page.colorGreen : page.colorGrey
            style: Text.Outline
            styleColor: "#000000"
            text: isFinite(page.altitude) ? Math.round(page.altitude) + " m" : "--"
        }

        // Caption (left) / value (right) rows. Every row references nowMs so
        // that it is re-evaluated with the one-second tick: the fields of the
        // stats object do not notify on their own.
        component StatsRow: Item {
            id: row
            property string caption: ""
            property string valueText: "--"

            width: page.rowWidth
            height: page.rowHeight

            Label {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: page.captionFont
                color: page.colorGrey
                style: Text.Outline
                styleColor: "#000000"
                text: row.caption
            }
            Label {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: page.valueFont
                font.bold: true
                color: "#ffffff"
                style: Text.Outline
                styleColor: "#000000"
                text: row.valueText
            }
        }

        StatsRow {
            //% "Walked"
            caption: qsTrId("id-stat-walked")
            valueText: { page.nowMs; return (page.stats.started ? Stats.fmtKm(page.stats.walkedM) : "") || "--" }
        }
        StatsRow {
            //% "To go"
            caption: qsTrId("id-stat-togo")
            valueText: { page.nowMs; return Stats.fmtKm(Stats.remaining(page.stats, page.totalM)) || "--" }
        }
        StatsRow {
            //% "Elapsed"
            caption: qsTrId("id-stat-elapsed")
            valueText: { page.nowMs; return Stats.fmtDuration(Stats.elapsed(page.stats, page.nowMs)) || "--" }
        }
        StatsRow {
            //% "Time left"
            caption: qsTrId("id-stat-left")
            valueText: { page.nowMs; return Stats.fmtDuration(Stats.etaMs(page.stats, page.totalM, page.nowMs)) || "--" }
        }
    }
}
