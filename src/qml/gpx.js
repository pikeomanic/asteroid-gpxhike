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

.pragma library

// Shared helpers for GPX parsing, track geometry and distance formatting.
// All functions are stateless and pure.

var DEG2RAD = Math.PI / 180
var EARTH_RADIUS = 6371000 // meters

function _attr(attrs, name) {
    var m = attrs.match(new RegExp("\\b" + name + "\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')"))
    return m ? (m[1] !== undefined ? m[1] : m[2]) : null
}

// Extracts <trkpt>/<rtept> lat/lon pairs (and, since 1.8.0, the <ele>
// elevation inside the point) from a chunk of GPX text. Points become
// { lat, lon, ele }; ele is NaN when the point carries no usable <ele>
// (planning tools and GPS recordings usually have one, hand-made routes
// often not -- the elevation statistics then show "--").
function _parseTrackPoints(text) {
    var points = []
    // Group 2: the attributes (a self-closing <trkpt .../> ends there),
    // group 3: the content up to the closing tag (for <ele>)
    var re = /<(trkpt|rtept)\b([^>]*?)(?:\/>|>([\s\S]*?)<\/\1\s*>)/gi
    var m
    while ((m = re.exec(text)) !== null) {
        var lat = _attr(m[2], "lat")
        var lon = _attr(m[2], "lon")
        if (lat !== null && lon !== null) {
            var la = parseFloat(lat)
            var lo = parseFloat(lon)
            if (isFinite(la) && isFinite(lo)) {
                var ele = NaN
                if (m[3]) {
                    var em = m[3].match(/<ele>\s*(-?[\d.]+)\s*<\/ele>/)
                    if (em)
                        ele = parseFloat(em[1])
                }
                points.push({ lat: la, lon: lo, ele: isFinite(ele) ? ele : NaN })
            }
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
 * The track walked the other way round (2.0.0, the "reverse" switch of the
 * track list): a COPY with the segments in reverse order and the points of
 * every segment reversed. Start and goal swap places; the lengths, the
 * elevation profile and the turn alert follow the new direction on their
 * own (everything is computed from `segments`). The point objects are
 * copied as well, so nothing of the original track is touched: the GPX
 * file on the watch stays as it is. Name, file name, path and the
 * waypoints are taken over unchanged.
 */
function reverseTrack(track) {
    if (!track)
        return track
    var segs = []
    for (var s = track.segments.length - 1; s >= 0; s--) {
        var seg = track.segments[s], rev = []
        for (var i = seg.length - 1; i >= 0; i--) {
            var p = seg[i]
            rev.push({ lat: p.lat, lon: p.lon,
                       ele: (typeof p.ele === "number" && isFinite(p.ele)) ? p.ele : NaN })
        }
        segs.push(rev)
    }
    return { name: track.name, fileName: track.fileName, path: track.path,
             segments: segs, waypoints: track.waypoints, pointCount: track.pointCount }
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
//
// The optional fifth argument disambiguates between track positions that
// are (almost) equally close, which matters where a track runs close to
// itself (round tours: start and goal are the same place, switchbacks):
//   { earliest: true, withinM: m }  the earliest position (smallest
//      "along") among all candidates within max(nearest distance, m) meters
//   { preferAlong: a, toleranceM: t }  among the candidates within t meters
//      (default 5) of the nearest one, the one closest to "a" (continuity)
// Without options the plain nearest position is returned.
function nearestOnTrack(segments, lat, lon, lengths, options) {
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

    // One pass over all vertices and legs. visit(d2, s, i, t) is called for
    // every candidate; place(s, i, t) returns {lat, lon} of a candidate.
    function place(s, i, t) {
        if (t === undefined)
            return segments[s][i]
        var q = segments[s][i - 1]
        var p = segments[s][i]
        var qy = (q.lat - lat) * DEG2RAD * EARTH_RADIUS
        var qx = (q.lon - lon) * DEG2RAD * cosLat * EARTH_RADIUS
        var dx = (p.lon - q.lon) * DEG2RAD * cosLat * EARTH_RADIUS
        var dy = (p.lat - q.lat) * DEG2RAD * EARTH_RADIUS
        var cx = qx + t * dx, cy = qy + t * dy
        return { lat: lat + (cy / EARTH_RADIUS) / DEG2RAD,
                 lon: lon + (cx / (EARTH_RADIUS * cosLat)) / DEG2RAD }
    }
    function pass(visit) {
        for (var s = 0; s < segments.length; s++) {
            var seg = segments[s]
            var qx = 0, qy = 0, haveQ = false
            for (var i = 0; i < seg.length; i++) {
                var p = seg[i]
                var px = (p.lon - lon) * DEG2RAD * cosLat * EARTH_RADIUS
                var py = (p.lat - lat) * DEG2RAD * EARTH_RADIUS
                var d2 = px * px + py * py
                if (visit(d2, s, i, undefined))
                    return true
                if (haveQ) {
                    var dx = px - qx, dy = py - qy
                    var len2 = dx * dx + dy * dy
                    var t = len2 > 0 ? -(qx * dx + qy * dy) / len2 : 0
                    if (t < 0) t = 0
                    else if (t > 1) t = 1
                    var cx = qx + t * dx, cy = qy + t * dy
                    if (visit(cx * cx + cy * cy, s, i, t))
                        return true
                }
                qx = px; qy = py; haveQ = true
            }
        }
        return false
    }

    // Pass 1: the plain nearest distance
    var bestD2 = Infinity
    pass(function(d2) { if (d2 < bestD2) bestD2 = d2; return false })
    if (!isFinite(bestD2))
        return null

    // Pass 2: pick the candidate according to the disambiguation rule
    var limit2 = bestD2
    var better
    if (options && options.earliest) {
        var lim = Math.max(Math.sqrt(bestD2), options.withinM || 0)
        limit2 = lim * lim
        better = function(d2, along, cur) { return along < cur.along }
    } else if (options && isFinite(options.preferAlong)) {
        var tol = options.toleranceM !== undefined ? options.toleranceM : 5
        var lim2 = Math.sqrt(bestD2) + Math.max(0, tol)
        limit2 = lim2 * lim2
        better = function(d2, along, cur) {
            return Math.abs(along - options.preferAlong) < Math.abs(cur.along - options.preferAlong)
        }
    } else {
        better = function(d2, along, cur) { return d2 < cur.d2 }
    }
    var best = null
    pass(function(d2, s, i, t) {
        if (d2 > limit2)
            return false
        var along = alongAt(s, i, t)
        if (best === null || better(d2, along, best)) {
            best = { d2: d2, s: s, i: i, t: t, along: along }
        }
        return false
    })
    if (best === null)
        return null
    // Between q and p the way continues towards p; at the vertex itself
    // (t == 1) the next point after p is meant.
    var next = (best.t !== undefined && best.t < 1 - 1e-9)
               ? segments[best.s][best.i] : nextAhead(segments[best.s], best.i)
    return { dist: Math.sqrt(best.d2), point: place(best.s, best.i, best.t),
             next: next, along: best.along,
             // Where on the track this is (for pointAhead): segment, vertex
             // and the parameter on the leg from vertex i-1 to vertex i
             // (undefined when the nearest point is a vertex itself).
             s: best.s, i: best.i, t: best.t }
}

/*!
 * Point `aheadM` metres ahead of a nearestOnTrack() result, walked along
 * the track in track order (a gap between two segments counts as a leg,
 * as in trackLengths). Pass the result's s, i and t. Returns
 *   { lat, lon:         the point reached,
 *     nextLat, nextLon: the track point following it (direction of travel;
 *                      NaN if the track has no second distinct point),
 *     ahead:            metres actually walked (less than aheadM when the
 *                      track ends earlier) }
 * The map uses it to move the direction arrow out of the own-position dot
 * while walking on the track.
 */
function pointAhead(segments, s, i, t, aheadM)
{
    var seg = segments[s]
    var onLeg = t !== undefined && i > 0 && t < 1 - 1e-9
    var lat, lon
    if (onLeg) {
        var q = seg[i - 1], p = seg[i]
        lat = q.lat + t * (p.lat - q.lat)
        lon = q.lon + t * (p.lon - q.lon)
    } else {
        lat = seg[i].lat
        lon = seg[i].lon
    }
    var cs = s, vi = onLeg ? i : i + 1       // next vertex ahead of the start
    var prevLat = lat, prevLon = lon
    var remain = aheadM
    var nextLat = NaN, nextLon = NaN
    var guard = 0
    while (remain > 1e-9 && guard++ < 1000000) {
        while (cs < segments.length && vi >= segments[cs].length) {
            cs += 1
            vi = 0
        }
        if (cs >= segments.length)
            break
        var v = segments[cs][vi]
        var leg = distanceM({ lat: lat, lon: lon }, v)
        if (leg > 1e-6) {
            if (leg > remain) {
                var f = remain / leg
                lat += f * (v.lat - lat)
                lon += f * (v.lon - lon)
                remain = 0
                nextLat = v.lat
                nextLon = v.lon
                break
            }
            remain -= leg
            prevLat = lat
            prevLon = lon
            lat = v.lat
            lon = v.lon
        }
        vi += 1
    }
    // Landed (within rounding) on a vertex: the direction must look past
    // it, not at it -- a direction towards a point a few nanometres away
    // would be pure floating-point noise on the screen.
    if (isFinite(nextLat)
            && distanceM({ lat: lat, lon: lon }, { lat: nextLat, lon: nextLon }) < 1e-3)
        nextLat = NaN
    if (!isFinite(nextLat)) {
        // Stopped on a vertex: the direction is towards the next distinct
        // vertex or, at the end of the track, the continuation of the last leg.
        var js = cs, j = vi
        while (js < segments.length) {
            if (j >= segments[js].length) {
                js += 1
                j = 0
                continue
            }
            var w = segments[js][j]
            if (distanceM({ lat: lat, lon: lon }, w) > 1e-3) {
                nextLat = w.lat
                nextLon = w.lon
                break
            }
            j += 1
        }
        if (!isFinite(nextLat)
                && distanceM({ lat: prevLat, lon: prevLon }, { lat: lat, lon: lon }) > 1e-3) {
            nextLat = 2 * lat - prevLat
            nextLon = 2 * lon - prevLon
        }
    }
    return { lat: lat, lon: lon, nextLat: nextLat, nextLon: nextLon,
             ahead: aheadM - remain }
}

/*!
 * Distance in pixels from a point to a triangle given by its three corners
 * (0 when the point lies inside). Used to check whether the direction arrow
 * touches the own-position dot.
 */
function pointTriangleDist(px, py, x1, y1, x2, y2, x3, y3)
{
    function side(ax, ay, bx, by)
    {
        return (bx - ax) * (py - ay) - (by - ay) * (px - ax)
    }
    var s1 = side(x1, y1, x2, y2)
    var s2 = side(x2, y2, x3, y3)
    var s3 = side(x3, y3, x1, y1)
    if ((s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0))
        return 0
    function segDist(ax, ay, bx, by)
    {
        var dx = bx - ax, dy = by - ay
        var l2 = dx * dx + dy * dy
        var u = l2 > 0 ? ((px - ax) * dx + (py - ay) * dy) / l2 : 0
        u = Math.max(0, Math.min(1, u))
        var ex = ax + u * dx - px, ey = ay + u * dy - py
        return Math.sqrt(ex * ex + ey * ey)
    }
    return Math.min(segDist(x1, y1, x2, y2),
                    segDist(x2, y2, x3, y3),
                    segDist(x3, y3, x1, y1))
}

/*!
 * The part of the screen line from (x0, y0) to (x1, y1) that lies inside the
 * rectangle minX..maxX, minY..maxY (pixels): null if the line misses it,
 * else { x0, y0, x1, y1 } (Liang-Barsky). The map clips every leg of the
 * track with it, so a long leg of a sparse track leads out of the screen
 * instead of vanishing as soon as its far end is off screen.
 */
function clipSegment(x0, y0, x1, y1, minX, minY, maxX, maxY)
{
    var dx = x1 - x0, dy = y1 - y0
    var t0 = 0, t1 = 1
    // One edge: p is the direction towards/away from it, q the distance
    function edge(p, q)
    {
        if (p === 0)
            return q >= 0                  // parallel: inside or outside
        var r = q / p
        if (p < 0) {
            if (r > t1)
                return false
            if (r > t0)
                t0 = r
        } else {
            if (r < t0)
                return false
            if (r < t1)
                t1 = r
        }
        return true
    }
    if (!edge(-dx, x0 - minX))     // left
        return null
    if (!edge(dx, maxX - x0))      // right
        return null
    if (!edge(-dy, y0 - minY))     // top
        return null
    if (!edge(dy, maxY - y0))      // bottom
        return null
    return { x0: x0 + t0 * dx, y0: y0 + t0 * dy, x1: x0 + t1 * dx, y1: y0 + t1 * dy }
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

/* --- elevation (1.8.0): ascent/descent from the <ele> values ---------- */

// Default threshold of the ascent/descent calculation (metres, user's
// choice): smaller changes between track points are GPS noise and ignored.
var ELE_THRESHOLD_M = 10

/*!
 * Elevation profile of a track for the ascent/descent statistics:
 *   [ { along: metres from the start of the track, ele: metres }, ... ]
 * one entry per vertex in track order (the same "along" as
 * nearestOnTrack/progressAlong, a gap between two segments counts as a leg,
 * as in trackLengths); ele is NaN for a point without <ele>. Computed once
 * per track (main.qml), passed to elevationAt()/elevationFrom().
 */
function elevationProfile(segments, lengths) {
    var prof = []
    if (!segments || !lengths)
        return prof
    for (var s = 0; s < segments.length; s++) {
        var seg = segments[s]
        for (var i = 0; i < seg.length; i++) {
            var e = seg[i].ele
            prof.push({ "along": lengths.start[s] + lengths.cum[s][i],
                        "ele": (typeof e === "number") ? e : NaN })
        }
    }
    return prof
}

/*!
 * Elevation at `along` metres from the start of the track (interpolated
 * on the leg), NaN if the track has no elevation data there.
 */
function elevationAt(prof, along) {
    if (!prof || prof.length === 0 || !isFinite(along))
        return NaN
    var first = prof[0], last = prof[prof.length - 1]
    if (along <= first.along)
        return first.ele
    if (along >= last.along)
        return last.ele
    // first entry with along > `along` (the profile is sorted)
    var lo = 0, hi = prof.length - 1
    while (hi - lo > 1) {
        var mid = (lo + hi) >> 1
        if (prof[mid].along <= along)
            lo = mid
        else
            hi = mid
    }
    var a = prof[lo], b = prof[hi]
    if (!isFinite(a.ele) || !isFinite(b.ele))
        return NaN
    var span = b.along - a.along
    var t = span > 0 ? (along - a.along) / span : 0
    return a.ele + t * (b.ele - a.ele)
}

/*!
 * Ascent and descent (metres) along the track from `fromM` to `toM`
 * metres from the start of the track (toM omitted: to the end), from the
 * <ele> values of the track points (elevationProfile). Returns
 *   { up, down }  -- both NaN without elevation data in the section.
 * Threshold method: a change only counts once it exceeds thresholdM
 * (default ELE_THRESHOLD_M) from the last counted level, which then
 * becomes the new reference -- GPS recordings wobble by several metres
 * per point, a plain sum would inflate the figures many times over. What
 * is left of the movement at the end (below the threshold) is applied
 * too, so that up - down is always the net height difference of the
 * section (start altitude + up - down = end altitude).
 */
function elevationFrom(prof, fromM, thresholdM, toM) {
    if (!prof || prof.length === 0)
        return { "up": NaN, "down": NaN }
    var t = (thresholdM !== undefined && isFinite(thresholdM)) ? Math.max(0, thresholdM) : ELE_THRESHOLD_M
    var first = prof[0].along, last = prof[prof.length - 1].along
    var from = isFinite(fromM) ? Math.max(first, Math.min(last, fromM)) : first
    var to = isFinite(toM) ? Math.max(from, Math.min(last, toM)) : last
    var up = 0, down = 0
    var ref = elevationAt(prof, from)
    var have = isFinite(ref)
    for (var i = 0; i < prof.length; i++) {
        var p = prof[i]
        if (p.along < from || p.along > to + 1e-6 || !isFinite(p.ele))
            continue
        if (!have) {
            ref = p.ele
            have = true
            continue
        }
        var d = p.ele - ref
        if (d >= t) {
            up += d
            ref = p.ele
        } else if (d <= -t) {
            down += -d
            ref = p.ele
        }
    }
    if (!have)
        return { "up": NaN, "down": NaN }
    // the end of the section: what is left to the level reached
    var endEle = elevationAt(prof, to)
    if (isFinite(endEle)) {
        var rest = endEle - ref
        if (rest > 0)
            up += rest
        else
            down += -rest
    }
    return { "up": up, "down": down }
}

// Human readable distance, rounded to reduce display jitter.
// Like fmtDist, but whole metres below 1 km (distance to the track)
function fmtDistM(meters) {
    if (!isFinite(meters))
        return ""
    if (meters < 1000)
        return Math.round(meters) + " m"
    return fmtDist(meters)
}

function fmtDist(meters) {
    if (!isFinite(meters))
        return ""
    if (meters < 1000)
        return (Math.round(meters / 5) * 5) + " m"
    if (meters < 10000)
        return (meters / 1000).toFixed(2) + " km"
    return Math.round(meters / 1000) + " km"
}