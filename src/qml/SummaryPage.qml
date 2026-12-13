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

// Summary after ending a hike (1.5.0): track name, duration and kilometres
// walked, "OK" at the bottom back to the track list. A plain layer on the
// stack (depth/pop like every layer page); the usual back gesture works
// too -- the hike is already ended when this page appears.
Item {
    id: page

    property int depth
    property var pop

    property string trackName: ""
    property string durationText: "--"
    property string walkedText: "--"

    readonly property color colorGrey: "#9a9a9a"

    Label {
        id: title
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.h(16)
        }
        font.pixelSize: Dims.l(7)
        font.bold: true
        color: "#ffffff"
        //% "Hike finished"
        text: qsTrId("id-hike-summary")
    }

    Label {
        anchors {
            top: title.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: Dims.l(1)
        }
        width: Dims.w(76)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: Dims.l(5)
        color: page.colorGrey
        text: page.trackName
    }

    Column {
        anchors {
            verticalCenter: parent.verticalCenter
            horizontalCenter: parent.horizontalCenter
            verticalCenterOffset: Dims.h(6)
        }
        spacing: Dims.l(1)
        StatsRow {
            caption: qsTrId("id-stat-elapsed")
            valueText: page.durationText
        }
        StatsRow {
            caption: qsTrId("id-stat-walked")
            valueText: page.walkedText
        }
    }

    TextButton {
        objectName: "okButton"
        small: true
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Dims.h(9)
        }
        //% "OK"
        text: qsTrId("id-ok")
        onClicked: if (page.pop) page.pop()
    }
}
