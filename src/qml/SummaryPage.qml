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

// Summary after ending a hike (1.5.0): track name and the figures of the
// hike -- duration, the distance really walked (1.9.0, before: along the
// track), the ascent and descent really walked ("+ Hm ↑/↓", 1.9.0:
// accumulated per fix from the track's elevation profile; before: the
// section covered on the track), average speed, average and maximum
// heart rate and the calories (Keytel, from the heart rate course) since
// 1.8.0 -- with "OK" at the bottom back to the track list. A plain layer
// on the stack (depth/pop like every layer page); the usual back gesture
// works too -- the hike is already ended when this page appears.
// The strings come ready-made from main.qml (finishHike) in the unit of
// the settings (units.js, 1.9.0).
//
// Eight values on 240 px: the two elevation figures and the two heart
// rates each share a row (two caption/value pairs side by side, StatsRow
// caption2), the rows are a little smaller than on the statistics page.
// Rows without data show "--" (no heart rate measurement, track without
// <ele>).
Item {
    id: page

    property int depth
    property var pop

    property string trackName: ""
    // Title of the page: "Hike finished" (1.5.0) or, since 2.0.0, the
    // recording's "Recording finished" (main.qml hands it over)
    //% "Hike finished"
    property string titleText: qsTrId("id-hike-summary")
    property string durationText: "--"
    property string walkedText: "--"
    property string ascentText: "--"       // "+ Hm ↑" really walked (1.9.0)
    property string descentText: "--"      // "+ Hm ↓"
    property string speedText: "--"        // "Ø Tempo"
    property string hrAvgText: "--"        // "Ø Puls"
    property string hrMaxText: "--"        // "Max Puls"
    property string kcalText: "--"         // "Kalorien"

    readonly property color colorGrey: "#9a9a9a"
    // Row sizes of this page (a little smaller than the statistics page's)
    readonly property real rowHeight: Dims.l(9)
    readonly property real captionFont: Dims.l(5.5)
    readonly property real valueFont: Dims.l(7)

    Label {
        id: title
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(9)
        }
        font.pixelSize: Dims.l(7)
        font.bold: true
        color: "#ffffff"
        //% "Hike finished"
        text: page.titleText
    }

    Label {
        id: trackNameLabel
        anchors {
            top: title.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.l(0.5)
        }
        width: Dims.w(76)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: Dims.l(5)
        color: page.colorGrey
        text: page.trackName
    }

    Column {
        id: rows
        anchors {
            verticalCenter: parent.verticalCenter
            horizontalCenter: parent.horizontalCenter
            verticalCenterOffset: Dims.h(3.8)
        }
        spacing: Dims.l(0.5)

        // Duration and kilometres as on the statistics page
        StatsRow {
            caption: qsTrId("id-stat-elapsed")
            valueText: page.durationText
            rowHeight: page.rowHeight
            captionFont: page.captionFont
            valueFont: page.valueFont
        }
        StatsRow {
            caption: qsTrId("id-stat-walked")
            valueText: page.walkedText
            rowHeight: page.rowHeight
            captionFont: page.captionFont
            valueFont: page.valueFont
        }
        // Ascent and descent really walked (1.9.0, stats.js; until 1.8.0:
        // the section covered on the track) -- <ele> values, 10 m threshold
        StatsRow {
            caption: qsTrId("id-stat-ascent")
            valueText: page.ascentText
            caption2: qsTrId("id-stat-descent")
            valueText2: page.descentText
            rowHeight: page.rowHeight
        }
        // Average speed: kilometres walked / play time
        StatsRow {
            caption: qsTrId("id-stat-avgspeed")
            valueText: page.speedText
            rowHeight: page.rowHeight
            captionFont: page.captionFont
            valueFont: page.valueFont
        }
        // Heart rate course of the hike (one value per minute, hr.js):
        // average (weighted by the readings per minute) and maximum
        StatsRow {
            caption: qsTrId("id-stat-avghr")
            valueText: page.hrAvgText
            caption2: qsTrId("id-stat-maxhr")
            valueText2: page.hrMaxText
            rowHeight: page.rowHeight
        }
        // Calories from the heart rate course (Keytel et al. 2005, without
        // VO2max; sex, age and weight from the settings)
        StatsRow {
            caption: qsTrId("id-stat-calories")
            valueText: page.kcalText
            rowHeight: page.rowHeight
            captionFont: page.captionFont
            valueFont: page.valueFont
        }
    }

    TextButton {
        objectName: "okButton"
        small: true
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Dims.h(4)
        }
        //% "OK"
        text: qsTrId("id-ok")
        onClicked: if (page.pop) page.pop()
    }
}
