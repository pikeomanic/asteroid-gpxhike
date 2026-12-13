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
import "fixevidence.js" as FixEvidence
import "heading.js" as Heading
import "hike.js" as Hike
import "prefs.js" as Prefs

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
    // Satellite picture for the evidence check (fixevidence.js): satellites
    // with enough signal (the SAT label shows them instead of the unusable
    // "in use" count), the strongest signal, and when the picture last
    // changed.
    property int satsUsable: 0
    property int satsUsableLogged: -1
    property int satMaxSignal: 0
    property var satState: { "sigMs": 0, "changedMs": 0, "usable": 0, "max": 0, "count": 0, "sig": "" }
    property string evidenceWhy: ""   // why the last fix was no evidence ("" = it was)
    property int fixFrozenOverrideMs: 0   // host tests only
    onFixFrozenOverrideMsChanged: if (fixFrozenOverrideMs > 0) FixEvidence.setFrozenMs(fixFrozenOverrideMs)

    // MCE display state (unknown = on). Drives the GPS rate, the satellite
    // source, the zoom animation, canvas repaints and the battery polling.
    readonly property bool displayOn:
        !mceDisplay.valid || mceDisplay.state === MceDisplay.DisplayOn

    // Evidence of a real fix (fixevidence.js): a plausible accuracy AND a
    // living satellite picture (see PositionSource.onPositionChanged). The
    // accuracy alone is not enough: indoors the MTK engine keeps "fixing" for
    // hours with 2-4 m claimed while the position wanders 20-60 m and the
    // satellite picture stands still (12.12. 13:17-15:14: 1/12 unchanged,
    // twelve false alarms). So a fix needs at least four satellites with
    // signal >= 20 dBHz, satellite info not older than the fix timeout and a
    // picture that changed within the last minute.
    //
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
    // ... and only while navigating: paused means no current fix -- dot,
    // altitude and distance turn grey like on a reception loss (13.12.,
    // user's wish; until 1.5.1 only the SAT label disappeared, which is
    // hidden while paused anyway, and the last fix stayed green).
    readonly property bool fixReliable: hasFix && !fixTimedOut && navigating
                                       && position !== null && position.reliable === true

    // Altitude from the GPS fix. Only trusted with a reliable fix whose
    // coordinate carries an altitude (HAL: GPS_LOCATION_HAS_ALTITUDE, i.e. a
    // 3D fix); otherwise the NavPage shows the last known value in grey
    // ("--" if there never was one).
    //
    // PITFALL (12.12.): the QML value type `coordinate` has NO
    // `altitudeValid` property -- only latitude, longitude, altitude and
    // isValid. `c.altitudeValid` is silently `undefined`, which is why the
    // height never showed although the receiver delivered it on every 3D
    // fix (provider log: `Set location ... 362.3`). A height is present iff
    // isFinite(coordinate.altitude).
    //
    // The MTK HAL reports the ellipsoidal height: mean sea level plus the
    // geoid separation from the GGA sentence (47.8 m in the Sauerland). We
    // show mean sea level, so the offset is subtracted once, here. It is
    // good to a few metres in most of central Europe (EGM96 undulation
    // ~44-50 m); for other regions adjust geoidSepM.
    property real geoidSepM: 47.8
    readonly property bool altitudeAvailable: fixReliable && position.altValid === true
    readonly property real altitude: (position !== null && isFinite(position.alt))
                                     ? position.alt - geoidSepM : NaN
    readonly property bool altitudeCurrent: altitudeAvailable && isFinite(altitude)
    property real lastAltitude: NaN
    onAltitudeAvailableChanged: console.log("gpxhike: altitude", altitude,
                                             "available =", altitudeAvailable)
    onAltitudeCurrentChanged: if (altitudeCurrent) lastAltitude = altitude

    // Horizontal accuracy of the fix (radius of the error circle, as the
    // receiver reports it) for the status block, below the SAT label. Only a
    // fix with evidence counts: the figure is a geometry value -- indoors the
    // receiver claims 2 m while the position wanders 50 m (fixevidence.js).
    // Without a current trusted fix the label is "--" in grey (like the SAT
    // label, see accuracyCurrent below). Plain properties set in the fix
    // handler: the accuracy may change while the coordinate does not, and
    // that must not count as "position changed" (no recalculation, no
    // repaint of the map).
    property real lastAccuracy: NaN
    property bool accuracyCurrent: false

    // Course over ground (experiment, since 1.4.13): direction of travel in
    // degrees clockwise from north -- since 1.4.14 primarily the receiver's
    // course (RMC via the provider's Velocity interface), the way covered as
    // fallback (heading.js). While it is known, the map is course-up: the
    // direction of travel points up (TrackCanvas.rotationDeg). NaN = north-up,
    // until the first accepted sample of the navigation.
    // `course` is the value the map shows; heading.js holds the raw state.
    // Only trusted fixes feed it; a fix without evidence just re-anchors.
    property var heading: Heading.create()
    property real course: NaN
    // Journal: a course line only when the shown course really changes, and
    // while it keeps changing (receiver course jitter) at most every 3 s.
    // (1.4.13 logged on every fix: assigning NaN to a NaN property counts
    // as a change for QML -- Heading.differs is NaN aware.)
    property real courseLogMs: 0
    readonly property int courseLogIntervalMs: 3000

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
    // Pure state in stats.js; see there for the definitions. The values are
    // part of the hike record (see below) and live as long as the hike.
    property var stats: Stats.create()
    property var trackLengths: null       // GPXJS.trackLengths() of the loaded track

    // ---------- the hike (since 1.5.0) ----------
    // A hike starts with the first Play of a track and ends only explicitly:
    // back on the track list a stop button asks "end now?", "Ja" shows a
    // summary with duration and kilometres. Everything collected meanwhile
    // (statistics, last position; later e.g. heart rate) is held with the
    // hike -- across closing the app, lipstick killing it or a reboot: the
    // record is persisted (QSettings, key hikeSettingKey; every 5 minutes,
    // on pause, display-off and leaving the page) and the next start asks
    // whether to continue the hike. Pure helpers: hike.js. `hike` is always
    // REASSIGNED (new object = change signal for the SelectPage).
    property var hike: Hike.create()
    readonly property string hikeSettingKey: "hike"
    property var pendingRecord: null       // the record behind the start question
    // Non-empty: modal question over the track list (SelectPage.question)
    property string question: ""
    property int questionKind: 0
    readonly property int questionEnd: 1            // stop button pressed
    readonly property int questionEndForOther: 2    // another track chosen while a hike runs
    readonly property int questionContinue: 3       // app start: continue the hike?
    // Values of the summary page (shown after ending a hike)
    property var summary: { "name": "", "durationText": "--", "walkedText": "--" }

    function loadHikeRecord() {
        return Hike.parse(gpxFiles.settingValue(hikeSettingKey, ""))
    }

    function persistHike() {
        if (!hike.ongoing || !track)
            return
        gpxFiles.setSetting(hikeSettingKey, JSON.stringify(
                                Hike.record(hike, Stats.snapshot(stats, Date.now()),
                                            position, lastAltitude, Date.now())))
    }

    function beginHike() {
        hike = Hike.begin(track, Date.now())
        console.log("gpxhike: hike started,", hike.name)
        persistHike()
    }

    function endHike() {
        hike = Hike.create()
        gpxFiles.setSetting(hikeSettingKey, "")
        console.log("gpxhike: hike ended")
    }

    // ---------- settings (since 1.6.0) ----------
    // The user's settings (prefs.js): length units, heart rate / calorie
    // tracking with rate, sex, age, weight. Persisted as one JSON string in
    // the QSettings, so they survive an app or watch restart. The settings
    // page (SettingsPage.qml, cog on the statistics page) edits a DRAFT:
    // `settingsDraft` holds its values, `settingsDirty` whether they differ
    // from the saved ones. "Save" on the page -> saveSettings(); leaving the
    // page with unsaved changes -> the page goes (the LayerStack pops it
    // itself after the back swipe, nothing to intercept there) and the
    // question "Save?" appears over the statistics page: Ja saves, Nein
    // drops the draft. The features that use the settings (units in the
    // distance labels, heart rate measurement) follow; this is the menu.
    readonly property string settingsKey: "settings"
    property var settings: Prefs.defaults()
    property var settingsDraft: null        // edited values while asked for / open
    property bool settingsDirty: false
    property var settingsItem: null         // the settings page on the stack
    // Non-empty: "Save?" question over the statistics page
    property string settingsQuestion: ""

    function loadSettings() {
        var s = Prefs.parse(gpxFiles.settingValue(settingsKey, ""))
        settings = s ? s : Prefs.defaults()
        console.log("gpxhike: settings loaded: unit", settings.unit, "| hr", settings.hr,
                    settings.hrMode, "| sex", settings.sex, "| age", settings.age,
                    "| weight", settings.weight)
    }

    function openSettings() {
        settingsDraft = Prefs.copy(settings)
        settingsDirty = false
        console.log("gpxhike: opening the settings page")
        settingsItem = layerStack.push(settingsLayer)
    }

    // Every change of the page's draft
    function settingsEdited(draft) {
        settingsDraft = draft
        settingsDirty = Prefs.differs(settings, draft)
    }

    function saveSettings() {
        settings = Prefs.sanitize(settingsDraft)
        gpxFiles.setSetting(settingsKey, Prefs.serialize(settings))
        settingsDirty = false
        settingsDraft = null
        console.log("gpxhike: settings saved: unit", settings.unit, "| hr", settings.hr,
                    settings.hrMode, "| sex", settings.sex, "| age", settings.age,
                    "| weight", settings.weight)
    }

    function discardSettings() {
        settingsDirty = false
        settingsDraft = null
        console.log("gpxhike: settings discarded")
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
        // 2 Hz while the display is on (the receiver delivers 2 Hz anyway;
        // see gpsIntervalOnMs); with the display off (app resident,
        // navigation continues) one fix every 10 s is plenty for a hiker.
        // The interval is handed to the provider, which re-configures the
        // GNSS engine with it (HybrisProvider::SetOptions).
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
            //
            // Fixes come with 2 Hz but carry timestamps of whole seconds
            // (the Qt plugin truncates them), so a second fix within the
            // same second is fine as long as it is a new position. Only an
            // older timestamp or a verbatim repeat (the replayed cached
            // position) counts as stale.
            var ts = positionSource.position.timestamp
            if (ts !== undefined && ts !== null && isFinite(ts.getTime())) {
                var fixMs = ts.getTime()
                var age = now - fixMs
                var repeat = c.latitude === app.lastFixLat && c.longitude === app.lastFixLon
                if (age > app.maxFixAgeMs || (app.lastFixTsMs > 0
                        && (fixMs < app.lastFixTsMs || (fixMs === app.lastFixTsMs && repeat)))) {
                    if (app.staleFixRejects++ < 3)
                        console.log("gpxhike: ignoring stale fix, age =", Math.round(age / 1000), "s")
                    return
                }
                app.lastFixTsMs = fixMs
                app.lastFixLat = c.latitude
                app.lastFixLon = c.longitude
            }

            // Evidence (fixevidence.js): a plausible accuracy is not enough --
            // indoors the receiver keeps "fixing" with 2-4 m claimed. There
            // must also be a living satellite picture: several satellites with
            // signal, the info fresh and changed recently. Only such a fix may
            // drive the off-track alarm and the statistics (see offtrack.js).
            var acc = positionSource.position.horizontalAccuracy
            var why = FixEvidence.rejectReason(acc, app.satState, now, app.fixTimeoutMs)
            var reliable = why === ""
            if (why !== app.evidenceWhy) {
                app.evidenceWhy = why
                if (why !== "")
                    console.log("gpxhike: fix without evidence:", why,
                                "| accuracy", isFinite(acc) ? Math.round(acc) + " m" : "none",
                                "| satellites", app.satsUsable, "with signal of",
                                app.satsInView, "in view, strongest", app.satMaxSignal,
                                "| alarm and statistics paused")
                else
                    console.log("gpxhike: fix with evidence again")
            }

            app.gpsError = ""
            app.hasFix = true
            app.gpsRestarts = 0
            if (app.fixTimedOut && app.lastFixMs > 0)
                console.log("gpxhike: fix back after", Math.round((now - app.lastFixMs) / 1000), "s")
            app.fixTimedOut = false
            fixWatch.restart()

            // Safety net for the interval above: should the receiver keep
            // pushing fixes faster, do the app's own work (distance,
            // repaint) only once per interval. 200 ms tolerance for jitter
            // (i.e. at least 300 ms between two fixes at 2 Hz).
            if (now - app.lastFixMs < app.gpsIntervalMs - 200)
                return
            app.lastFixMs = now

            // Course over ground for the course-up map (heading.js): the
            // receiver's course with every fix (smoothed), the way covered
            // as fallback. The map only turns once the difference to the
            // shown course is at least QUANTUM_DEG (no repaints for
            // sub-degree noise). Before the log, so that the position line
            // shows the course this fix led to.
            var ps = positionSource.position
            var shown = Heading.display(app.course, Heading.onFix(app.heading, {
                "lat": c.latitude, "lon": c.longitude, "ms": now,
                "accuracy": acc, "reliable": reliable,
                "course": ps.directionValid ? ps.direction : NaN,
                "speed": ps.speedValid ? ps.speed : NaN }))
            if (Heading.differs(app.course, shown)) {
                var first = !isFinite(app.course)
                app.course = shown
                if (!isFinite(shown))
                    console.log("gpxhike: course none -> map north-up")
                else if (first || now - app.courseLogMs >= app.courseLogIntervalMs) {
                    app.courseLogMs = now
                    console.log("gpxhike: course", Math.round(shown), "deg from", app.heading.source,
                                "| receiver", isFinite(app.heading.receiver)
                                    ? Math.round(app.heading.receiver) + " deg" : "none",
                                "| speed", ps.speedValid ? ps.speed.toFixed(1) + " m/s" : "none",
                                "-> map course-up")
                }
            }

            // Battery/logging: journald writes cost power on a watch, so log
            // the position only about every 10 s (every 20th fix at 2 Hz).
            // Altitude: shown as soon as the first fix carries one (diagnostics
            // for the MTK HAL's GPS_LOCATION_HAS_ALTITUDE flag).
            // The coordinate carries an altitude iff it is finite (there is
            // no `altitudeValid` on the QML coordinate type, see above).
            var altOk = isFinite(c.altitude)
            var logEvery = Math.max(10, Math.round(10000 / app.gpsIntervalMs))
            if ((app.positionLogCount++ % logEvery) === 0)
                console.log("gpxhike: position", c.latitude, c.longitude,
                            "accuracy =", isFinite(acc) ? Math.round(acc) + " m" : "none",
                            reliable ? "sats with signal = " + app.satsUsable + "/" + app.satsInView
                                      : "-> no evidence (" + why + ")",
                            altOk ? "alt = " + Math.round(c.altitude - app.geoidSepM) + " m MSL" : "no altitude",
                            // The receiver's course reaches the app through
                            // the provider's Velocity interface (see heading.js)
                            ps.directionValid
                                ? "receiver course = " + Math.round(ps.direction) + " deg"
                                  + (ps.speedValid ? " at " + ps.speed.toFixed(1) + " m/s" : "")
                                : "no receiver course",
                            isFinite(app.course) ? "course = " + Math.round(app.course) + " deg (" + app.heading.source + ")" : "")
            if (altOk && !app.altitudeLogged) {
                app.altitudeLogged = true
                console.log("gpxhike: first fix with altitude",
                            Math.round(c.altitude - app.geoidSepM), "m MSL,",
                            Math.round(c.altitude), "m ellipsoidal (HAL)")
            }
            app.lastFixReliable = reliable

            // Accuracy for the status block (see lastAccuracy): every fix
            // with evidence, regardless of whether the coordinate moved.
            app.accuracyCurrent = reliable && isFinite(acc)
            if (app.accuracyCurrent)
                app.lastAccuracy = acc

            // Nothing changed (receiver repeating its last fix while we
            // stand still): no recalculation and no repaint needed. The
            // evidence state counts as a change: an indoor fake fix and the
            // real thing can share the same coordinate (12.12.).
            var p = app.position
            if (p && p.reliable === reliable
                    && p.lat === c.latitude && p.lon === c.longitude
                    && p.altValid === altOk
                    && (!altOk || p.alt === c.altitude))
                return

            app.position = {
                "lat": c.latitude,
                "lon": c.longitude,
                "accuracy": acc,
                "reliable": reliable,
                "alt": c.altitude,
                "altValid": altOk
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
            // Evidence data (fixevidence.js): usable satellites, strongest
            // signal, and whether the picture changed. An empty list is a
            // real loss here (gap handled above): no usable satellites.
            FixEvidence.satUpdate(app.satState, satellitesInView, Date.now())
            app.satsUsable = app.satState.usable
            app.satMaxSignal = app.satState.max
            if (app.satsUsable !== app.satsUsableLogged) {
                app.satsUsableLogged = app.satsUsable
                console.log("gpxhike: satellites with signal (>= " + FixEvidence.MIN_SIGNAL + ") =",
                            app.satsUsable, "of", n, "in view, strongest", app.satMaxSignal)
            }
            app.satsInView = n
        }
        onSatellitesInUseChanged: {
            var n = satellitesInUse.length
            if (app.satGap && n === 0) {
                // the empty in-view list above: same gap, same decision
                app.satGap = false
                return
            }
            // the receiver's claim, diagnostics only (unreliable on the Pike)
            if (n !== app.satsInUse)
                console.log("gpxhike: satellites inUse (receiver's claim) =", n,
                            "inView =", app.satsInView)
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
    //
    // 2 Hz with the display on (since 1.4.5): the receiver, the provider
    // and the Qt plugin deliver 2 Hz anyway (measured 12.12.), so 1 Hz was
    // only an app-side throttle. Taking every fix makes the dot, the arrow
    // and the distance label move twice as smoothly; the extra work is one
    // distance calculation and one culled repaint more per second while
    // the display is on (the display and the GNSS chip dominate the power).
    MceDisplay { id: mceDisplay }
    readonly property int gpsIntervalOnMs: 500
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
    property real lastFixLat: NaN       // position of that fix (repeat check)
    property real lastFixLon: NaN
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

    // ---------- keep resident across display-off (the ONLY keep-alive) ----------
    // lipstick closes the topmost app 5 s after the display goes off. With
    // the compositor patch (asteroid-launcher r2: the delayTimer skips
    // windows that override system gestures, see
    // yocto/appends/asteroid-launcher) such an app simply stays where it
    // is: navigation, GPS and the alarm continue with the display off, and
    // the map is back instantly on the next wake -- no restart, no GPS gap.
    // Set that flag whenever the navigation page is open (a track is
    // loaded). LayerStack toggles the flag itself on push/pop (it wants the
    // back gesture for itself), hence the re-sync on every layer change.
    //
    // Up to 1.4.11 a second mechanism existed on top: the gpxhike-keeper
    // helper relaunched the app on the next wake after lipstick had closed
    // it (resume flag, socket, systemd unit). It was removed in 1.4.12 --
    // the patched launcher proved to be the better method (no restart, no
    // CSD frame, no GPS gap) and the helper only added a second instance
    // risk and stale-state pitfalls. Without the launcher patch the app is
    // closed like every other app at display-off: the hike statistics are
    // restored on re-selecting the track, but GPS has to be started again.
    function syncOverrides() {
        app.setOverridesSystemGestures(app.track !== null)
    }
    onTrackChanged: syncOverrides()

    // While the display is off nobody looks at the battery label: stop the
    // kernel polling in GpxFileList (MCE's change signal still refreshes).
    // The display-off/on pair while a track is loaded is also the field
    // proof of the keep-resident patch: the app is only asked for the
    // display state again if lipstick let it survive the off phase.
    property bool displayOffWithTrack: false
    onDisplayOnChanged: {
        gpxFiles.setBatteryPolling(displayOn)
        if (displayOn) {
            gpsSlowTimer.stop()
            gpsSlow = false
            if (displayOffWithTrack) {
                displayOffWithTrack = false
                console.log("gpxhike: back from display-off with the track loaded - app stayed resident")
            }
        } else {
            gpsSlowTimer.start()
            if (track !== null)
                displayOffWithTrack = true
        }
        // Cheap moment to save the hike record (the app is about to idle)
        if (!displayOn)
            persistHike()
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

    // Hike record: persisted every five minutes while navigating (and on
    // pause, display-off, leaving the page and at shutdown), so closing the
    // app costs at most that. persistHike() returns early without a hike.
    Timer {
        interval: 5 * 60 * 1000
        running: app.navigating
        repeat: true
        onTriggered: app.persistHike()
    }
    // Graceful teardown (lipstick closing the app): last chance to save
    Component.onDestruction: persistHike()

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
        var where = res                 // its position inside the track (s, i, t)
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
                where = startRes
            }
        }
        distanceToTrack = dist
        // Copy the point (it may be a shared vertex object) and carry the
        // direction of travel: the track point that follows the nearest one.
        nearestPoint = {
            "lat": point.lat,
            "lon": point.lon,
            "nextLat": next ? next.lat : NaN,
            "nextLon": next ? next.lon : NaN,
            // Where this is inside the track (segment, vertex, parameter on
            // the leg): lets the map walk the direction arrow ahead along
            // the track when it would cover the own-position dot.
            "seg": where.s,
            "idx": where.i,
            "t": where.t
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

    // Loads a track into the track view. `record` (optional): the hike record
    // of a running hike on this track -> its statistics and last position
    // are continued (selectTrack is called from the list handler, from
    // "Nein" on the end question and from "Ja" on the continue question).
    function selectTrack(file, record) {
        loadError = ""
        var text = gpxFiles.readTextFile(file.path)
        var t = text ? GPXJS.parseGpx(text) : null
        if (!t) {
            loadError = qsTrId("id-load-error")
            if (record) {
                // The track of the hike is gone: nothing left to continue
                console.log("gpxhike: track of the hike missing - record dropped:", file.path)
                endHike()
            }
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
        lastFixLat = NaN
        lastFixLon = NaN
        staleFixRejects = 0
        lastFixReliable = false
        lastAltitude = NaN
        lastAccuracy = NaN
        accuracyCurrent = false
        resetOffTrack()
        // The course-up map starts north-up until the first course sample
        heading = Heading.create()
        course = NaN
        // Statistics and last position of the running hike of this track,
        // fresh otherwise (no hike yet, or one on another track -- that case
        // never reaches here, see onSelectRequested). The restored position
        // only centres the map (grey dot, "Paused"); the first real fix
        // takes over.
        if (record && hike.ongoing && record.trackPath === file.path) {
            stats = Stats.restore(record.stats)
            if (isFinite(record.lastLat) && isFinite(record.lastLon)) {
                position = { "lat": record.lastLat, "lon": record.lastLon, "accuracy": NaN,
                             "reliable": false, "alt": NaN, "altValid": false }
                hasFix = true
            }
            if (isFinite(record.lastAltMsl))
                lastAltitude = record.lastAltMsl
            console.log("gpxhike: hike continued: elapsed =", Math.round(stats.elapsedMs / 1000),
                        "s, walked =", Math.round(stats.walkedM), "m")
        } else {
            stats = Stats.create()
        }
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
        // The position on screen is from before the pause (maybe an hour
        // ago): it stays grey ("not current") until the first new fix of this
        // play phase arrives, instead of turning green again on Play.
        fixTimedOut = hasFix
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
        // The first Play of this track starts the hike (1.5.0): from now on
        // the track and everything collected belong to the hike until it is
        // ended explicitly on the track list.
        if (!hike.ongoing)
            beginHike()
        else
            persistHike()
        // North-up until the first course of this play phase: the pause
        // shows the map north-up, the receiver's course sets it again with
        // the first fix that carries one, the fallback starts measuring anew.
        heading = Heading.create()
        course = NaN
        updateGpsError()
    }

    function pauseNavigation() {
        navigating = false
        // Paused: the map is north-up again (user's wish, 13.12.) -- no
        // course without movement anyway, and so the direction of the track
        // is readable "like on a map" while standing.
        heading = Heading.create()
        course = NaN
        console.log("gpxhike: course none -> map north-up (paused)")
        resetOffTrack()
        gpsRestartTimer.stop()
        fixWatch.stop()
        gpsEnabled = true
        Stats.setPlaying(stats, false, Date.now())
        persistHike()
    }

    // Called when the navigation page is popped (back swipe or arrow). With
    // a hike running (1.5.0) that is NOT the end: the record keeps the track
    // and the data, the track list shows the stop button, tapping the
    // track again continues (paused). Without a hike (Play never pressed)
    // everything is dropped as before.
    function leaveNavPage() {
        navigating = false
        resetOffTrack()
        if (hike.ongoing)
            persistHike()
        clearRuntimeState()
        stats = Stats.create()
        gpxFiles.rescan()
    }

    // The loaded track and everything derived from it (not the hike record)
    function clearRuntimeState() {
        track = null
        trackLengths = null
        overview = null
        position = null
        hasFix = false
        nearestPoint = null
        distanceToTrack = NaN
        course = NaN
        heading = Heading.create()
        navPageOpen = false
        navItem = null
    }

    // ---------- ending and continuing a hike (1.5.0) ----------

    // Stop button on the track list, or another track chosen while a hike
    // runs (the hike has to be ended first)
    function askEndHike(kind) {
        questionKind = kind
        //% "Do you want to end the hike now?"
        question = qsTrId("id-end-hike-question")
    }

    // App start: an unfinished hike asks whether to continue
    function checkHikeAtStart() {
        pendingRecord = loadHikeRecord()
        if (!pendingRecord)
            return
        questionKind = questionContinue
        //% "Do you want to continue the hike %1?"
        question = qsTrId("id-resume-hike-question").arg(Hike.nameOf(pendingRecord))
        console.log("gpxhike: unfinished hike found:", pendingRecord.trackPath)
    }

    // Back to the track view of the running hike (paused): the chevron on
    // the track list, "Nein" on the end question, or the list entry itself.
    function reopenHike() {
        if (!hike.ongoing)
            return
        selectTrack({ "name": hike.name, "path": hike.path }, loadHikeRecord())
    }

    // "Ja"
    function answerYes() {
        var kind = questionKind
        question = ""
        questionKind = 0
        if (kind === questionContinue) {
            var rec = pendingRecord
            pendingRecord = null
            hike = Hike.fromRecord(rec, Date.now())
            selectTrack({ "name": hike.name, "path": rec.trackPath }, rec)
        } else {
            finishHike()
        }
    }

    // "Nein"
    function answerNo() {
        var kind = questionKind
        question = ""
        questionKind = 0
        if (kind === questionContinue) {
            // Not continued: the hike is dropped, a new track can be chosen
            pendingRecord = null
            endHike()
        } else if (kind === questionEnd) {
            reopenHike()
        }
        // questionEndForOther: stay on the list, the hike goes on
    }

    // "Ja" on "end now?": the hike is over, the summary is shown. Asked from
    // the track list, so the track is not loaded: the values come from the
    // record (its elapsed time is the snapshot incl. the running interval).
    function finishHike() {
        var rec = loadHikeRecord()
        var st = rec ? Stats.restore(rec.stats) : Stats.create()
        var walked = st.started ? st.walkedM : 0
        summary = { "name": hike.name,
                    "durationText": Stats.fmtDuration(Hike.durationMs(hike, st, st.elapsedMs, Date.now())),
                    "walkedText": Stats.fmtKm(walked) }
        console.log("gpxhike: hike finished:", summary.durationText + ",", summary.walkedText)
        endHike()
        navigating = false
        resetOffTrack()
        clearRuntimeState()
        stats = Stats.create()
        layerStack.push(summaryLayer)
    }

    // The app starts at the track list. If a hike was not ended (record in
    // the settings), the list asks whether to continue it (1.5.0).
    Component.onCompleted: {
        console.log("gpxhike: battery", gpxFiles.batteryPercent, "%")
        console.log("gpxhike: screen", Screen.width + "x" + Screen.height, "round =", DeviceSpecs.hasRoundScreen,
                    "machine =", DeviceSpecs.machineName, "flatTire =", DeviceSpecs.flatTireHeight,
                    "border =", DeviceSpecs.borderGestureWidth)
        gpxFiles.setBatteryPolling(displayOn)
        findFlatMesh()
        console.log("gpxhike: started, lastTrack =", gpxFiles.lastTrackPath)
        loadSettings()
        checkHikeAtStart()
    }

    // ---------- pages ----------

    LayerStack {
        id: layerStack
        firstPage: selectLayer

        // Only treat this as "user left the navigation page" when a track
        // was actually loaded (the signal also fires on startup with
        // currentLayer === null, before any track exists).
        onCurrentLayerChanged: {
            // navItem is assigned right after push(), i.e. after this signal
            console.log("gpxhike: layers =", layers.length,
                        layers.length === 0 ? "(track list)"
                        : (layers.length === 1 ? (layers[0].durationText !== undefined ? "(summary page on top)"
                                                                  : "(navigation page on top)")
                           : (layers[layers.length - 1].initialDraft !== undefined ? "(settings page on top)"
                              : "(statistics page on top)")))
            // The settings page went away (back arrow or back swipe -- the
            // LayerStack pops it itself, nothing to intercept): unsaved
            // changes ask "Save?" over the statistics page.
            if (app.settingsItem !== null && layers.indexOf(app.settingsItem) < 0) {
                app.settingsItem = null
                if (app.settingsDirty) {
                    //% "Save the changes?"
                    app.settingsQuestion = qsTrId("id-settings-save-question")
                    console.log("gpxhike: settings page left with unsaved changes - asking")
                } else {
                    app.settingsDraft = null
                }
            }
            if (currentLayer === null && app.track !== null)
                app.leaveNavPage()
        }
    }

    Component {
        id: selectLayer
        SelectPage {
            loadErrorText: app.loadError
            hikeOngoing: app.hike.ongoing
            hikeName: app.hike.name
            question: app.question
            onSelectRequested: (file) => {
                if (app.hike.ongoing && file.path !== app.hike.path) {
                    // Another track while a hike is running: one hike at a
                    // time, the running one has to be ended first
                    app.askEndHike(app.questionEndForOther)
                } else {
                    // The hike's own track: continue it (paused); otherwise
                    // a fresh track
                    app.selectTrack(file, app.hike.ongoing ? app.loadHikeRecord() : null)
                }
            }
            onDismissError: app.loadError = ""
            onStopRequested: app.askEndHike(app.questionEnd)
            onOpenRequested: app.reopenHike()
            onYes: app.answerYes()
            onNo: app.answerNo()
        }
    }

    // Summary after ending a hike (main.qml: finishHike): plain layer on the
    // stack; "OK" pops it, the back gesture works as well (the hike is
    // already ended when the page appears).
    Component {
        id: summaryLayer
        SummaryPage {
            trackName: app.summary.name
            durationText: app.summary.durationText
            walkedText: app.summary.walkedText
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
            course: app.course
            gpsErrorText: app.gpsError
            satsInView: app.satsInView
            satsUsable: app.satsUsable
            fixReliable: app.fixReliable
            altitude: app.lastAltitude
            altitudeCurrent: app.altitudeCurrent
            accuracy: app.lastAccuracy
            // Like the SAT label: no current fix (timeout, no evidence) ->
            // "--" in grey. The fix handler only runs while fixes arrive;
            // indoors the receiver simply stops, so the state must also
            // follow fixReliable (fix timeout) or the last green would stick.
            accuracyCurrent: app.accuracyCurrent && app.fixReliable
            displayOn: app.displayOn
            // The stats page is on top of us (swipe left): nothing to draw
            covered: !app.navOnTop
            zoomManual: app.zoomManual
            zoomFar: app.zoomFar
            onStartRequested: app.startNavigation()
            onPauseRequested: app.pauseNavigation()
            onZoomToggleRequested: app.toggleZoom()
            onStatsRequested: {
                // A border swipe can finish more than once (several touch
                // contacts on the edge; 13.12.: layers = 2/3/4 within
                // 150 ms, the page had to be swiped away three times).
                // Only the navigation page opens the statistics page.
                if (layerStack.layers.length !== 1)
                    return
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
            // Cog top right -> settings page (one layer further right)
            onSettingsRequested: app.openSettings()
        }
    }

    // Settings page (1.6.0): plain layer on the stack. The page edits the
    // draft (app.settingsDraft); "Save" is handled here (persisted), leaving
    // with unsaved changes asks "Save?" once the page is gone (see the
    // LayerStack's onCurrentLayerChanged).
    Component {
        id: settingsLayer
        SettingsPage {
            saved: app.settings
            initialDraft: app.settingsDraft
            onSaveRequested: app.saveSettings()
            onEdited: (draft) => app.settingsEdited(draft)
        }
    }

    // "Save?" after leaving the settings page with unsaved changes. App
    // level (above the layer stack): the page itself is already gone.
    QuestionOverlay {
        id: settingsQuestionOverlay
        objectName: "settingsQuestionOverlay"
        anchors.fill: parent
        visible: app.settingsQuestion !== ""
        text: app.settingsQuestion
        yesText: qsTrId("id-yes")
        noText: qsTrId("id-no")
        onYes: {
            app.settingsQuestion = ""
            app.saveSettings()
        }
        onNo: {
            app.settingsQuestion = ""
            app.discardSettings()
        }
    }

    rightIndicVisible: navOnTop
}