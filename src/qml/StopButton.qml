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

// The stop button of the track list while a hike is running (1.5.0): the
// universal stop symbol, a red disc with a white square. Drawn here: the
// icon theme has a stopwatch but no stop symbol.
Item {
    id: button

    signal clicked()

    width: Dims.l(28)
    height: width
    opacity: mouse.pressed ? 0.7 : 1

    Canvas {
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d")
            var r = width / 2
            ctx.clearRect(0, 0, width, height)
            ctx.beginPath()
            ctx.arc(r, r, r - 2, 0, 2 * Math.PI)
            ctx.fillStyle = "#c62828"
            ctx.fill()
            ctx.lineWidth = 3
            ctx.strokeStyle = "#000000"
            ctx.stroke()
            var s = width * 0.27
            ctx.fillStyle = "#ffffff"
            ctx.fillRect(r - s / 2, r - s / 2, s, s)
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        onClicked: button.clicked()
    }
}
