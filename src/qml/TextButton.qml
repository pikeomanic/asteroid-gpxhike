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

// Small rounded text button: "Ja"/"Nein" of the question overlay
// (QuestionOverlay.qml) and "OK" of the summary page. qml-asteroid has no
// plain text button (LabeledActionButton is a whole list row).
Rectangle {
    id: button

    property string text: ""
    // Compact variant (fits two side by side on a 240 px screen)
    property bool small: false

    signal clicked()

    width: small ? Dims.w(26) : Dims.w(32)
    height: small ? Dims.l(12) : Dims.l(14)
    radius: height / 2
    color: mouse.pressed ? "#e8eef3" : "#2c3844"
    border.width: 1
    border.color: "#5a6b7a"

    Label {
        anchors.centerIn: parent
        font.pixelSize: button.small ? Dims.l(5) : Dims.l(5.5)
        font.bold: true
        color: mouse.pressed ? "#10151b" : "#ffffff"
        text: button.text
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        onClicked: button.clicked()
    }
}
