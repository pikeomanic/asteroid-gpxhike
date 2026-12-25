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

// Modal question over a page (1.5.0): the page is dimmed and swallows no
// input of its own -- a MouseArea over the whole area takes every touch
// while the question is up. Text plus the two buttons "Ja"/"Nein"; the
// caller (SelectPage) owns the text and reacts to yes()/no().
Item {
    id: overlay

    property string text: ""
    property string yesText: ""
    property string noText: ""

    signal yes()
    signal no()

    visible: false

    Rectangle {
        anchors.fill: parent
        color: "#8c000000"
    }
    // Takes all touches: nothing of the page below reacts meanwhile
    MouseArea {
        anchors.fill: parent
    }

    // On a 240 px round display the panel's corners lie ~110 px from the
    // centre (bezel 120), inside the circle.
    Rectangle {
        anchors.centerIn: parent
        width: Dims.w(80)
        height: Dims.h(46)
        radius: Dims.w(4)
        color: "#f01a222b"
        border.width: 1
        border.color: "#4c5b6a"

        Label {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: Dims.l(3)
            }
            height: Dims.h(18)
            font.pixelSize: Dims.l(5.5)
            color: "#ffffff"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            text: overlay.text
        }

        Row {
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
                bottomMargin: Dims.l(3)
            }
            spacing: Dims.w(5)
            TextButton {
                objectName: "yesButton"
                text: overlay.yesText
                onClicked: overlay.yes()
            }
            TextButton {
                objectName: "noButton"
                text: overlay.noText
                onClicked: overlay.no()
            }
        }
    }
}
