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

import "gpx.js" as GPXJS
import "offtrack.js" as OffTrack

Application {
    id: app

    centerColor: "#0e4a52"
    outerColor: "#031b20"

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
    property int satsInUse: 0

    // MCE display state (unknown = on). Drives the GPS rate, the satellite
    // source, the zoom animation, canvas repaints and the battery polling.
    readonly property bool displayOn:
        !mceDisplay.valid || mceDisplay.state === MceDisplay.DisplayOn

    // Altitude from the GPS fix. Only trusted with a 3D fix, i.e. at least
    // four satellites in use; otherwise the NavPage shows "--".
    readonly property int minSatsForAltitude: 4
    readonly property bool altitudeAvailable: hasFix && satsInUse >= minSatsForAltitude
                                              && position !== null && position.altValid === true
    readonly property real altitude: (position !== null && isFinite(position.alt))
                                     ? position.alt : NaN
    onAltitudeAvailableChanged: console.log("gpxhike: altitude", altitude,
                                             "available =", altitudeAvailable,
                                             "satsInUse =", satsInUse)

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
            // source starts. That fix can be hours old (last hike) and must
            // neither be shown nor count as "on track" for the alarm.
            var ts = positionSource.position.timestamp
            if (ts !== undefined && ts !== null && isFinite(ts.getTime())) {
                var age = now - ts.getTime()
                if (age > app.maxFixAgeMs && app.staleFixRejects < 3) {
                    app.staleFixRejects++
                    console.log("gpxhike: ignoring stale fix, age =", Math.round(age / 1000), "s")
                    return
                }
            }

            app.gpsError = ""
            app.hasFix = true
            app.gpsRestarts = 0

            // Safety net for the interval above: should the receiver keep
            // pushing fixes faster, do the app's own work (distance,
            // repaint) only once per interval. 200 ms tolerance for jitter.
            if (now - app.lastFixMs < app.gpsIntervalMs - 200)
                return
            app.lastFixMs = now

            // Battery/logging: journald writes cost power on a watch, so log
            // the position only every 10th fix (still ~1/s when debugging).
            if ((app.positionLogCount++ % 10) === 0)
                console.log("gpxhike: position", c.latitude, c.longitude)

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
                "accuracy": positionSource.position.horizontalAccuracy,
                "alt": c.altitude,
                "altValid": c.altitudeValid
            }
            app.onNewPosition()
        }
    }

    // Satellite diagnostics: the geoclue provider supports the Satellite
    // interface, so we can show how many satellites the receiver sees. The
    // counts only feed the status labels, so the source is only active
    // while the display is on (battery); the last counts stay valid.
    SatelliteSource {
        id: satelliteSource
        name: "geoclue"
        active: app.navigating && app.displayOn
        updateInterval: 5000

        onValidChanged: console.log("gpxhike: SatelliteSource valid =", valid)
        onActiveChanged: console.log("gpxhike: SatelliteSource active =", active)
        onSourceErrorChanged: console.log("gpxhike: SatelliteSource error =", sourceError)

        onSatellitesInViewChanged: app.satsInView = satellitesInView.length
        onSatellitesInUseChanged: {
            var n = satellitesInUse.length
            // inView jitters with every fix; log only the count that matters
            if (n !== app.satsInUse)
                console.log("gpxhike: satellites inUse =", n, "inView =", app.satsInView)
            app.satsInUse = n
        }
    }

    // ---------- battery: adaptive GPS rate ----------
    // MCE's display state decides how often we ask for positions while
    // navigating (see PositionSource.updateInterval). Unknown state (MCE
    // not reachable) keeps the fast rate.
    MceDisplay { id: mceDisplay }
    readonly property int gpsIntervalOnMs: 1000
    readonly property int gpsIntervalOffMs: 10000
    readonly property int gpsIntervalMs: displayOn ? gpsIntervalOnMs : gpsIntervalOffMs
    property int positionLogCount: 0
    // Fix pacing / stale fix detection (see PositionSource.onPositionChanged)
    property real lastFixMs: 0
    property int staleFixRejects: 0
    // Fixes older than this are the plugin's cached "last known position"
    readonly property int maxFixAgeMs: 120000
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
    // LayerStack toggles the flag itself on push/pop, hence the re-sync.
    function syncOverrides() {
        app.setOverridesSystemGestures(app.track !== null)
    }
    onTrackChanged: syncOverrides()

    // While the display is off nobody looks at the battery label: stop the
    // kernel polling in GpxFileList (MCE's change signal still refreshes).
    onDisplayOnChanged: gpxFiles.setBatteryPolling(displayOn)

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
        var res = GPXJS.nearestOnTrack(track.segments, position.lat, position.lon)
        if (!res)
            return
        distanceToTrack = res.dist
        // Copy the point (it may be a shared vertex object) and carry the
        // direction of travel: the track point that follows the nearest one.
        nearestPoint = {
            "lat": res.point.lat,
            "lon": res.point.lon,
            "nextLat": res.next ? res.next.lat : NaN,
            "nextLon": res.next ? res.next.lon : NaN
        }
        updateScale(res.dist)
        // Off-track alarm: evaluated right after the fix, at most every 10 s
        handleOffTrack(OffTrack.onFix(offTrack, res.dist, Date.now()))
    }

    // Automatic zoom: the view radius follows the current distance to the
    // track so that at least a part of it stays visible. Hysteresis avoids
    // constant zoom jitter.
    function updateScale(d) {
        var minR = 25
        var maxR = 20000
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
        track = t
        overview = GPXJS.trackOverview(t)
        hasFix = false
        position = null
        navigating = false
        distanceToTrack = NaN
        nearestPoint = null
        lastFixMs = 0
        staleFixRejects = 0
        resetOffTrack()
        viewRadius = overview.radius
        gpxFiles.lastTrackPath = file.path
        layerStack.push(navLayer)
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
        gpsRestarts = 0
        gpsEnabled = true
        gpsRestartTimer.stop()
        navigating = true
        // Ask the keeper daemon to bring us back on the next wake-up
        gpxFiles.setResumeFlag(true)
        updateGpsError()
    }

    function pauseNavigation() {
        navigating = false
        gpxFiles.setResumeFlag(false)
        resetOffTrack()
        gpsRestartTimer.stop()
        gpsEnabled = true
    }

    // Called when the navigation page is popped (back swipe or arrow)
    function leaveNavPage() {
        navigating = false
        gpxFiles.setResumeFlag(false)
        resetOffTrack()
        track = null
        overview = null
        position = null
        hasFix = false
        nearestPoint = null
        distanceToTrack = NaN
        gpxFiles.rescan()
    }

    // After lipstick closed us (5s after display off) the keeper daemon
    // relaunches us with the resume flag still set: jump straight back
    // into navigation with the last track.
    Component.onCompleted: {
        console.log("gpxhike: battery", gpxFiles.batteryPercent, "%")
        gpxFiles.setBatteryPolling(displayOn)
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
            gpsErrorText: app.gpsError
            satsInView: app.satsInView
            satsInUse: app.satsInUse
            altitude: app.altitude
            altitudeAvailable: app.altitudeAvailable
            displayOn: app.displayOn
            offTrackAlert: app.offTrackAlert
            onStartRequested: app.startNavigation()
            onPauseRequested: app.pauseNavigation()
        }
    }
}