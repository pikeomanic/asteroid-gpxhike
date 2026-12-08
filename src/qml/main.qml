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
import org.asteroid.controls

import "gpx.js" as GPXJS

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

    Behavior on viewRadius {
        NumberAnimation { duration: 700; easing.type: Easing.OutQuint }
    }

    PositionSource {
        id: positionSource
        // beroset's qtpositioning-geoclue plugin (geoclue 0.12 + hybris GNSS)
        name: "geoclue"
        // Battery: 1 Hz only while the display is on; with the display off
        // (app resident, navigation continues) 5 s are plenty for a hiker
        // and let the GNSS engine and the D-Bus/journal traffic idle more.
        updateInterval: app.gpsIntervalMs
        active: app.navigating
        preferredPositioningMethods: PositionSource.SatellitePositioningMethods

        onValidChanged: {
            console.log("gpxhike: PositionSource valid =", valid)
            app.updateGpsError()
        }
        onActiveChanged: console.log("gpxhike: PositionSource active =", active,
                                     "valid =", valid, "navigating =", app.navigating)
        onSourceErrorChanged: console.log("gpxhike: PositionSource error =", sourceError)
        onUpdateIntervalChanged: console.log("gpxhike: GPS interval =", updateInterval, "ms")

        onPositionChanged: {
            var c = positionSource.position.coordinate
            if (!c.isValid || !isFinite(c.latitude) || !isFinite(c.longitude))
                return
            app.gpsError = ""
            app.hasFix = true
            // Battery/logging: journald writes cost power on a watch, so log
            // the position only every 10th fix (still ~1/s when debugging).
            if ((app.positionLogCount++ % 10) === 0)
                console.log("gpxhike: position", c.latitude, c.longitude)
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
    // counts only feed a small label, so 5 s updates are enough (battery).
    SatelliteSource {
        id: satelliteSource
        name: "geoclue"
        active: app.navigating
        updateInterval: 5000

        onValidChanged: console.log("gpxhike: SatelliteSource valid =", valid)
        onActiveChanged: console.log("gpxhike: SatelliteSource active =", active)
        onSourceErrorChanged: console.log("gpxhike: SatelliteSource error =", sourceError)

        onSatellitesInViewChanged: {
            var n = satellitesInView.length
            if (n !== app.satsInView)
                console.log("gpxhike: satellites inView =", n, "inUse =", app.satsInUse)
            app.satsInView = n
        }
        onSatellitesInUseChanged: {
            var n = satellitesInUse.length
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
    readonly property int gpsIntervalOffMs: 5000
    readonly property int gpsIntervalMs:
        mceDisplay.valid && mceDisplay.state !== MceDisplay.DisplayOn
        ? gpsIntervalOffMs : gpsIntervalOnMs
    property int positionLogCount: 0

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
        navigating = true
        // Ask the keeper daemon to bring us back on the next wake-up
        gpxFiles.setResumeFlag(true)
        updateGpsError()
    }

    function pauseNavigation() {
        navigating = false
        gpxFiles.setResumeFlag(false)
    }

    // Called when the navigation page is popped (back swipe or arrow)
    function leaveNavPage() {
        navigating = false
        gpxFiles.setResumeFlag(false)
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
            onStartRequested: app.startNavigation()
            onPauseRequested: app.pauseNavigation()
        }
    }
}