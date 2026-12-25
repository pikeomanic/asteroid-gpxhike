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

// Turn symbol of the navigation page's next-turn display (2.2.0,
// user's wish): a vertical line -- the direction of travel -- and from
// its middle the line of the turn, roughly in the turn's direction: up
// at 45 deg for a slight turn, straight out sideways for a normal turn
// (about 90 deg) and down at 45 deg for a sharp one (clearly more than
// 90 deg). Six symbols, chosen by `kind` (turnalert.js kindOf):
// slightLeft, left, sharpLeft, slightRight, right, sharpRight. The
// seventh (2.3.0): "finish" (turnalert.js FINISH) -- a small flag on a
// pole, shown with the distance to the goal when no turn lies ahead any
// more.
// The symbol takes the colour of the label next to it (green = on track)
// and scales with the label's font size: about 1.25 em wide and 1 em
// high, the lines 2 px with a black outline like the status labels
// (readable over the map).
Canvas {
    id: icon

    property string kind: "left"
    property color color: "#ffffff"
    property real fontPx: 16

    // The finish flag instead of a turn (exposed for the test)
    readonly property bool isFlag: kind.toLowerCase() === "finish"

    // Direction of the turn line from the junction, degrees clockwise
    // from the direction of travel (up): -45 / -90 / -135 for the left
    // symbols, 45 / 90 / 135 for the right ones, 0 for the flag
    // (exposed for the test)
    readonly property real branchDeg: {
        if (isFlag)
            return 0
        var k = kind.toLowerCase()
        var a = k.indexOf("sharp") === 0 ? 135 : (k.indexOf("slight") === 0 ? 45 : 90)
        return k.indexOf("left") >= 0 ? -a : a
    }
    // Half the length of the vertical line and the length of the turn
    // line, in px
    readonly property real stemPx: fontPx / 2
    readonly property real lineWidthPx: Math.max(2, Math.round(fontPx / 8))

    implicitWidth: Math.round(fontPx * 1.25)
    implicitHeight: Math.round(fontPx)

    onKindChanged: requestPaint()
    onColorChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        var w = width, h = height
        ctx.clearRect(0, 0, w, h)
        var cx = w / 2, cy = h / 2
        var lw = icon.lineWidthPx
        ctx.lineCap = "round"

        if (icon.isFlag) {
            // Pole on the left third, a triangular flag at its top
            // pointing right -- the pole up to the lower edge, the flag
            // about 0.6 em wide and 0.45 em high
            var px = Math.round(w * 0.3), top = Math.max(1, Math.round(h * 0.09))
            var fw = Math.round(w * 0.6), fh = Math.round(h * 0.45)
            // The black outline first (a slightly larger flag, a thicker
            // pole), then the coloured symbol over it
            for (var pass = 0; pass < 2; pass++) {
                var grow = pass === 0 ? 0.8 : 0
                ctx.strokeStyle = pass === 0 ? "#000000" : icon.color
                ctx.lineWidth = pass === 0 ? lw + 1.6 : lw
                ctx.beginPath()
                ctx.moveTo(px, h - 0.5)
                ctx.lineTo(px, 0.5)
                ctx.stroke()
                ctx.fillStyle = pass === 0 ? "#000000" : icon.color
                ctx.beginPath()
                ctx.moveTo(px, top - grow)
                ctx.lineTo(px + fw + grow, top + fh / 2)
                ctx.lineTo(px, top + fh + grow)
                ctx.closePath()
                ctx.fill()
            }
            return
        }

        var rad = icon.branchDeg * Math.PI / 180
        var bx = cx + icon.stemPx * Math.sin(rad)
        var by = cy - icon.stemPx * Math.cos(rad)
        // The black outline first, then the coloured line over it
        for (var p = 0; p < 2; p++) {
            ctx.strokeStyle = p === 0 ? "#000000" : icon.color
            ctx.lineWidth = p === 0 ? lw + 1.6 : lw
            ctx.beginPath()
            ctx.moveTo(cx, h - 0.5)           // the way: bottom to top
            ctx.lineTo(cx, 0.5)
            ctx.moveTo(cx, cy)                // the turn, from the junction
            ctx.lineTo(bx, by)
            ctx.stroke()
        }
    }
}
