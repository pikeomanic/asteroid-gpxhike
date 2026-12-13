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
// Orientation: north-up, or -- while a course from the GPS positions is
// known (rotationDeg, main.qml: course, heading.js) -- course-up: the
// direction of travel points up and a small "N" orbits the own-position
// dot towards north. Everything goes through metrics(), which does the
// rotation; symbols (flag, letters) stay upright.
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
    // Course-up map: direction of travel in degrees clockwise from north
    // that points UP on the screen. NaN = north-up (no course yet).
    property real rotationDeg: NaN

    readonly property color trackColor: "#00c2ff"
    readonly property color waypointColor: "#ffffff"
    readonly property color nearestColor: "#ffd23f"
    // Start ring and finish flag
    readonly property color markerColor: "#ffffff"
    // Set by the NavPage: grey without reception, green on track, yellow
    // slightly beside, red off track (see main.qml: positionColor).
    property color userColor: "#8aff5e"

    // Bounding box (lat/lon) of every segment, for culling off-screen parts
    property var segBounds: []
    // First and last track point: they carry the start ring and the finish flag
    property var trackStart: null
    property var trackGoal: null
    property bool paintPending: false
    // How far (pixels) beyond the canvas the view is taken into account
    // when clipping the track
    readonly property real edgeMarginPx: 8
    // Start: open ring with a dot (outer radius 9.5 px, so that it stays
    // visible around the own-position dot, whose ring ends at 8.3 px).
    // Finish: pole with a chequered flag.
    readonly property real startRingPx: 9.5
    readonly property real goalPolePx: 13
    readonly property real goalFlagW: 9
    readonly property real goalFlagH: 6.5

    function schedulePaint() {
        if (!repaintEnabled) {
            paintPending = true
            return
        }
        requestPaint()
    }

    onSegmentsChanged: {
        segBounds = GPXJS.segmentBounds(segments)
        var n = segments.length
        trackStart = n > 0 && segments[0].length > 0 ? segments[0][0] : null
        trackGoal = n > 0 && segments[n - 1].length > 0
                     ? segments[n - 1][segments[n - 1].length - 1] : null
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
    onRotationDegChanged: schedulePaint()
    onWidthChanged: schedulePaint()
    onHeightChanged: schedulePaint()
    onVisibleChanged: if (visible) schedulePaint()
    onRepaintEnabledChanged: {
        if (repaintEnabled && paintPending) {
            paintPending = false
            requestPaint()
        }
    }

    // ---------- view mapping ----------
    // Screen mapping of the current view: centre, pixel radius, x()/y()
    // for lat/lon and the lat/lon bounds of the (padded) view.
    //
    // A point's east/north offset from the centre in pixels is (e, n).
    // North-up: x = cx + e, y = cy - n. Course-up turns the picture so that
    // the course points up (course 90 = walking east: east is up, north is
    // to the left):
    //     x = cx + e*cos(r) - n*sin(r)
    //     y = cy - (e*sin(r) + n*cos(r))
    // The inverse (screen offset dx, dy from the centre) is
    //     e =  cos(r)*dx - sin(r)*dy,   n = -sin(r)*dx - cos(r)*dy
    // and gives the lat/lon box of the view: the four corners of the
    // padded screen rectangle, un-rotated (for rotation 0 exactly the old
    // axis-aligned box; turned, its circumscribing box).
    function metrics() {
        var cx = width / 2, cy = height / 2
        var radiusPx = Math.min(width, height) / 2 - 2
        var scale = radiusPx / viewRadius
        var metersPerDeg = Math.PI / 180 * 6371000
        var cosLat = Math.cos(centerPos.lat * Math.PI / 180)
        var latScale = metersPerDeg * scale           // px per degree of latitude
        var lonScale = metersPerDeg * cosLat * scale  // px per degree of longitude
        var minX = -edgeMarginPx, maxX = width + edgeMarginPx
        var minY = -edgeMarginPx, maxY = height + edgeMarginPx
        var r = isFinite(rotationDeg) ? rotationDeg * Math.PI / 180 : 0
        var cosR = Math.cos(r), sinR = Math.sin(r)
        var cLat = centerPos.lat, cLon = centerPos.lon
        var minLat = Infinity, maxLat = -Infinity, minLon = Infinity, maxLon = -Infinity
        var cornersX = [minX, maxX, maxX, minX], cornersY = [minY, minY, maxY, maxY]
        for (var k = 0; k < 4; k++) {
            var dx = cornersX[k] - cx, dy = cornersY[k] - cy
            var la = cLat + (-sinR * dx - cosR * dy) / latScale
            var lo = cLon + (cosR * dx - sinR * dy) / lonScale
            if (la < minLat) minLat = la
            if (la > maxLat) maxLat = la
            if (lo < minLon) minLon = lo
            if (lo > maxLon) maxLon = lo
        }
        return {
            "cx": cx, "cy": cy, "radiusPx": radiusPx, "scale": scale,
            "x": function(lat, lon) {
                var e = (lon - cLon) * lonScale, n = (lat - cLat) * latScale
                return cx + e * cosR - n * sinR
            },
            "y": function(lat, lon) {
                var e = (lon - cLon) * lonScale, n = (lat - cLat) * latScale
                return cy - (e * sinR + n * cosR)
            },
            "minX": minX, "maxX": maxX, "minY": minY, "maxY": maxY,
            "minLat": minLat, "maxLat": maxLat, "minLon": minLon, "maxLon": maxLon
        }
    }

    // ---------- course-up symbols ----------
    // The "N" marker orbits the own-position dot at this distance (pixels)
    readonly property real northOrbitPx: 19
    // Where the north marker goes: `northOrbitPx` from the screen centre
    // towards north. null while the map is north-up.
    function northMarker() {
        if (!isFinite(rotationDeg))
            return null
        var r = rotationDeg * Math.PI / 180
        // north = (east 0, north 1) -> screen (-sin(r), -cos(r))
        return { "x": width / 2 - Math.sin(r) * northOrbitPx,
                 "y": height / 2 - Math.cos(r) * northOrbitPx }
    }

    // Adds the visible parts of all track segments to the path in ctx
    // (moveTo/lineTo only -- the caller begins and strokes the path).
    // Segments outside the view are skipped by their bounding box; inside a
    // segment every leg whose far end is off screen is CLIPPED at the view
    // edge, so a long leg (sparse track, or any track when zoomed in) leads
    // out of the screen instead of vanishing; points closer than half a
    // pixel are merged. ctx only needs moveTo() and lineTo(), which lets the
    // host test record the path.
    function traceTrack(ctx, m) {
        var s, i, seg, b, x, y, inView, prevIn, prevX, prevY, open, lastX, lastY, c
        for (s = 0; s < segments.length; s++) {
            seg = segments[s]
            b = segBounds.length > s ? segBounds[s] : null
            if (b && (b.maxLat < m.minLat || b.minLat > m.maxLat
                      || b.maxLon < m.minLon || b.minLon > m.maxLon))
                continue

            open = false
            lastX = 0
            lastY = 0
            prevIn = false
            prevX = 0
            prevY = 0
            for (i = 0; i < seg.length; i++) {
                x = m.x(seg[i].lat, seg[i].lon)
                y = m.y(seg[i].lat, seg[i].lon)
                inView = x >= m.minX && x <= m.maxX && y >= m.minY && y <= m.maxY
                if (i === 0) {
                    if (inView) {
                        ctx.moveTo(x, y)
                        open = true
                        lastX = x
                        lastY = y
                    }
                } else if (prevIn && inView) {
                    if (!open) {
                        ctx.moveTo(prevX, prevY)
                        open = true
                    }
                    if (Math.abs(x - lastX) >= 0.5 || Math.abs(y - lastY) >= 0.5) {
                        ctx.lineTo(x, y)
                        lastX = x
                        lastY = y
                    }
                } else {
                    c = GPXJS.clipSegment(prevX, prevY, x, y, m.minX, m.minY, m.maxX, m.maxY)
                    if (c) {
                        if (!open || Math.abs(c.x0 - lastX) > 0.01 || Math.abs(c.y0 - lastY) > 0.01) {
                            ctx.moveTo(c.x0, c.y0)
                            open = true
                        }
                        ctx.lineTo(c.x1, c.y1)
                        lastX = c.x1
                        lastY = c.y1
                    } else {
                        open = false
                    }
                }
                prevIn = inView
                prevX = x
                prevY = y
            }
        }
    }

    // ---------- start and finish symbols ----------
    // Screen positions of the two symbols; on = (at least partly) on the canvas
    function markerPositions(m) {
        function at(p, w, h) {
            if (!p)
                return null
            var x = m.x(p.lat, p.lon), y = m.y(p.lat, p.lon)
            return { "x": x, "y": y,
                     "on": x >= -w && x <= width + w && y >= -h && y <= height + 2 }
        }
        return { "start": at(trackStart, startRingPx + 2, startRingPx + 2),
                 "goal": at(trackGoal, goalFlagW + 2, goalPolePx + 2) }
    }

    // Start: open ring with a dot (the ring is wide enough to stay visible
    // around the own-position dot when we are standing on the start).
    function drawStartMarker(ctx, x, y) {
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.arc(x, y, startRingPx, 0, 2 * Math.PI)
        ctx.strokeStyle = "#000000"
        ctx.lineWidth = 4
        ctx.stroke()
        ctx.beginPath()
        ctx.arc(x, y, startRingPx, 0, 2 * Math.PI)
        ctx.strokeStyle = markerColor
        ctx.lineWidth = 1.8
        ctx.stroke()
        ctx.beginPath()
        ctx.arc(x, y, 3.2, 0, 2 * Math.PI)
        ctx.fillStyle = "#000000"
        ctx.fill()
        ctx.beginPath()
        ctx.arc(x, y, 2, 0, 2 * Math.PI)
        ctx.fillStyle = markerColor
        ctx.fill()
    }

    // Finish: pole on the last track point with a small chequered flag
    function drawGoalMarker(ctx, x, y) {
        ctx.save()
        ctx.translate(x, y)
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.lineTo(0, -goalPolePx)
        ctx.strokeStyle = "#000000"
        ctx.lineWidth = 3.4
        ctx.stroke()
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.lineTo(0, -goalPolePx)
        ctx.strokeStyle = markerColor
        ctx.lineWidth = 1.6
        ctx.stroke()
        var cw = goalFlagW / 3, ch = goalFlagH / 2
        for (var r = 0; r < 2; r++) {
            for (var c = 0; c < 3; c++) {
                ctx.fillStyle = (r + c) % 2 === 0 ? markerColor : "#000000"
                ctx.fillRect(c * cw, -goalPolePx + r * ch, cw, ch)
            }
        }
        ctx.strokeStyle = "#000000"
        ctx.lineWidth = 1
        ctx.strokeRect(-0.5, -goalPolePx - 0.5, goalFlagW + 1, goalFlagH + 1)
        ctx.restore()
    }

    // --- Direction marker on the nearest track point ----------------------
    // Geometry of the arrowhead in local pixels (pointing along +x): tip at
    // 14, tail corners at -8 / +/-9 (the yellow fill is 3 px smaller). The
    // own-position dot in the screen centre has its dark ring out to 8.3 px.
    readonly property real arrowTipPx: 14
    readonly property real arrowTailPx: -8
    readonly property real arrowHalfPx: 9
    readonly property real dotRadiusPx: 8.3
    // Free space wanted between dot and arrow so that both stay readable
    readonly property real markerGapPx: 3
    // How far (pixels) the arrow may walk along the track to get clear
    readonly property real markerMaxShiftPx: 60

    // Where the direction marker goes: on the nearest track point, pointing
    // along the track. Whenever it would touch or cover the own-position
    // dot in the centre -- the normal case while walking on the track -- it
    // is moved ahead along the track (direction of travel) until both
    // symbols are separate. Returns null without a nearest point, else
    // { x, y, ang, onScreen, hasDir, shifted, clear } in pixels.
    function arrowPlacement() {
        if (!nearestPoint || !centerPos || !(viewRadius > 0) || !isFinite(viewRadius))
            return null
        var m = metrics()
        var cx = m.cx, cy = m.cy, radiusPx = m.radiusPx
        function sx(lat, lon) { return m.x(lat, lon) }
        function sy(lat, lon) { return m.y(lat, lon) }
        function direction(plat, plon, nlat, nlon) {
            if (!isFinite(nlat) || !isFinite(nlon) || (nlat === plat && nlon === plon))
                return NaN
            return Math.atan2(sy(nlat, nlon) - sy(plat, plon), sx(nlat, nlon) - sx(plat, plon))
        }
        // Corners of the arrow outline at (x, y) rotated by ang
        function corners(x, y, ang) {
            var c = Math.cos(ang), s = Math.sin(ang)
            return [x + c * arrowTipPx, y + s * arrowTipPx,
                    x + c * arrowTailPx - s * arrowHalfPx, y + s * arrowTailPx + c * arrowHalfPx,
                    x + c * arrowTailPx + s * arrowHalfPx, y + s * arrowTailPx - c * arrowHalfPx]
        }
        function clears(x, y, ang) {
            var k = corners(x, y, ang)
            return GPXJS.pointTriangleDist(cx, cy, k[0], k[1], k[2], k[3], k[4], k[5])
                    >= dotRadiusPx + markerGapPx
        }

        var x = sx(nearestPoint.lat, nearestPoint.lon)
        var y = sy(nearestPoint.lat, nearestPoint.lon)
        var ddx = x - cx, ddy = y - cy
        var distPx = Math.sqrt(ddx * ddx + ddy * ddy)
        var onScreen = distPx <= radiusPx - 8
        var ang = direction(nearestPoint.lat, nearestPoint.lon,
                            nearestPoint.nextLat, nearestPoint.nextLon)
        var hasDir = isFinite(ang)
        var shifted = false
        var clear = !onScreen || !hasFix

        if (onScreen && hasDir) {
            clear = clears(x, y, ang)
            if (!clear && nearestPoint.seg !== undefined
                    && nearestPoint.seg >= 0 && nearestPoint.seg < segments.length) {
                // Walk along the track in 3 px steps until the arrow is clear
                // of the dot; if the track ends earlier, use its last point.
                var metersPerPx = viewRadius / radiusPx
                var fx = x, fy = y, fa = ang
                for (var d = 3; d <= markerMaxShiftPx; d += 3) {
                    var a = GPXJS.pointAhead(segments, nearestPoint.seg, nearestPoint.idx,
                                             nearestPoint.t, d * metersPerPx)
                    if (!isFinite(a.lat))
                        break
                    var ax = sx(a.lat, a.lon), ay = sy(a.lat, a.lon)
                    var aa = direction(a.lat, a.lon, a.nextLat, a.nextLon)
                    if (!isFinite(aa))
                        aa = fa
                    fx = ax
                    fy = ay
                    fa = aa
                    if (clears(ax, ay, aa)) {
                        clear = true
                        break
                    }
                }
                x = fx
                y = fy
                ang = fa
                shifted = true
            }
        }
        return { "x": x, "y": y, "ang": ang, "onScreen": onScreen, "hasDir": hasDir,
                 "shifted": shifted, "clear": clear }
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        if (!centerPos || !(viewRadius > 0) || !isFinite(viewRadius))
            return

        var m = metrics()
        var cx = m.cx, cy = m.cy, radiusPx = m.radiusPx

        // Dim circular backdrop
        ctx.fillStyle = "rgba(0,0,0,0.30)"
        ctx.beginPath()
        ctx.arc(cx, cy, radiusPx, 0, 2 * Math.PI)
        ctx.fill()

        // Track: the visible parts of all segments in one path. Legs are
        // clipped at the view edge (see traceTrack), so long legs of a
        // sparse track lead out of the screen instead of vanishing. The
        // cost stays proportional to the visible part of the track.
        ctx.strokeStyle = trackColor
        ctx.lineWidth = Math.max(2.5, radiusPx / 40)
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        ctx.beginPath()
        traceTrack(ctx, m)
        ctx.stroke()

        // Segments consisting of a single point: a dot
        ctx.fillStyle = trackColor
        for (var s = 0; s < segments.length; s++) {
            var seg1 = segments[s]
            if (seg1.length !== 1)
                continue
            var b1 = segBounds.length > s ? segBounds[s] : null
            if (b1 && (b1.maxLat < m.minLat || b1.minLat > m.maxLat
                       || b1.maxLon < m.minLon || b1.minLon > m.maxLon))
                continue
            var x1 = m.x(seg1[0].lat, seg1[0].lon), y1 = m.y(seg1[0].lat, seg1[0].lon)
            if (x1 < m.minX || x1 > m.maxX || y1 < m.minY || y1 > m.maxY)
                continue
            ctx.beginPath()
            ctx.arc(x1, y1, ctx.lineWidth, 0, 2 * Math.PI)
            ctx.fill()
        }

        // Waypoints as dots (off-screen ones are skipped)
        ctx.fillStyle = waypointColor
        for (var i = 0; i < waypoints.length; i++) {
            var wp = waypoints[i]
            var wx = m.x(wp.lat, wp.lon)
            var wy = m.y(wp.lat, wp.lon)
            if (wx < m.minX || wx > m.maxX || wy < m.minY || wy > m.maxY)
                continue
            ctx.beginPath()
            ctx.arc(wx, wy, 2.5, 0, 2 * Math.PI)
            ctx.fill()
        }

        // Start (open ring with a dot) and finish (chequered flag) of the
        // track, below the direction arrow and the own position.
        var marks = markerPositions(m)
        if (marks.start && marks.start.on)
            drawStartMarker(ctx, marks.start.x, marks.start.y)
        if (marks.goal && marks.goal.on)
            drawGoalMarker(ctx, marks.goal.x, marks.goal.y)

        // Marker on the nearest track point: an arrowhead pointing along the
        // track towards the next GPX point (the direction to go) -- moved
        // ahead along the track whenever it would overlap the own-position
        // dot (see arrowPlacement) -- or, if the point is off screen, an
        // edge arrow pointing towards it.
        var marker = arrowPlacement()
        if (marker) {
            var nx = marker.x
            var ny = marker.y
            if (marker.onScreen) {
                if (marker.hasDir) {
                    ctx.save()
                    ctx.translate(nx, ny)
                    ctx.rotate(marker.ang)
                    // Dark outline so the arrow stands out on the track line
                    ctx.fillStyle = "#000000"
                    ctx.beginPath()
                    ctx.moveTo(arrowTipPx, 0)
                    ctx.lineTo(arrowTailPx, -arrowHalfPx)
                    ctx.lineTo(arrowTailPx, arrowHalfPx)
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
            } else {
                var ddx = nx - cx
                var ddy = ny - cy
                if (ddx * ddx + ddy * ddy > 0) {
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

        // Course-up only (rotationDeg finite): we are moving "up" -- a small
        // beak on the dot -- and a letter "N" orbiting the dot towards
        // north tells where north is (drawn last: it may cover the tail of
        // the direction arrow when north lies ahead).
        var north = northMarker()
        if (north) {
            if (hasFix) {
                ctx.beginPath()
                ctx.moveTo(cx, cy - 16)
                ctx.lineTo(cx - 6.2, cy - 4.2)
                ctx.lineTo(cx + 6.2, cy - 4.2)
                ctx.closePath()
                ctx.fillStyle = "#000000"
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(cx, cy - 14.2)
                ctx.lineTo(cx - 4.6, cy - 5.4)
                ctx.lineTo(cx + 4.6, cy - 5.4)
                ctx.closePath()
                ctx.fillStyle = userColor
                ctx.fill()
            }
            ctx.beginPath()
            ctx.arc(north.x, north.y, 7, 0, 2 * Math.PI)
            ctx.fillStyle = "rgba(0,0,0,0.70)"
            ctx.fill()
            ctx.strokeStyle = "#ffffff"
            ctx.lineWidth = 1
            ctx.stroke()
            ctx.font = "bold 10px sans-serif"
            ctx.textAlign = "center"
            ctx.textBaseline = "middle"
            ctx.fillStyle = "#ffffff"
            ctx.fillText("N", north.x, north.y)
        }
    }
}