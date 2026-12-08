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

// Draws the GPX track relative to a geo center point with a given view
// radius (meters from the center to the edge of the screen). The own
// position is the center; an arrowhead on the nearest track point shows the
// direction of the track, and an edge arrow points towards that point
// whenever it is off screen.
Canvas {
    id: canvas

    property var segments: []
    property var waypoints: []
    property var centerPos: null
    property real viewRadius: 1000
    property var nearestPoint: null
    property bool hasFix: false

    readonly property color trackColor: "#00c2ff"
    readonly property color waypointColor: "#ffffff"
    readonly property color nearestColor: "#ffd23f"
    readonly property color userColor: "#8aff5e"

    onSegmentsChanged: requestPaint()
    onWaypointsChanged: requestPaint()
    onCenterPosChanged: requestPaint()
    // The zoom Behaviour animates viewRadius for ~700 ms (one change per
    // frame). Repainting the whole track 60 times per second costs CPU and
    // battery, so coalesce these repaints to at most 10 per second and
    // catch up with the final value when the animation has settled.
    property bool zoomPaintPending: false
    onViewRadiusChanged: {
        if (zoomPaintTimer.running) {
            zoomPaintPending = true
            return
        }
        requestPaint()
        zoomPaintTimer.start()
    }
    Timer {
        id: zoomPaintTimer
        interval: 100
        onTriggered: {
            if (canvas.zoomPaintPending) {
                canvas.zoomPaintPending = false
                canvas.requestPaint()
                start()
            }
        }
    }
    onNearestPointChanged: requestPaint()
    onHasFixChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        if (!centerPos || !(viewRadius > 0) || !isFinite(viewRadius))
            return

        var cx = width / 2
        var cy = height / 2
        var radiusPx = Math.min(width, height) / 2 - 2
        var scale = radiusPx / viewRadius
        var metersPerDeg = Math.PI / 180 * 6371000
        var cosLat = Math.cos(centerPos.lat * Math.PI / 180)

        // Local metric projection relative to the view center
        function px(lon) { return cx + (lon - centerPos.lon) * metersPerDeg * cosLat * scale }
        function py(lat) { return cy - (lat - centerPos.lat) * metersPerDeg * scale }

        // Dim circular backdrop
        ctx.fillStyle = "rgba(0,0,0,0.30)"
        ctx.beginPath()
        ctx.arc(cx, cy, radiusPx, 0, 2 * Math.PI)
        ctx.fill()

        // Track segments as connected polylines
        ctx.strokeStyle = trackColor
        ctx.lineWidth = Math.max(2.5, radiusPx / 40)
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        var s, i, seg
        for (s = 0; s < segments.length; s++) {
            seg = segments[s]
            if (seg.length === 1) {
                ctx.fillStyle = trackColor
                ctx.beginPath()
                ctx.arc(px(seg[0].lon), py(seg[0].lat), ctx.lineWidth, 0, 2 * Math.PI)
                ctx.fill()
                continue
            }
            ctx.beginPath()
            ctx.moveTo(px(seg[0].lon), py(seg[0].lat))
            for (i = 1; i < seg.length; i++)
                ctx.lineTo(px(seg[i].lon), py(seg[i].lat))
            ctx.stroke()
        }

        // Waypoints as dots
        ctx.fillStyle = waypointColor
        for (i = 0; i < waypoints.length; i++) {
            var wp = waypoints[i]
            ctx.beginPath()
            ctx.arc(px(wp.lon), py(wp.lat), 2.5, 0, 2 * Math.PI)
            ctx.fill()
        }

        // Marker on the nearest track point: an arrowhead pointing along the
        // track towards the next GPX point (the direction to go), or, if the
        // point is off screen, an edge arrow pointing towards it.
        if (nearestPoint) {
            var nx = px(nearestPoint.lon)
            var ny = py(nearestPoint.lat)
            var ddx = nx - cx
            var ddy = ny - cy
            var distPx = Math.sqrt(ddx * ddx + ddy * ddy)
            if (distPx <= radiusPx - 8) {
                if (isFinite(nearestPoint.nextLat) && isFinite(nearestPoint.nextLon)
                    && (nearestPoint.nextLat !== nearestPoint.lat
                        || nearestPoint.nextLon !== nearestPoint.lon)) {
                    var dirAng = Math.atan2(py(nearestPoint.nextLat) - ny,
                                            px(nearestPoint.nextLon) - nx)
                    ctx.save()
                    ctx.translate(nx, ny)
                    ctx.rotate(dirAng)
                    // Dark outline so the arrow stands out on the track line
                    ctx.fillStyle = "#000000"
                    ctx.beginPath()
                    ctx.moveTo(14, 0)
                    ctx.lineTo(-8, -9)
                    ctx.lineTo(-8, 9)
                    ctx.closePath()
                    ctx.fill()
                    ctx.fillStyle = nearestColor
                    ctx.beginPath()
                    ctx.moveTo(11, 0)
                    ctx.lineTo(-5.5, -6.5)
                    ctx.lineTo(-5.5, 6.5)
                    ctx.closePath()
                    ctx.fill()
                    ctx.restore()
                } else {
                    ctx.strokeStyle = nearestColor
                    ctx.lineWidth = 2.5
                    ctx.beginPath()
                    ctx.arc(nx, ny, 6, 0, 2 * Math.PI)
                    ctx.stroke()
                }
            } else if (distPx > 0) {
                var ang = Math.atan2(ddy, ddx)
                var ax = cx + Math.cos(ang) * (radiusPx - 13)
                var ay = cy + Math.sin(ang) * (radiusPx - 13)
                ctx.save()
                ctx.translate(ax, ay)
                ctx.rotate(ang)
                ctx.fillStyle = nearestColor
                ctx.beginPath()
                ctx.moveTo(11, 0)
                ctx.lineTo(-6, -6.5)
                ctx.lineTo(-6, 6.5)
                ctx.closePath()
                ctx.fill()
                ctx.restore()
            }
        }

        // Own position: always in the center of the screen
        if (hasFix) {
            ctx.fillStyle = userColor
            ctx.beginPath()
            ctx.arc(cx, cy, 4.5, 0, 2 * Math.PI)
            ctx.fill()
            ctx.strokeStyle = "#000000"
            ctx.lineWidth = 1.6
            ctx.beginPath()
            ctx.arc(cx, cy, 6.5, 0, 2 * Math.PI)
            ctx.stroke()
        }
    }
}