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
import QtPositioning
import Nemo.Mce 1.0
import Nemo.Ngf
import org.asteroid.controls
import org.asteroid.utils

import "gpx.js" as GPXJS
import "offtrack.js" as OffTrack
import "stats.js" as Stats

Application {
    id: app

    // Dark, almost black flat mesh like the other AsteroidOS apps (AMOLED:
    // dark pixels save power, white text and the map stay readable); a
    // hint of blue-grey towards the center matches the track colour.
    centerColor: "#2c3138"
    outerColor: "#070809"

    // ---------- state ----------

    property var track: null
    property var overview: null        // { center, radius } before the first GPS fix
    property var position: null        // { lat, lon, accuracy }
    property bool hasFix: false
    property bool navigating: false
    property real distanceToTrack: NaN
    property var nearestPoint: null    // geo position on the track closest to us
    property real viewRadius: 1000     // meters from view center to the screen edge
    property string gpsError: ""
    property string loadError: ""
    property int satsInView: 0
    property int satsInUse: 0         // receiver's claim, unreliable (see fixReliable)

    // MCE display state (unknown = on). Drives the GPS rate, the satellite
    // source, the zoom animation, canvas repaints and the battery polling.
    readonly property bool displayOn:
        !mceDisplay.valid || mceDisplay.state === MceDisplay.DisplayOn

    // Evidence of a real fix (accuracy <= maxReliableAccuracyM, see
    // PositionSource.onPositionChanged). The receiver's "satellites in use"
    // count is NOT usable for that: the MTK HAL's used_in_fix_mask flips
    // between 0 and 2 satellites while the fix is 2 m accurate with 11 in
    // view (journal 11.12. 13:36-13:41) - a 3D fix needs at least four.
    //
    // ... and the fix must be recent: a receiver without reception simply
    // stops delivering fixes, the last one (2 m accurate) then stayed "reliable"
    // forever and SAT remained green inside the house (journal 11.12. 14:39:
    // last fix, then nothing until geoclue's timeout 30 s later). fixWatch
    // turns the display to "no reception" (grey) when no fix arrives within
    // fixTimeoutMs; the position itself is kept (map centre, distance).
    property bool fixTimedOut: false
    property int fixTimeoutOverrideMs: 0      // host tests only
    readonly property int fixTimeoutMs: fixTimeoutOverrideMs > 0 ? fixTimeoutOverrideMs
        : (gpsIntervalMs > 5000 ? 25000 : 15000)     // 10 s rate: two fixes + margin
    readonly property bool fixReliable: hasFix && !fixTimedOut
                                       && position !== null && position.reliable === true

    // Altitude from the GPS fix. Only trusted with a reliable fix whose
    // coordinate carries an altitude (HAL: GPS_LOCATION_HAS_ALTITUDE, i.e. a
    // 3D fix); otherwise the NavPage shows the last known value in grey
    // ("--" if there never was one).
    readonly property bool altitudeAvailable: fixReliable && position.altValid === true
    readonly property real altitude: (position !== null && isFinite(position.alt))
                                     ? position.alt : NaN
    readonly property bool altitudeCurrent: altitudeAvailable && isFinite(altitude)
    property real lastAltitude: NaN
    onAltitudeAvailableChanged: console.log("gpxhike: altitude", altitude,
                                             "available =", altitudeAvailable)
    onAltitudeCurrentChanged: if (altitudeCurrent) lastAltitude = altitude

    // Colour of the own-position dot: grey without a reliable fix (no
    // reception / no accuracy reported), otherwise green on track (<= 10 m),
    // yellow slightly beside the track (10-15 m, no alarm yet) and red off
    // track (> 15 m, the alarm's thresholds from offtrack.js).
    readonly property color posColorNoRecv: "#9a9a9a"
    readonly property color posColorOnTrack: "#8aff5e"
    readonly property color posColorNear: "#ffd23f"
    readonly property color posColorOff: "#ff5a4f"
    readonly property color positionColor: {
        if (!fixReliable || !isFinite(distanceToTrack))
            return posColorNoRecv
        if (distanceToTrack <= OffTrack.ON_TRACK_M)
            return posColorOnTrack
        if (distanceToTrack <= OffTrack.OFF_TRACK_M)
            return posColorNear
        return posColorOff
    }

    // ---------- zoom ----------
    // Automatic zoom follows the distance to the track between minViewRadius
    // and maxViewRadius. The toggle button on the NavPage switches to a
    // manual radius (500 m zoomed out / 50 m zoomed in) that stays put for
    // the rest of the navigation session, until the button is pressed
    // again. Loading a track (again) shows the whole track first and
    // returns to the automatic zoom.
    readonly property real minViewRadius: 50
    readonly property real maxViewRadius: 20000
    readonly property real zoomFarRadius: 500
    readonly property real zoomNearRadius: 50
    property bool zoomManual: false       // the toggle has been used
    property bool zoomFar: false          // manual state: true = 500 m, false = 50 m

    function toggleZoom() {
        zoomManual = true
        zoomFar = !zoomFar
        viewRadius = zoomFar ? zoomFarRadius : zoomNearRadius
        console.log("gpxhike: manual zoom", viewRadius, "m")
    }

    // ---------- hike statistics (stats page) ----------
    // Pure state in stats.js; see there for the definitions. The record is
    // persisted (throttled) so that it survives the keeper relaunching the
    // app after lipstick closed it; it is dropped when the user leaves the
    // navigation page, and only restored for the same track within
    // restoreMaxAgeMs.
    property var stats: Stats.create()
    property var trackLengths: null       // GPXJS.trackLengths() of the loaded track
    readonly property int restoreMaxAgeMs: 12 * 3600 * 1000
    readonly property string statsSettingKey: "hikeStats"

    function restoreStats(path) {
        stats = Stats.create()
        var rec = gpxFiles.settingValue(statsSettingKey, "")
        if (rec === "")
            return
        try {
            rec = typeof rec === "string" ? JSON.parse(rec) : rec
        } catch (e) {
            console.log("gpxhike: stats record unreadable, starting fresh")
            return
        }
        if (!rec || rec.trackPath !== path || !rec.savedAtMs
                || Date.now() - rec.savedAtMs > restoreMaxAgeMs)
            return
        stats = Stats.restore(rec.stats)
        console.log("gpxhike: stats restored, elapsed =", Math.round(stats.elapsedMs / 1000), "s")
    }

    function persistStats() {
        if (!stats.started)
            return
        gpxFiles.setSetting(statsSettingKey, JSON.stringify({
            "trackPath": track ? track.path : "",
            "savedAtMs": Date.now(),
            "stats": Stats.serialize(stats)
        }))
    }

    function clearStats() {
        stats = Stats.create()
        gpxFiles.setSetting(statsSettingKey, "")
    }

    // Total length of the loaded track (meters), NaN without one
    readonly property real trackLength: trackLengths ? trackLengths.total : NaN

    // One tick per second while the statistics page is on top and the
    // display is on: its strings depend on the current time and on fields
    // of the stats object that do not notify.
    property real statsTick: 0
    Timer {
        interval: 1000
        running: app.navPageOpen && !app.navOnTop && app.displayOn
        repeat: true
        triggeredOnStart: true
        onTriggered: app.statsTick = Date.now()
    }

    // Map center: own position once a fix is available,
    // otherwise the middle of the track overview.
    readonly property var viewCenter: hasFix && position ? position : (overview ? overview.center : null)

    // Zoom animation only while the display is on; with the display off the
    // radius jumps straight to its new value (nothing is drawn anyway).
    Behavior on viewRadius {
        enabled: app.displayOn
        NumberAnimation { duration: 700; easing.type: Easing.OutQuint }
    }

    PositionSource {
        id: positionSource
        // beroset's qtpositioning-geoclue plugin (geoclue 0.12 + hybris GNSS)
        name: "geoclue"
        // Battery: 1 Hz only while the display is on; with the display off
        // (app resident, navigation continues) one fix every 10 s is plenty
        // for a hiker. The interval is handed to the provider, which
        // re-configures the GNSS engine with it (HybrisProvider::SetOptions).
        updateInterval: app.gpsIntervalMs
        active: app.navigating && app.gpsEnabled
        preferredPositioningMethods: PositionSource.SatellitePositioningMethods

        onValidChanged: {
            console.log("gpxhike: PositionSource valid =", valid)
            app.updateGpsError()
        }
        onActiveChanged: console.log("gpxhike: PositionSource active =", active,
                                     "valid =", valid, "navigating =", app.navigating)
        onSourceErrorChanged: {
            console.log("gpxhike: PositionSource error =", sourceError)
            // Qt 6 enum: AccessError 0, ClosedError 1, UnknownSourceError 2,
            // NoError 3, UpdateTimeoutError 4. The timeout ("no fix yet",
            // normal while the receiver searches indoors) is ignored. A
            // fatal start error of the geoclue master client would otherwise
            // leave the source dead for the rest of the navigation: recreate
            // it a few times (defensive; covered by the host smoke test).
            if (sourceError === PositionSource.UnknownSourceError && app.navigating
                    && app.gpsRestarts < 3) {
                app.gpsRestarts++
                console.log("gpxhike: recreating PositionSource, attempt", app.gpsRestarts)
                app.gpsEnabled = false
                gpsRestartTimer.start()
            }
        }
        onUpdateIntervalChanged: console.log("gpxhike: GPS interval =", updateInterval, "ms")

        onPositionChanged: {
            var c = positionSource.position.coordinate
            if (!c.isValid || !isFinite(c.latitude) || !isFinite(c.longitude))
                return
            var now = Date.now()

            // The plugin replays its cached last known position when the
            // source starts, and a receiver without reception does not
            // produce new data either. Such a fix can be hours old (last
            // hike) and must neither be shown nor count as "on track" for
            // the alarm: every fix older than the last accepted one or older
            // than maxFixAgeMs is dropped (up to 1.4.2 only the first three).
            var ts = positionSource.position.timestamp
            if (ts !== undefined && ts !== null && isFinite(ts.getTime())) {
                var fixMs = ts.getTime()
                var age = now - fixMs
                if (age > app.maxFixAgeMs || (app.lastFixTsMs > 0 && fixMs <= app.lastFixTsMs)) {
                    if (app.staleFixRejects++ < 3)
                        console.log("gpxhike: ignoring stale fix, age =", Math.round(age / 1000), "s")
                    return
                }
                app.lastFixTsMs = fixMs
            }

            // Evidence: the receiver's own accuracy estimate. Without a fix
            // it reports none (NaN), indoors the values get coarse; only a
            // plausibly accurate fix may drive the off-track alarm and the
            // statistics (see offtrack.js).
            var acc = positionSource.position.horizontalAccuracy
            var reliable = isFinite(acc) && acc >= 0 && acc <= app.maxReliableAccuracyM

            app.gpsError = ""
            app.hasFix = true
            app.gpsRestarts = 0
            if (app.fixTimedOut)
                console.log("gpxhike: fix back after", Math.round((now - app.lastFixMs) / 1000), "s")
            app.fixTimedOut = false
            fixWatch.restart()

            // Safety net for the interval above: should the receiver keep
            // pushing fixes faster, do the app's own work (distance,
            // repaint) only once per interval. 200 ms tolerance for jitter.
            if (now - app.lastFixMs < app.gpsIntervalMs - 200)
                return
            app.lastFixMs = now

            // Battery/logging: journald writes cost power on a watch, so log
            // the position only every 10th fix (still ~1/s when debugging).
            // Altitude: shown as soon as the first fix carries one (diagnostics
            // for the MTK HAL's GPS_LOCATION_HAS_ALTITUDE flag).
            if ((app.positionLogCount++ % 10) === 0)
                console.log("gpxhike: position", c.latitude, c.longitude,
                            "accuracy =", isFinite(acc) ? Math.round(acc) + " m" : "none",
                            reliable ? "" : "-> no evidence",
                            c.altitudeValid ? "alt = " + Math.round(c.altitude) : "no altitude")
            if (c.altitudeValid && !app.altitudeLogged) {
                app.altitudeLogged = true
                console.log("gpxhike: first fix with altitude", Math.round(c.altitude), "m")
            }
            if (!reliable && app.lastFixReliable)
                console.log("gpxhike: fix without evidence, accuracy =",
                            isFinite(acc) ? Math.round(acc) + " m" : "none",
                            "- alarm and statistics paused")
            app.lastFixReliable = reliable

            // Nothing changed (receiver repeating its last fix while we
            // stand still): no recalculation and no repaint needed.
            var p = app.position
            if (p && p.lat === c.latitude && p.lon === c.longitude
                    && p.altValid === c.altitudeValid
                    && (!c.altitudeValid || p.alt === c.altitude))
                return

            app.position = {
                "lat": c.latitude,
                "lon": c.longitude,
                "accuracy": acc,
                "reliable": reliable,
                "alt": c.altitude,
                "altValid": c.altitudeValid
            }
            app.onNewPosition()
        }
    }

    // Satellite diagnostics: the geoclue provider supports the Satellite
    // interface, so we can show how many satellites the receiver sees.
    //
    // Deliberately NOT switched with the display (<= 1.4.2 did that to save
    // power): every start/stop tears the geoclue satellite session down and
    // rebuilds it. The plugin emits EMPTY lists ("SAT 0/0") when no update
    // arrives within its interval, and after a few display toggles per
    // minute the source was dead with AccessError - "SAT freezes / jumps to
    // 0/0" (journal 11.12.). The GNSS engine reports the satellites anyway
    // while navigating; the counts are just two integers here.
    SatelliteSource {
        id: satelliteSource
        name: "geoclue"
        active: app.navigating && app.satEnabled
        updateInterval: 5000

        onValidChanged: console.log("gpxhike: SatelliteSource valid =", valid)
        onActiveChanged: console.log("gpxhike: SatelliteSource active =", active)
        onSourceErrorChanged: {
            console.log("gpxhike: SatelliteSource error =", sourceError)
            // Qt 6 enum: AccessError 0, ClosedError 1, UnknownSourceError 2,
            // NoError 3, UpdateTimeoutError 4 (see PositionSource above).
            // A dead source (master client refused) is recreated a few times.
            if ((sourceError === 0 || sourceError === 2) && app.navigating
                    && app.satRestarts < 3) {
                app.satRestarts++
                console.log("gpxhike: recreating SatelliteSource, attempt", app.satRestarts)
                app.satEnabled = false
                satRestartTimer.start()
            }
        }

        onSatellitesInViewChanged: {
            var n = satellitesInView.length
            // The plugin emits empty lists when its request timed out (a gap
            // in the provider's signal), not because the satellites vanished.
            // Right after a (re)start that is normal; keep the last counts
            // for a short while instead of flashing "SAT 0/0".
            if (n === 0 && app.satsInView > 0 && Date.now() - app.satsInViewMs < 15000) {
                console.log("gpxhike: empty satellite update (gap), keeping", app.satsInView, app.satsInUse)
                app.satGap = true
                return
            }
            app.satGap = false
            if (n > 0)
                app.satsInViewMs = Date.now()
            app.satsInView = n
        }
        onSatellitesInUseChanged: {
            var n = satellitesInUse.length
            if (app.satGap && n === 0) {
                // the empty in-view list above: same gap, same decision
                app.satGap = false
                return
            }
            // inView jitters with every fix; log only the count that matters
            if (n !== app.satsInUse)
                console.log("gpxhike: satellites inUse =", n, "inView =", app.satsInView)
            app.satsInUse = n
        }
    }

    // No fix for a while -> no reception (see fixReliable)
    Timer {
        id: fixWatch
        interval: app.fixTimeoutMs
        repeat: false
        onTriggered: {
            if (!app.fixTimedOut) {
                app.fixTimedOut = true
                console.log("gpxhike: fix lost, no update for", Math.round(interval / 1000),
                            "s - no reception (grey)")
            }
        }
    }

    Timer {
        id: satRestartTimer
        interval: 1500
        onTriggered: if (app.navigating) app.satEnabled = true
    }

    // ---------- battery: adaptive GPS rate ----------
    // MCE's display state decides how often we ask for positions while
    // navigating (see PositionSource.updateInterval). Unknown state (MCE
    // not reachable) keeps the fast rate. Changing the interval makes the
    // provider reconfigure the GNSS engine (HAL set_position_mode), so the
    // display-off rate is only used after the display has been off for a
    // while: wrist up/down every few seconds must not touch the receiver
    // (satellite acquisition starts over on every reconfiguration).
    MceDisplay { id: mceDisplay }
    readonly property int gpsIntervalOnMs: 1000
    readonly property int gpsIntervalOffMs: 10000
    property int gpsSlowAfterMs: 30 * 1000
    property bool gpsSlow: false         // display off long enough for 10 s
    readonly property int gpsIntervalMs: (!displayOn && gpsSlow) ? gpsIntervalOffMs : gpsIntervalOnMs
    Timer {
        id: gpsSlowTimer
        interval: app.gpsSlowAfterMs
        onTriggered: if (!app.displayOn) app.gpsSlow = true
    }
    property int positionLogCount: 0
    // Fix pacing / stale fix detection (see PositionSource.onPositionChanged)
    property real lastFixMs: 0
    property real lastFixTsMs: 0        // timestamp of the last accepted fix
    property int staleFixRejects: 0     // only throttles the log
    property bool lastFixReliable: false
    property bool altitudeLogged: false   // one log line per navigation session
    // Fixes older than this are the plugin's cached "last known position"
    readonly property int maxFixAgeMs: 120000
    // Horizontal accuracy up to which a fix counts as evidence for the
    // off-track alarm and the statistics (offtrack.js MAX_ACCURACY_M)
    readonly property real maxReliableAccuracyM: 50
    // Satellite diagnostics (see SatelliteSource)
    property bool satEnabled: true
    property int satRestarts: 0
    property real satsInViewMs: 0       // Date.now() does not fit an int
    property bool satGap: false
    // PositionSource recreation after a fatal start error (see onSourceErrorChanged)
    property bool gpsEnabled: true
    property int gpsRestarts: 0

    Timer {
        id: gpsRestartTimer
        interval: 1500
        onTriggered: {
            if (app.navigating) {
                console.log("gpxhike: PositionSource back on")
                app.gpsEnabled = true
            }
        }
    }

    // ---------- keep resident across display-off ----------
    // lipstick closes the topmost app 5s after the display goes off, but
    // (with our compositor patch) skips windows that override system
    // gestures. Set that flag whenever the navigation page is open so the
    // app survives display-off and is back instantly on the next wake.
    // Should lipstick close it anyway, the gpxhike-keeper helper (started
    // on demand by setResumeFlag(true), see gpxfilelist.cpp) brings it
    // back on the next wake. LayerStack toggles the flag itself on
    // push/pop, hence the re-sync.
    function syncOverrides() {
        app.setOverridesSystemGestures(app.track !== null)
    }
    onTrackChanged: syncOverrides()

    // While the display is off nobody looks at the battery label: stop the
    // kernel polling in GpxFileList (MCE's change signal still refreshes).
    onDisplayOnChanged: {
        gpxFiles.setBatteryPolling(displayOn)
        if (displayOn) {
            gpsSlowTimer.stop()
            gpsSlow = false
        } else {
            gpsSlowTimer.start()
        }
        // Cheap moment to save the hike statistics (the app is about to idle)
        if (!displayOn)
            persistStats()
    }

    // Background: the flat mesh of the Application type animates its
    // triangles at ~11 Hz as long as it is visible, like in every AsteroidOS
    // app. The track list keeps that; the navigation page is looked at for
    // hours during a hike, so the mesh is frozen there (battery) - it still
    // shows the same facets.
    property Item flatMesh: null
    property bool navPageOpen: false
    property var navItem: null       // the pushed NavPage instance
    onNavPageOpenChanged: if (flatMesh) flatMesh.animated = !navPageOpen
    // AsteroidOS convention: the edge indicator shows that a swipe leads to
    // another page. The right one appears when the stats page can be opened.
    readonly property bool navOnTop: navItem !== null && layerStack.currentLayer === navItem

    function findFlatMesh() {
        for (var i = 0; i < children.length; i++)
            if (children[i].animated !== undefined && children[i].centerColor !== undefined)
                flatMesh = children[i]
        if (flatMesh)
            flatMesh.animated = !navPageOpen
    }

    // Hike statistics: persisted every five minutes while navigating (and
    // on display-off/pause), so a kill by lipstick costs at most that.
    // Started with the navigation, not with the first on-track fix: the
    // inner fields of the stats object do not notify, persistStats() itself
    // returns early until the statistics have started.
    Timer {
        interval: 5 * 60 * 1000
        running: app.navigating
        repeat: true
        onTriggered: app.persistStats()
    }

    // ---------- off-track alarm ----------
    // Pure state machine in offtrack.js: it only sees the distance to the
    // track (at most every 10 s) and says when to vibrate. Vibration goes
    // through ngfd: "notif_normal" is the haptic "short" effect (a medium
    // buzz of ~300 ms, no sound), played twice with a short pause.
    property var offTrack: OffTrack.create()
    property bool offTrackAlert: false

    NonGraphicalFeedback {
        id: offTrackFeedback
        event: "notif_normal"
    }

    function vibrateTwice() {
        offTrackFeedback.play()
        secondBuzzTimer.start()
    }

    Timer {
        id: secondBuzzTimer
        interval: 600
        onTriggered: offTrackFeedback.play()
    }

    // Reminder: still off track two minutes after the first alarm
    Timer {
        id: offTrackTimer
        interval: OffTrack.REMIND_AFTER_MS
        repeat: false
        onTriggered: app.handleOffTrack(OffTrack.onReminder(app.offTrack, Date.now()))
    }

    function resetOffTrack() {
        OffTrack.reset(offTrack)
        offTrackAlert = false
        offTrackTimer.stop()
    }

    function handleOffTrack(result) {
        switch (result) {
        case OffTrack.ALERT:
            console.log("gpxhike: off-track alarm, distance =",
                        Math.round(offTrack.lastDist), "m")
            offTrackAlert = true
            vibrateTwice()
            offTrackTimer.restart()
            break
        case OffTrack.REMIND:
            console.log("gpxhike: off-track reminder, monitoring paused until back on track")
            vibrateTwice()
            break
        case OffTrack.CANCEL:
            console.log("gpxhike: back on track, distance =", Math.round(offTrack.lastDist), "m")
            offTrackAlert = false
            offTrackTimer.stop()
            break
        case OffTrack.ARMED_NOW:
            console.log("gpxhike: on track, off-track monitoring armed")
            break
        }
    }

    Connections {
        target: layerStack
        // Qt6 syntax: implicit "onFoo:" properties in Connections are deprecated
        function onLayersChanged() { app.syncOverrides() }
    }

    // ---------- logic ----------

    function updateGpsError() {
        gpsError = (navigating && !positionSource.valid) ? qsTrId("id-gps-error") : ""
    }

    function onNewPosition() {
        if (!track || !position)
            return
        if (!position.reliable) {
            // No evidence (no accuracy reported or far too coarse, e.g.
            // indoors without reception): the dot moves (grey), but the
            // alarm, the statistics and the zoom leave it alone.
            distanceToTrack = NaN
            return
        }
        // Where the track runs close to itself (round tours, switchbacks)
        // several track positions are almost equally close: stay on the one
        // we were on (continuity) instead of jumping to the other.
        var started = stats.started
        var res = GPXJS.nearestOnTrack(track.segments, position.lat, position.lon, trackLengths,
                                       { "preferAlong": started ? stats.progress : NaN,
                                         "toleranceM": progressToleranceM })
        if (!res)
            return
        var along = GPXJS.progressAlong(res)
        var point = res.point, next = res.next, dist = res.dist
        if (!started && dist <= OffTrack.ON_TRACK_M) {
            // First on-track fix of the hike: the start is the EARLIEST track
            // position within the on-track radius (on a round tour the goal
            // lies just as close; the hike starts at the start, not at the goal).
            var startRes = GPXJS.nearestOnTrack(track.segments, position.lat, position.lon,
                                                trackLengths, { "earliest": true,
                                                                "withinM": OffTrack.ON_TRACK_M })
            if (startRes) {
                Stats.onTrack(stats, GPXJS.progressAlong(startRes), navigating, Date.now())
                along = GPXJS.progressAlong(startRes)
                point = startRes.point
                next = startRes.next
                dist = startRes.dist
            }
        }
        distanceToTrack = dist
        // Copy the point (it may be a shared vertex object) and carry the
        // direction of travel: the track point that follows the nearest one.
        nearestPoint = {
            "lat": point.lat,
            "lon": point.lon,
            "nextLat": next ? next.lat : NaN,
            "nextLon": next ? next.lon : NaN
        }
        updateScale(dist)
        // Hike statistics start with the first on-track fix and then follow
        // the projected position along the track.
        Stats.onProgress(stats, along)
        // Off-track alarm: evaluated right after the fix, at most every 10 s
        handleOffTrack(OffTrack.onFix(offTrack, dist, Date.now(), position.accuracy))
    }

    // Candidates for the nearest track position that lie within this
    // distance of the nearest one are disambiguated by continuity (see
    // onNewPosition): GPS jitter is a few meters, switchbacks and the
    // start/goal of a round tour are often closer than that.
    readonly property real progressToleranceM: 8

    // Automatic zoom: the view radius follows the current distance to the
    // track so that at least a part of it stays visible. Hysteresis avoids
    // constant zoom jitter. Switched off as soon as the zoom toggle was used.
    function updateScale(d) {
        if (zoomManual)
            return
        var minR = minViewRadius
        var maxR = maxViewRadius
        if (d > 0.85 * viewRadius)
            viewRadius = Math.min(maxR, Math.max(d / 0.7, minR))
        else if (viewRadius > minR && d < 0.35 * viewRadius)
            viewRadius = Math.max(minR, d / 0.7)
    }

    function selectTrack(file) {
        loadError = ""
        var text = gpxFiles.readTextFile(file.path)
        var t = text ? GPXJS.parseGpx(text) : null
        if (!t) {
            loadError = qsTrId("id-load-error")
            return
        }
        t.fileName = file.name
        t.path = file.path
        track = t
        overview = GPXJS.trackOverview(t)
        trackLengths = GPXJS.trackLengths(t.segments)
        hasFix = false
        position = null
        navigating = false
        distanceToTrack = NaN
        nearestPoint = null
        lastFixMs = 0
        lastFixTsMs = 0
        staleFixRejects = 0
        lastFixReliable = false
        lastAltitude = NaN
        resetOffTrack()
        restoreStats(file.path)
        // A (re)loaded track is first shown completely; the zoom toggle
        // applies from then on for this navigation session only.
        zoomManual = false
        zoomFar = false
        viewRadius = overview.radius
        gpxFiles.lastTrackPath = file.path
        navPageOpen = true
        navItem = layerStack.push(navLayer)
    }

    function startNavigation() {
        if (!track) {
            console.log("gpxhike: startNavigation without track — ignored")
            return
        }
        console.log("gpxhike: startNavigation")
        gpsError = ""
        // The alarm only arms once we have been on track in this play phase
        resetOffTrack()
        lastFixMs = 0
        staleFixRejects = 0
        lastFixReliable = false
        fixTimedOut = false
        altitudeLogged = false
        fixWatch.stop()
        gpsRestarts = 0
        satRestarts = 0
        satEnabled = true
        gpsSlow = false
        gpsEnabled = true
        gpsRestartTimer.stop()
        navigating = true
        Stats.setPlaying(stats, true, Date.now())
        // Ask the keeper daemon to bring us back on the next wake-up
        gpxFiles.setResumeFlag(true)
        updateGpsError()
    }

    function pauseNavigation() {
        navigating = false
        gpxFiles.setResumeFlag(false)
        resetOffTrack()
        gpsRestartTimer.stop()
        fixWatch.stop()
        gpsEnabled = true
        Stats.setPlaying(stats, false, Date.now())
        persistStats()
    }

    // Called when the navigation page is popped (back swipe or arrow)
    function leaveNavPage() {
        navigating = false
        gpxFiles.setResumeFlag(false)
        resetOffTrack()
        track = null
        trackLengths = null
        overview = null
        position = null
        hasFix = false
        nearestPoint = null
        distanceToTrack = NaN
        navPageOpen = false
        navItem = null
        // The hike is over: the statistics of this track start anew next time
        clearStats()
        gpxFiles.rescan()
    }

    // After lipstick closed us (5s after display off) the keeper daemon
    // relaunches us with the resume flag still set: jump straight back
    // into navigation with the last track.
    Component.onCompleted: {
        console.log("gpxhike: battery", gpxFiles.batteryPercent, "%")
        console.log("gpxhike: screen", Screen.width + "x" + Screen.height, "round =", DeviceSpecs.hasRoundScreen,
                    "machine =", DeviceSpecs.machineName, "flatTire =", DeviceSpecs.flatTireHeight,
                    "border =", DeviceSpecs.borderGestureWidth)
        gpxFiles.setBatteryPolling(displayOn)
        findFlatMesh()
        console.log("gpxhike: started, resumeFlag =", gpxFiles.hasResumeFlag(),
                    "lastTrack =", gpxFiles.lastTrackPath)
        if (gpxFiles.hasResumeFlag()) {
            gpxFiles.setResumeFlag(false)
            var p = gpxFiles.lastTrackPath
            if (p !== "") {
                var name = p.substring(p.lastIndexOf("/") + 1).replace(/\.(gpx|GPX)$/, "")
                app.selectTrack({ "name": name, "path": p })
                console.log("gpxhike: resumed track, trackLoaded =", track !== null)
                app.startNavigation()
            }
        }
    }

    // ---------- pages ----------

    LayerStack {
        id: layerStack
        firstPage: selectLayer

        // Only treat this as "user left the navigation page" when a track
        // was actually loaded. The signal also fires on startup with
        // currentLayer === null; reacting there would wipe the keeper's
        // resume flag before Component.onCompleted can consume it.
        onCurrentLayerChanged: {
            // navItem is assigned right after push(), i.e. after this signal
            console.log("gpxhike: layers =", layers.length,
                        layers.length === 0 ? "(track list)"
                        : (layers.length === 1 ? "(navigation page on top)"
                           : "(statistics page on top)"))
            if (currentLayer === null && app.track !== null)
                app.leaveNavPage()
        }
    }

    Component {
        id: selectLayer
        SelectPage {
            loadErrorText: app.loadError
            onSelectRequested: (file) => app.selectTrack(file)
            onDismissError: app.loadError = ""
        }
    }

    // Statistics page (swipe left on the navigation page, swipe right to
    // get back). Plain layer on the stack, so the back gesture, the
    // indicators and the keep-resident flag of the LayerStack apply.
    Component {
        id: navLayer
        NavPage {
            track: app.track
            viewCenter: app.viewCenter
            viewRadius: app.viewRadius
            hasFix: app.hasFix
            navigating: app.navigating
            distanceToTrack: app.distanceToTrack
            nearestPoint: app.hasFix ? app.nearestPoint : null
            positionColor: app.positionColor
            gpsErrorText: app.gpsError
            satsInView: app.satsInView
            satsInUse: app.satsInUse
            fixReliable: app.fixReliable
            altitude: app.lastAltitude
            altitudeCurrent: app.altitudeCurrent
            displayOn: app.displayOn
            // The stats page is on top of us (swipe left): nothing to draw
            covered: !app.navOnTop
            zoomManual: app.zoomManual
            zoomFar: app.zoomFar
            onStartRequested: app.startNavigation()
            onPauseRequested: app.pauseNavigation()
            onZoomToggleRequested: app.toggleZoom()
            onStatsRequested: {
                console.log("gpxhike: opening the statistics page")
                layerStack.push(statsLayer)
            }
        }
    }

    Component {
        id: statsLayer
        StatsPage {
            altitude: app.lastAltitude
            altitudeCurrent: app.altitudeCurrent
            walkedText: {
                app.statsTick
                return (app.stats.started ? Stats.fmtKm(app.stats.walkedM) : "") || "--"
            }
            toGoText: {
                app.statsTick
                return Stats.fmtKm(Stats.remaining(app.stats, app.trackLength)) || "--"
            }
            elapsedText: {
                app.statsTick
                return Stats.fmtDuration(Stats.elapsed(app.stats, app.statsTick)) || "--"
            }
            timeLeftText: {
                app.statsTick
                return Stats.fmtDuration(Stats.etaMs(app.stats, app.trackLength, app.statsTick)) || "--"
            }
            displayOn: app.displayOn
        }
    }

    rightIndicVisible: navOnTop
}