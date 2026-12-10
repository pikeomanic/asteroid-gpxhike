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

.pragma library

// Shared helpers for GPX parsing, track geometry and distance formatting.
// All functions are stateless and pure.

var DEG2RAD = Math.PI / 180
var EARTH_RADIUS = 6371000 // meters

function _attr(attrs, name) {
    var m = attrs.match(new RegExp("\\b" + name + "\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')"))
    return m ? (m[1] !== undefined ? m[1] : m[2]) : null
}

// Extracts <trkpt>/<rtept> lat/lon pairs from a chunk of GPX text.
function _parseTrackPoints(text) {
    var points = []
    var re = /<(?:trkpt|rtept)\b([^>]*)>/gi
    var m
    while ((m = re.exec(text)) !== null) {
        var lat = _attr(m[1], "lat")
        var lon = _attr(m[1], "lon")
        if (lat !== null && lon !== null) {
            var la = parseFloat(lat)
            var lo = parseFloat(lon)
            if (isFinite(la) && isFinite(lo))
                points.push({ lat: la, lon: lo })
        }
    }
    return points
}


/*!
 * Parses a GPX 1.0/1.1 document.

 * Returns an object of the shape
 *   { name: string, segments: [ [ {lat, lon}, ... ], ... ],
 *     waypoints: [ {lat, lon, name}, ... ], pointCount: int }
 * or null if the document does not contain a usable track.
 */
function parseGpx(text) {
    if (!text)
        return null

    var track = { name: "", fileName: "", segments: [], waypoints: [], pointCount: 0 }

    var nm = text.match(/<name>([^<]{0,120})<\/name>/)
    if (nm)
        track.name = nm[1].replace(/\s+/g, " ").trim()

    // Track segments (<trkseg>) and routes (<rte>) become separate polylines
    var m
    var segRe = /<trkseg[^>]*>([\s\S]*?)<\/trkseg>/gi
    while ((m = segRe.exec(text)) !== null) {
        var pts = _parseTrackPoints(m[1])
        if (pts.length > 0)
            track.segments.push(pts)
    }
    var rteRe = /<rte[^>]*>([\s\S]*?)<\/rte>/gi
    while ((m = rteRe.exec(text)) !== null) {
        var rpts = _parseTrackPoints(m[1])
        if (rpts.length > 0)
            track.segments.push(rpts)
    }
    // Fallback for files with naked <trkpt> outside of any <trkseg>
    if (track.segments.length === 0) {
        var flat = _parseTrackPoints(text)
        if (flat.length > 0)
            track.segments.push(flat)
    }

    // Waypoints, both paired and self-closing forms
    var wptRe = /<wpt\b([^>]*?)(?:\/>|>([\s\S]*?)<\/wpt>)/gi
    while ((m = wptRe.exec(text)) !== null) {
        var wlat = _attr(m[1], "lat")
        var wlon = _attr(m[1], "lon")
        if (wlat === null || wlon === null)
            continue
        var wname = ""
        if (m[2]) {
            var wnm = m[2].match(/<name>([^<]{0,40})<\/name>/)
            if (wnm)
                wname = wnm[1].trim()
        }
        var wla = parseFloat(wlat)
        var wlo = parseFloat(wlon)
        if (isFinite(wla) && isFinite(wlo))
            track.waypoints.push({ lat: wla, lon: wlo, name: wname })
    }

    for (var s = 0; s < track.segments.length; s++)
        track.pointCount += track.segments[s].length

    if (track.pointCount === 0)
        return null

    return track
}


/*!
 * Bounding box based overview used before the first GPS fix:
 * returns { center: {lat, lon}, radius: meters } such that the whole
 * track fits on the screen.
 */
function trackOverview(track) {
    var minLat = Infinity, maxLat = -Infinity
    var minLon = Infinity, maxLon = -Infinity
    for (var s = 0; s < track.segments.length; s++) {
        var seg = track.segments[s]
        for (var i = 0; i < seg.length; i++) {
            var p = seg[i]
            if (p.lat < minLat) minLat = p.lat
            if (p.lat > maxLat) maxLat = p.lat
            if (p.lon < minLon) minLon = p.lon
            if (p.lon > maxLon) maxLon = p.lon
        }
    }
    var center = { lat: (minLat + maxLat) / 2, lon: (minLon + maxLon) / 2 }
    var cosLat = Math.cos(center.lat * DEG2RAD)
    var dx = (maxLon - minLon) * DEG2RAD * cosLat * EARTH_RADIUS / 2
    var dy = (maxLat - minLat) * DEG2RAD * EARTH_RADIUS / 2
    return { center: center, radius: Math.sqrt(dx * dx + dy * dy) * 1.25 + 10 }
}

/*!
 * Lat/lon bounding box of every segment (used by the canvas to skip the
 * segments that are outside the visible area): [{minLat, maxLat, minLon,
 * maxLon}, ...] in segment order.
 */
function segmentBounds(segments) {
    var bounds = []
    for (var s = 0; s < segments.length; s++) {
        var seg = segments[s]
        var b = { minLat: Infinity, maxLat: -Infinity, minLon: Infinity, maxLon: -Infinity }
        for (var i = 0; i < seg.length; i++) {
            var p = seg[i]
            if (p.lat < b.minLat) b.minLat = p.lat
            if (p.lat > b.maxLat) b.maxLat = p.lat
            if (p.lon < b.minLon) b.minLon = p.lon
            if (p.lon > b.maxLon) b.maxLon = p.lon
        }
        if (seg.length === 0)
            b = { minLat: NaN, maxLat: NaN, minLon: NaN, maxLon: NaN }
        bounds.push(b)
    }
    return bounds
}

/*!
 * Distance in meters from (lat, lon) to the nearest point ON the track
 * (point-to-polyline, not just point-to-vertex).
 * Returns { dist: meters, point: {lat, lon} } or null for empty tracks.
 */
// Nearest point on the track to (lat, lon). Returns
//   { dist, point, next, along }
// dist: meters, point: {lat, lon} on the track (vertex or projected onto a
// segment), next: {lat, lon} of the track point that FOLLOWS in track order
// (so a direction arrow can point the way ahead). At the end of a segment
// the heading of the last leg is extrapolated; for a single-point segment
// next is null. along: meters from the start of the track to the nearest
// point, if a trackLengths() result is passed as the fourth argument
// (NaN otherwise).
function nearestOnTrack(segments, lat, lon, lengths) {
    var bestD2 = Infinity
    var bestPoint = null
    var bestNext = null
    var bestAlong = NaN
    var cosLat = Math.cos(lat * DEG2RAD)
    var haveLen = lengths !== undefined && lengths !== null

    // Track point ahead of seg[i] in track order
    function nextAhead(seg, i) {
        if (i + 1 < seg.length)
            return seg[i + 1]
        if (i > 0)
            return { lat: 2 * seg[i].lat - seg[i - 1].lat,
                     lon: 2 * seg[i].lon - seg[i - 1].lon }
        return null
    }

    // Meters along the whole track for vertex i of segment s, or for the
    // point at parameter t (0..1) on the leg from vertex i-1 to vertex i.
    function alongAt(s, i, t) {
        if (!haveLen)
            return NaN
        var base = lengths.start[s] + lengths.cum[s][t === undefined ? i : i - 1]
        if (t !== undefined)
            base += t * (lengths.cum[s][i] - lengths.cum[s][i - 1])
        return base
    }

    for (var s = 0; s < segments.length; s++) {
        var seg = segments[s]
        for (var i = 0; i < seg.length; i++) {
            var p = seg[i]
            var py = (p.lat - lat) * DEG2RAD * EARTH_RADIUS
            var px = (p.lon - lon) * DEG2RAD * cosLat * EARTH_RADIUS

            // Vertex distance (also covers single point segments)
            var d2 = px * px + py * py
            if (d2 < bestD2) {
                bestD2 = d2
                bestPoint = p
                bestNext = nextAhead(seg, i)
                bestAlong = alongAt(s, i)
            }

            // Distance to the line segment from the previous track point
            if (i > 0) {
                var q = seg[i - 1]
                var qy = (q.lat - lat) * DEG2RAD * EARTH_RADIUS
                var qx = (q.lon - lon) * DEG2RAD * cosLat * EARTH_RADIUS
                var dx = px - qx
                var dy = py - qy
                var len2 = dx * dx + dy * dy
                var t = len2 > 0 ? -(qx * dx + qy * dy) / len2 : 0
                if (t < 0) t = 0
                else if (t > 1) t = 1
                var cx = qx + t * dx
                var cy = qy + t * dy
                var cd2 = cx * cx + cy * cy
                if (cd2 < bestD2) {
                    bestD2 = cd2
                    bestPoint = {
                        lat: lat + (cy / EARTH_RADIUS) / DEG2RAD,
                        lon: lon + (cx / (EARTH_RADIUS * cosLat)) / DEG2RAD
                    }
                    // Between q and p the way continues towards p; at the
                    // vertex itself (t == 1) the next point after p is meant.
                    bestNext = (t < 1 - 1e-9) ? p : nextAhead(seg, i)
                    bestAlong = alongAt(s, i, t)
                }
            }
        }
    }

    if (bestPoint === null)
        return null
    return { dist: Math.sqrt(bestD2), point: bestPoint, next: bestNext, along: bestAlong }
}

// Distance in meters between two {lat, lon} points (same local
// equirectangular approximation as nearestOnTrack).
function distanceM(a, b) {
    var dy = (b.lat - a.lat) * DEG2RAD * EARTH_RADIUS
    var dx = (b.lon - a.lon) * DEG2RAD * EARTH_RADIUS
             * Math.cos((a.lat + b.lat) / 2 * DEG2RAD)
    return Math.sqrt(dx * dx + dy * dy)
}

/*!
 * Cumulative lengths of a track for progress statistics:
 *   { cum:   [ [meters from the segment's first point to vertex i, ...], ... ],
 *     start: [ meters along the whole track at the first vertex of each segment ],
 *     total: meters }
 * Segments are treated as one continuous line: the gap between the end of a
 * segment and the start of the next one (a GPS dropout in a recording) counts
 * as a leg. Pass the result to nearestOnTrack() to get the projected position
 * "along" the track.
 */
function trackLengths(segments) {
    var cum = [], start = [], total = 0
    for (var s = 0; s < segments.length; s++) {
        var seg = segments[s], c = [0]
        for (var i = 1; i < seg.length; i++)
            c.push(c[i - 1] + distanceM(seg[i - 1], seg[i]))
        start.push(total)
        cum.push(c)
        if (c.length > 0)
            total += c[c.length - 1]
        if (s + 1 < segments.length && seg.length > 0 && segments[s + 1].length > 0)
            total += distanceM(seg[seg.length - 1], segments[s + 1][0])
    }
    return { cum: cum, start: start, total: total }
}

/*!
 * Progress along the track of a nearestOnTrack() result that was computed
 * with the optional lengths argument: meters from the start of the track.
 * NaN if the lengths were not passed.
 */
function progressAlong(res) {
    return res && isFinite(res.along) ? res.along : NaN
}

// Human readable distance, rounded to reduce display jitter.
function fmtDist(meters) {
    if (!isFinite(meters))
        return ""
    if (meters < 1000)
        return (Math.round(meters / 5) * 5) + " m"
    if (meters < 10000)
        return (meters / 1000).toFixed(2) + " km"
    return Math.round(meters / 1000) + " km"
}