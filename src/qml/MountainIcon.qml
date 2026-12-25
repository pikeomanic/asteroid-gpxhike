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

// Small pictographic mountain (two peaks with a dark outline) that stands in
// front of the altitude. It takes the colour of the label next to it
// (green = current, grey = last known value) and scales with the label's
// font size: about 1.35 em wide and 0.8 em high.
Canvas {
    id: icon

    property color color: "#ffffff"
    property real fontPx: 16

    implicitWidth: Math.round(fontPx * 1.35)
    implicitHeight: Math.round(fontPx * 0.8)

    onColorChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        var w = width, h = height
        ctx.clearRect(0, 0, w, h)
        ctx.beginPath()
        ctx.moveTo(0.5, h - 0.5)
        ctx.lineTo(0.38 * w, 0.5)          // main peak
        ctx.lineTo(0.55 * w, 0.62 * h)     // saddle
        ctx.lineTo(0.70 * w, 0.25 * h)     // second peak
        ctx.lineTo(w - 0.5, h - 0.5)
        ctx.closePath()
        ctx.lineJoin = "round"
        // Outline first, then the fill covers its inner half
        ctx.strokeStyle = "#000000"
        ctx.lineWidth = 2.4
        ctx.stroke()
        ctx.fillStyle = icon.color
        ctx.fill()
    }
}
