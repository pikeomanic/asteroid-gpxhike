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

import "gpx.js" as GPXJS

// Draws the GPX track relative to a geo center point with a given view
// radius (meters from the center to the edge of the screen). The own
// position is the center; an arrowhead on the nearest track point shows the
// direction of the track, and an edge arrow points towards that point
// whenever it is off screen.
//
// Battery: everything here is repaint driven. Repaints only happen when the
// input data changes and only while repaintEnabled is true (the display is
// on); with the display off the requests are parked and a single repaint
// catches up when the display returns.
Canvas {
    id: canvas

    property var segments: []
    property var waypoints: []
    property var centerPos: null
    property real viewRadius: 1000
    property var nearestPoint: null
    property bool hasFix: false
    // false = display off: do not paint, remember that an update is due
    property bool repaintEnabled: true

    readonly property color trackColor: "#00c2ff"
    readonly property color waypointColor: "#ffffff"
    readonly property color nearestColor: "#ffd23f"
    // Set by the NavPage: grey without reception, green on track, yellow
    // slightly beside, red off track (see main.qml: positionColor).
    property color userColor: "#8aff5e"

    // Bounding box (lat/lon) of every segment, for culling off-screen parts
    property var segBounds: []
    property bool paintPending: false

    function schedulePaint() {
        if (!repaintEnabled) {
            paintPending = true
            return
        }
        requestPaint()
    }

    onSegmentsChanged: {
        segBounds = GPXJS.segmentBounds(segments)
        schedulePaint()
    }
    onWaypointsChanged: schedulePaint()
    onCenterPosChanged: schedulePaint()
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
        schedulePaint()
        zoomPaintTimer.start()
    }
    Timer {
        id: zoomPaintTimer
        interval: 100
        onTriggered: {
            if (canvas.zoomPaintPending) {
                canvas.zoomPaintPending = false
                canvas.schedulePaint()
                start()
            }
        }
    }
    onNearestPointChanged: schedulePaint()
    onHasFixChanged: schedulePaint()
    onUserColorChanged: schedulePaint()
    onWidthChanged: schedulePaint()
    onHeightChanged: schedulePaint()
    onVisibleChanged: if (visible) schedulePaint()
    onRepaintEnabledChanged: {
        if (repaintEnabled && paintPending) {
            paintPending = false
            requestPaint()
        }
    }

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
        var latScale = metersPerDeg * scale           // px per degree of latitude
        var lonScale = metersPerDeg * cosLat * scale  // px per degree of longitude

        // Local metric projection relative to the view center
        function px(lon) { return cx + (lon - centerPos.lon) * lonScale }
        function py(lat) { return cy - (lat - centerPos.lat) * latScale }

        // Dim circular backdrop
        ctx.fillStyle = "rgba(0,0,0,0.30)"
        ctx.beginPath()
        ctx.arc(cx, cy, radiusPx, 0, 2 * Math.PI)
        ctx.fill()

        // Visible area in pixels (slightly padded) and in lat/lon
        var margin = 8
        var minX = -margin, maxX = width + margin
        var minY = -margin, maxY = height + margin
        var minLat = centerPos.lat - (maxY - cy) / latScale
        var maxLat = centerPos.lat + (cy - minY) / latScale
        var minLon = centerPos.lon + (minX - cx) / lonScale
        var maxLon = centerPos.lon + (maxX - cx) / lonScale

        // Track segments as connected polylines. Segments outside the view
        // are skipped by their bounding box; inside a segment the pen is
        // lifted while the track runs off screen and points closer than
        // half a pixel are merged. Long tracks therefore cost about as
        // much as the visible part of them.
        ctx.strokeStyle = trackColor
        ctx.lineWidth = Math.max(2.5, radiusPx / 40)
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        var s, i, seg, b, x, y
        for (s = 0; s < segments.length; s++) {
            seg = segments[s]
            b = segBounds.length > s ? segBounds[s] : null
            if (b && (b.maxLat < minLat || b.minLat > maxLat
                      || b.maxLon < minLon || b.minLon > maxLon))
                continue

            if (seg.length === 1) {
                x = px(seg[0].lon)
                y = py(seg[0].lat)
                if (x < minX || x > maxX || y < minY || y > maxY)
                    continue
                ctx.fillStyle = trackColor
                ctx.beginPath()
                ctx.arc(x, y, ctx.lineWidth, 0, 2 * Math.PI)
                ctx.fill()
                continue
            }

            ctx.beginPath()
            var haveAnchor = false, anchorX = 0, anchorY = 0
            var open = false, lastX = 0, lastY = 0
            for (i = 0; i < seg.length; i++) {
                x = px(seg[i].lon)
                y = py(seg[i].lat)
                if (x < minX || x > maxX || y < minY || y > maxY) {
                    // Off screen: remember where the track left the view
                    haveAnchor = true
                    anchorX = x
                    anchorY = y
                    open = false
                    continue
                }
                if (!open) {
                    // (Re)enter the view: start from the last off-screen point
                    ctx.moveTo(haveAnchor ? anchorX : x, haveAnchor ? anchorY : y)
                    ctx.lineTo(x, y)
                    open = true
                    haveAnchor = true
                } else {
                    if (Math.abs(x - lastX) < 0.5 && Math.abs(y - lastY) < 0.5)
                        continue
                    ctx.lineTo(x, y)
                }
                lastX = x
                lastY = y
            }
            ctx.stroke()
        }

        // Waypoints as dots (off-screen ones are skipped)
        ctx.fillStyle = waypointColor
        for (i = 0; i < waypoints.length; i++) {
            var wp = waypoints[i]
            x = px(wp.lon)
            y = py(wp.lat)
            if (x < minX || x > maxX || y < minY || y > maxY)
                continue
            ctx.beginPath()
            ctx.arc(x, y, 2.5, 0, 2 * Math.PI)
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

        // Own position: always in the center of the screen, coloured by
        // reception and distance to the track (see userColor).
        if (hasFix) {
            ctx.fillStyle = userColor
            ctx.beginPath()
            ctx.arc(cx, cy, 5.5, 0, 2 * Math.PI)
            ctx.fill()
            ctx.strokeStyle = "#000000"
            ctx.lineWidth = 1.6
            ctx.beginPath()
            ctx.arc(cx, cy, 7.5, 0, 2 * Math.PI)
            ctx.stroke()
        }
    }
}