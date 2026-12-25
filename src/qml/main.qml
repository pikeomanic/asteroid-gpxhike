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
import "record.js" as Record
import "prefs.js" as Prefs
import "hr.js" as HR
import "units.js" as Units
import "turnalert.js" as TurnAlert
import "fixstamp.js" as FixStamp

Application {
    id: app

    // Dark, almost black flat mesh like the other AsteroidOS apps (AMOLED:
    // dark pixels save power, white text and the map stay readable); a
    // hint of blue-grey towards the center matches the track colour.
    centerColor: "#2c3138"
    outerColor: "#070809"

    // ---------- units of the displays (since 1.9.0) ----------
    // Metric (m / km) or imperial (feet / miles) from the settings
    // (prefs.js); every length and speed shown goes through units.js.
    // Formatting only: no computation changes its unit, the GPS work is
    // the same (no battery effect).
    readonly property bool imperial: settings.unit === Prefs.UNIT_IMPERIAL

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
    // returns to the automatic zoom. Imperial units (1.9.0): 1500 ft zoomed
    // out / 150 ft zoomed in -- round values that correspond roughly to
    // the metric ones (457 m / 45.7 m, units.js).
    readonly property real minViewRadius: Units.zoomNearM(imperial)
    readonly property real maxViewRadius: 20000
    readonly property real zoomFarRadius: Units.zoomFarM(imperial)
    readonly property real zoomNearRadius: Units.zoomNearM(imperial)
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
    // (statistics, last position, heart rate course) is held with the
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
    // 2.0.0: the same for a recording, and the delete question of a track
    readonly property int questionEndRecord: 4          // stop button: end the recording?
    readonly property int questionEndRecordForOther: 5  // a track chosen while a recording runs
    readonly property int questionContinueRecord: 6     // app start: continue the recording?
    readonly property int questionDelete: 7             // trash icon: delete the track?
    // Values of the summary page (shown after ending a hike); the
    // elevation, speed, heart rate and calorie figures since 1.8.0; the
    // title since 2.0.0 ("Hike finished" / "Recording finished")
    property var summary: { "title": "", "name": "", "durationText": "--", "walkedText": "--",
                            "ascentText": "--", "descentText": "--", "speedText": "--",
                            "hrAvgText": "--", "hrMaxText": "--", "kcalText": "--" }

    // ---------- recording a track (2.0.0) ----------
    // "Track aufzeichnen" on the track list records the way WITHOUT a
    // loaded track: every GPS fix with evidence becomes a point
    // (record.js), the record page shows time, distance, elapsed time and
    // altitude (RecordPage.qml). Ended explicitly (stop button ->
    // question -> "Ja", like a hike): the way is written as a GPX named
    // after the start (date and time) into the track folder, the session
    // goes to asteroid-fitbase (workout file), and the summary is shown.
    // Like a hike the recording is persisted (QSettings key
    // recordSettingKey: every 5 minutes, on pause, display-off and
    // leaving the page) and the next start asks whether to continue it.
    // One session at a time: while a recording runs, no track is loaded
    // (and vice versa) -- the other has to be ended first.
    // `recording` is always REASSIGNED (new object = change signal); its
    // points are mutated in place by record.js (no change signal needed:
    // nothing displays them per fix). The distance and the elapsed time
    // are the odometer / play time of stats.js (recordStats), started at
    // once (no track: nothing to be "on track" for); the heart rate
    // course is a record of its own (recordHr, hr.js).
    property var recording: Record.create()
    property var recordStats: Stats.create()
    property var recordHr: HR.create()
    readonly property string recordSettingKey: "recording"
    property var pendingRecordRecord: null   // the record behind the start question
    property bool recordPageOpen: false
    property var recordItem: null            // the record page on the stack
    // "reverse" (2.0.0; per track on the detail page since 2.1.0): the
    // track is loaded from the detail page the other way round (gpx.js
    // reverseTrack); the flag then belongs to the hike (hike.js). Kept per
    // track for the session (reverseTrackPath = the track the flag is
    // valid for; another track starts with off). Off at every app start.
    property bool reverseTracks: false
    property string reverseTrackPath: ""
    property var pendingDelete: null         // the track behind the delete question
    property int deleteQuestions: 0          // host tests: how many were asked
    property var lastWorkout: null           // host tests: the data of the last fitbase export
    property string lastGpxPath: ""          // host tests: the GPX written last
    // ---------- the detail page of a track (2.1.0) ----------
    // A tap on the track list opens the detail page one layer to the
    // right (TrackDetailPage.qml): file name, total length, "reverse",
    // delete, "Tour starten". `detailItem` is the page on the stack (null
    // once it is gone -- back swipe, arrow, delete or start),
    // `detailFile` its track. The total length is parsed when the page has
    // slid in (detailParseTimer; parsing a long file right at the tap
    // would stall the animation), NaN until then / without a valid file.
    property var detailItem: null
    property var detailFile: null
    property real detailDistanceM: NaN
    property int detailParseDelayMs: 300     // overridable for the host tests

    // ---------- elevation (1.8.0) ----------
    // Ascent/descent ("Höhenmeter") from the <ele> values of the track
    // points (gpx.js: elevationProfile/elevationFrom, threshold method with
    // a 10 m threshold -- GPS recordings wobble by several metres per
    // point, the user's choice). trackElev is the profile of the loaded
    // track (one elevation per vertex along the track); trackAlong is the
    // projected position on the track (metres from the start) of the last
    // fix with evidence -- also before the statistics start, so the figures
    // know the nearest track position (restored with the hike: the
    // statistics' progress).
    // Statistics page: "+ Hm ↑/↓" still ahead, from the projected position
    // to the goal; more than elevFarM away from the track (or without a
    // position) the whole track counts (user's rule). Computed ONLY when the
    // statistics page is opened (refreshElevation), not per fix.
    property var trackElev: null
    property real trackAlong: NaN
    readonly property real elevFarM: 2000
    readonly property real elevThresholdM: GPXJS.ELE_THRESHOLD_M
    property string elevUpText: "--"
    property string elevDownText: "--"

    function refreshElevation() {
        var from = 0
        if (isFinite(trackAlong) && !(distanceToTrack > elevFarM))
            from = trackAlong
        var r = GPXJS.elevationFrom(trackElev, from, elevThresholdM)
        elevUpText = Units.fmtEle(imperial, r.up) || "--"
        elevDownText = Units.fmtEle(imperial, r.down) || "--"
        console.log("gpxhike: elevation to go from", Math.round(from), "m along: up",
                    elevUpText, "down", elevDownText,
                    distanceToTrack > elevFarM ? "(track more than 2 km away: whole track)" : "")
    }

    // ---------- turn alert (since 1.9.0) ----------
    // Marked changes of the track's main direction (junctions) computed
    // once per track (turnalert.js: findTurns); onNewPosition asks with
    // every fix whether one was reached or passed while on track, and the
    // watch then vibrates once (the same short ngfd event as the off-track
    // alarm, played ONCE). Since 2.2.0 the alert comes 12 m before the
    // junction (AHEAD_M; until 1.9.0: 5 m). No sensor, no higher GPS
    // rate: a few comparisons per fix. Journal: "turn alert".
    property var turnAlert: TurnAlert.create()

    // The next turn ahead for the navigation page (2.2.0, user's wish):
    // the turn point ahead of the projected position in the direction of
    // travel (turnalert.js nextTurn), its distance in metres (NaN = not
    // on track / no fix) and the fitting symbol (kindOf). Without a turn
    // ahead any more (2.3.0, user's wish): the finish flag
    // (TurnAlert.FINISH) with the distance to the end of the track in
    // the direction of travel (goalAhead). Set with every fix with
    // evidence by updateTurnAhead; NavPage shows the row only while
    // navigating with a current fix.
    property real turnAheadM: NaN
    property string turnKind: ""

    function clearTurnAhead() {
        turnAheadM = NaN
        turnKind = ""
    }

    // Called from onNewPosition with the projected position of the fix
    // and whether it is on track (<= ON_TRACK_M) -- after TurnAlert.onFix,
    // which keeps the direction of travel (turnAlert.dir). The turn's
    // side is relative to that direction: walking back mirrors it, and
    // the goal in that direction is the start of the track.
    function updateTurnAhead(along, onTrack) {
        if (!onTrack || !isFinite(along)) {
            clearTurnAhead()
            return
        }
        var t = TurnAlert.nextTurn(turnAlert, along, onTrack)
        if (t) {
            turnAheadM = TurnAlert.distanceAhead(turnAlert, along, t)
            turnKind = TurnAlert.kindOf(t.angle, t.dir * turnAlert.dir)
        } else {
            turnAheadM = TurnAlert.goalAhead(turnAlert, along, trackLength)
            turnKind = TurnAlert.FINISH
        }
    }

    function onTurnAlert(turn) {
        // dir: the turn's side in track order; walking back mirrors it
        var side = (turn.dir * turnAlert.dir > 0) ? "right" : "left"
        var ahead = (turn.along - trackAlong) * turnAlert.dir
        console.log("gpxhike: turn alert:", Math.round(turn.angle), "deg", side, "at",
                    Math.round(turn.along), "m along,", Math.round(ahead), "m ahead")
        turnFeedback.play()
    }

    function loadHikeRecord() {
        return Hike.parse(gpxFiles.settingValue(hikeSettingKey, ""))
    }

    function persistHike() {
        if (!hike.ongoing || !track)
            return
        gpxFiles.setSetting(hikeSettingKey, JSON.stringify(
                                Hike.record(hike, Stats.snapshot(stats, Date.now()),
                                            position, lastAltitude, Date.now(),
                                            HR.serialize(hrRecord))))
    }

    function beginHike() {
        // reverse (2.0.0): the direction the track was loaded in belongs
        // to the hike from now on (also after continuing it)
        hike = Hike.begin(track, Date.now(), track.reversed === true)
        // The heart rate course of the hike starts anew (hr.js)
        hrRecord = HR.create()
        HR.setMode(hrRecord, settings.hrMode)
        console.log("gpxhike: hike started,", hike.name)
        persistHike()
    }

    function endHike() {
        hike = Hike.create()
        hrRecord = HR.create()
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
    // drops the draft. The features that use the settings follow: the
    // length units in all distance, altitude and speed labels (since
    // 1.9.0, units.js) and the heart rate measurement (since 1.7.0).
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
                    "| weight", settings.weight, "| pack", settings.packKg, "| HFmax", settings.hrMax)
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
        var hrWasOn = settings.hr
        settings = Prefs.sanitize(settingsDraft)
        gpxFiles.setSetting(settingsKey, Prefs.serialize(settings))
        settingsDirty = false
        settingsDraft = null
        console.log("gpxhike: settings saved: unit", settings.unit, "| hr", settings.hr,
                    settings.hrMode, "| sex", settings.sex, "| age", settings.age,
                    "| weight", settings.weight, "| pack", settings.packKg, "| HFmax", settings.hrMax)
        // Switched on/off (or rate changed) during a hike or a recording:
        // the measurement follows at once; the record goes on with the
        // new rate
        HR.setMode(hrTarget(), settings.hrMode)
        if (settings.hr && !hrWasOn) {
            // No reading yet in this play phase
            hrBpm = 0
            hrBpmMs = 0
        }
        applyHrMeasurement()
    }

    function discardSettings() {
        settingsDirty = false
        settingsDraft = null
        console.log("gpxhike: settings discarded")
    }

    // ---------- personal data and asteroid-fitbase (2.0.0) ----------
    // Sex, age and body weight are the same for every sports app, hence
    // maintained in asteroid-fitbase when that is installed (launcher
    // entry or app library, see FitbaseBridge) and read from there -- at
    // the start and whenever the display goes on (fitbase may have been
    // changed meanwhile). Then the settings page keeps only what is this
    // app's own: units, heart rate measurement and rate, backpack weight
    // (SettingsPage.qml). Without fitbase the personal data of the
    // settings are used, as before.
    //  personalSex / personalAge: what the formulas get
    //  hrMax: HFmax = 208 - 0.7 x age, following the age in use
    //  totalWeightKg: body weight for the calorie formula (Keytel) --
    //    fitbase's body weight + the backpack / gear weight of the
    //    settings (user's wish), or "body weight + gear" without fitbase
    //  restBpm: the resting heart rate for the TRIMP (fitbase's table,
    //    default hr.js DEFAULT_REST_BPM)
    property bool fitbaseOn: false
    property var fitbasePersonal: { "sex": Prefs.SEX_MALE, "age": 40, "weight": 75 }
    property int restBpm: HR.DEFAULT_REST_BPM
    readonly property string personalSex: {
        if (!fitbaseOn)
            return settings.sex
        return fitbasePersonal.sex === Prefs.SEX_FEMALE ? Prefs.SEX_FEMALE : Prefs.SEX_MALE
    }
    readonly property int personalAge: fitbaseOn ? Prefs.clampAge(fitbasePersonal.age) : settings.age
    readonly property int hrMax: Prefs.hrMaxFor(personalAge)
    readonly property int totalWeightKg: Prefs.totalWeight(
        settings, fitbaseOn ? Prefs.clampWeight(fitbasePersonal.weight) : 0)

    function loadFitbase() {
        var on = false
        if (typeof fitbase !== "undefined" && fitbase.fitbaseInstalled()) {
            on = true
            fitbasePersonal = fitbase.fitbasePersonal()
            var rest = fitbase.restingHrBpm()
            restBpm = rest > 0 ? rest : HR.DEFAULT_REST_BPM
        }
        fitbaseOn = on
        console.log("gpxhike: personal data", on ? "from asteroid-fitbase" : "from the settings",
                    "| sex", personalSex, "| age", personalAge, "| weight", totalWeightKg,
                    on ? "(body " + fitbasePersonal.weight + " + pack " + settings.packKg + ")" : "",
                    "| HFmax", hrMax, "| resting HR", restBpm)
    }

    // ---------- heart rate (since 1.7.0) ----------
    // Measured with the watch's PPG sensor through QtSensors' QHrmSensor
    // (the same sensor type asteroid-health and asteroid-skedaddle use; on
    // the watch: Qt plugin -> sensorfw -> hybris "hrm" -> Android HAL).
    // The sensor object is created in main.cpp (context property
    // gpxHrSensor, never destroyed -- see there) and only switched from
    // here. Only while navigating (Play) and only if the user switched the
    // measurement on in the settings -- switching it off during a hike
    // stops it at once, switching it on starts it. Pause stops it like
    // GPS.
    //
    // Rate: "continuous" = the sensor runs and reports in its own
    // rhythm (every reading updates the display); "once a minute" = the
    // sensor is switched on for a short window at the start of every
    // minute and the first valid reading of the window is taken (power:
    // PPG off in between). Readings with bpm <= 0 (no skin contact)
    // never count.
    //
    // Record: hr.js keeps one value per minute (continuous: the average
    // of the minute just passed; once a minute: the measurement) inside
    // the hike record -- restored with the hike ("continue?"), so later
    // evaluations have the whole course. The maximum heart rate HFmax =
    // 208 - 0.7 x age is part of the settings (prefs.js: recalculated
    // whenever the settings are saved and at app start); the colour of
    // the value follows the zones 58-68 % blue, 69-78 % green, 79-88 %
    // yellow, from 89 % red (Prefs.zone), grey below and without a
    // current reading and in Pause. The heart symbol is red only while
    // the sensor is measuring, otherwise grey (since r3, user's wish).
    // Since 2.0.0 the record the readings go to depends on the session:
    // the hike's (hrRecord) or the recording's (recordHr) -- hrTarget().
    // HFmax follows the age in use (hrMax: fitbase's or the settings').
    //
    // State: hrWanted says that the measurement should run (Play and
    // switched on); hrSampling is what the sensor gets: continuous during
    // the whole play phase, once a minute only while the sampling window
    // (hrWindow) is open. Everything is derived anew by
    // applyHrMeasurement() whenever a start condition changes.
    readonly property bool hrWanted: navigating && settings.hr
    readonly property bool hrContinuous: settings.hrMode === Prefs.HR_CONTINUOUS
    readonly property color hrColorGrey: "#9a9a9a"
    readonly property color hrColorBlue: "#5bb8ff"
    readonly property color hrColorGreen: "#8aff5e"
    readonly property color hrColorYellow: "#ffd23f"
    readonly property color hrColorRed: "#ff5a4f"
    property bool hrSampling: false
    property bool hrWindow: false            // once-a-minute sampling window open
    property int hrBpm: 0                 // last valid reading
    property real hrBpmMs: 0              // when (ms); 0 = none in this play phase
    property var hrRecord: HR.create()
    // The heart rate record of the running session (2.0.0): the
    // recording's while its page is open, otherwise the hike's (both can
    // be ongoing as PAUSED records at the same time -- a paused hike and an
    // interrupted recording -- but only one page is ever open)
    function hrTarget() {
        return recordPageOpen ? recordHr : hrRecord
    }
    // Freshness of the displayed value changes with time, not with data:
    // hrTick is ticked while the heart rate is shown (Timer below). Only
    // while navigating: in Pause the value is shown like the altitude
    // (last value, grey).
    property real hrTick: 0
    readonly property bool hrFresh: {
        hrTick
        return navigating && HR.isFresh(hrBpmMs, Date.now(), settings.hrMode)
    }
    // "--" until the first reading of the play phase, then the last value
    readonly property string hrText: hrBpm > 0 ? "" + hrBpm : "--"
    readonly property color hrColor: {
        if (!hrFresh)
            return hrColorGrey
        var z = Prefs.zone(hrBpm, hrMax)
        return z === "blue" ? hrColorBlue : z === "green" ? hrColorGreen
             : z === "yellow" ? hrColorYellow : z === "red" ? hrColorRed : hrColorGrey
    }
    // The heart symbol: red only while the sensor is measuring right now
    // (continuous: the whole play phase; once a minute: only during the
    // sampling windows), grey the rest of the time and in Pause
    // (user's wish, 13.12.). The row itself is shown whenever the
    // measurement is switched on (settings.hr).
    readonly property color hrHeartColor: hrSampling ? hrColorRed : hrColorGrey
    property real hrRejectLogMs: 0         // throttles the "no reading" log
    // Rhythm of the once-a-minute measurement and the length of its
    // sampling window. Overridable for the host tests.
    // Measured on the watch (13.12.2026, hrmcheck harness): a cold sensor
    // reports bpm 0 at once and after ~10 s, the first usable value after
    // 13.4-16.3 s, then every ~2 s -- the window must be longer than that,
    // otherwise every minute would be skipped. (Warm, i.e. shortly after
    // it ran, the first value comes within 1 s.)
    property int hrMinuteMs: 60 * 1000
    property int hrWindowMs: 30 * 1000

    // One reading of the sensor (its own rhythm). Only while the sensor is
    // meant to run; in the once-a-minute mode only during the sampling
    // window (a late reading after the window must not count).
    function onHrReading(bpm) {
        if (!hrSampling)
            return
        if (!hrContinuous && !hrWindow)
            return
        var now = Date.now()
        if (!(bpm > 0)) {
            // No skin contact ("accuracy insufficient"): expected when the
            // watch is not worn; not an error. At most one line per minute.
            if (now - hrRejectLogMs >= 60000) {
                hrRejectLogMs = now
                console.log("gpxhike: heart rate reading without value (not worn?)")
            }
            return
        }
        hrBpm = bpm
        hrBpmMs = now
        var target = hrTarget()
        var stored
        if (hrContinuous) {
            stored = HR.onReading(target, bpm, now)
        } else {
            // Measurement of this minute done: sensor off until the next minute
            hrWindow = false
            hrWindowTimer.stop()
            stored = HR.storeSample(target, bpm, now)
        }
        if (stored > 0)
            console.log("gpxhike: heart rate minute", stored, "bpm (",
                        HR.count(target), "minutes)")
        if (!hrContinuous)
            applyHrMeasurement()
    }

    // Once a minute: opens the sampling window (sensor on) and schedules
    // the next one for the start of the next wall-clock minute -- the
    // same minute raster the record uses (hr.js). The delay is computed
    // anew on every trigger, so the rhythm cannot drift.
    function openHrWindow() {
        if (!hrWanted || hrContinuous)
            return
        hrMinuteTimer.interval = Math.max(50, hrMinuteMs - (Date.now() % hrMinuteMs))
        hrMinuteTimer.restart()
        hrWindow = true
        hrWindowTimer.restart()
    }

    // A start condition changed (Play/Pause, settings saved, window over
    // or done): timers, window and sensor follow
    function applyHrMeasurement() {
        if (!hrWanted || hrContinuous) {
            hrMinuteTimer.stop()
            hrWindowTimer.stop()
            hrWindow = false
        } else if (!hrMinuteTimer.running) {
            openHrWindow()                     // first measurement right away
        }
        var sample = hrWanted && (hrContinuous || hrWindow)
        if (sample !== hrSampling) {
            hrSampling = sample
            console.log("gpxhike: heart rate sensor", sample ? "on" : "off",
                        hrContinuous ? "(continuous)" : "(once a minute)")
        }
    }

    // Play phase begins (or resumes): a reading from before the pause is
    // no longer current; the record goes on
    function startHrMeasurement() {
        hrBpm = 0
        hrBpmMs = 0
        hrRejectLogMs = 0
        HR.setMode(hrTarget(), settings.hrMode)
        applyHrMeasurement()
    }

    // Play phase ends (Pause, leaving the page, ending the hike): the
    // partial minute is kept
    function stopHrMeasurement() {
        HR.flush(hrTarget())
        applyHrMeasurement()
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
            // the alarm: every fix older than maxFixAgeMs, with an older
            // timestamp than the last accepted one or a verbatim repeat
            // is dropped (fixstamp.js; up to 1.4.2 only the first three).
            //
            // Fixes come with 2 Hz but carry timestamps of whole seconds
            // (the Qt plugin truncates them), so a second fix within the
            // same second is fine as long as it is a new position.
            //
            // The HAL stamps its fixes on the provider's zone clock: on
            // the M600 every fix of a session was 1 h ahead of the system
            // clock (journal "age = -3608 s"). Such fixes are fresh all
            // the same and must not be dropped; when the stamps change
            // their clock the ordering anchor moves with them (2.3.0).
            var ts = positionSource.position.timestamp
            if (ts !== undefined && ts !== null && isFinite(ts.getTime())) {
                var fixMs = ts.getTime()
                var why = FixStamp.reason(fixMs, now, app.lastFix, c.latitude, c.longitude, app.maxFixAgeMs)
                if (why !== "") {
                    if (app.staleFixRejects++ < 3)
                        console.log("gpxhike: ignoring stale fix (" + why + "), age =",
                                    Math.round((now - fixMs) / 1000), "s")
                    return
                }
                var foreign = FixStamp.foreign(fixMs, now, app.maxFixAgeMs)
                if (app.lastFix && app.lastFix.ts > 0 && foreign !== app.lastFix.foreign) {
                    if (foreign)
                        console.log("gpxhike: fix timestamps ahead of the system clock by",
                                    Math.round((fixMs - now) / 1000), "s (HAL clock) -- accepted")
                    else
                        console.log("gpxhike: fix timestamps in step with the system clock again (were",
                                    Math.round((app.lastFix.ts - now) / 1000), "s ahead)")
                }
                app.lastFix = { "ts": fixMs, "lat": c.latitude, "lon": c.longitude, "foreign": foreign }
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

    // ---------- heart rate: sensor and timers ----------
    // The watch's PPG sensor via QtSensors (the same sensor type as
    // asteroid-health and asteroid-skedaddle use), but NOT created here:
    // `gpxHrSensor` is a context property set by main.cpp, which creates the
    // QHrmSensor and never destroys it -- destroying a started sensor
    // crashes on the watch at teardown (see main.cpp). Here it is only
    // switched (`active` follows hrSampling: continuous during the play
    // phase, once a minute only during the short sampling window) and read.
    // Readings with bpm 0 arrive when the watch is not worn.
    Binding {
        target: gpxHrSensor
        property: "active"
        value: app.hrSampling
        // the C++ object outlives QML: nothing to restore at teardown
        restoreMode: Binding.RestoreNone
    }
    Connections {
        target: gpxHrSensor
        function onActiveChanged() { console.log("gpxhike: HrmSensor active =", gpxHrSensor.active) }
        function onReadingChanged() { app.onHrReading(gpxHrSensor.reading.bpm) }
        function onErrorChanged() {
            if (gpxHrSensor.error !== 0)
                console.log("gpxhike: heart rate sensor error", gpxHrSensor.error)
        }
    }

    // Once a minute: the next sampling window (opened by
    // openHrWindow, which also sets the delay to the next minute start);
    // the sensor follows the window
    Timer {
        id: hrMinuteTimer
        interval: 60 * 1000          // set by openHrWindow before every start
        repeat: false
        onTriggered: {
            app.openHrWindow()
            app.applyHrMeasurement()
        }
    }
    // ... and close the window again if no valid reading came (sensor
    // off, save power; the minute is skipped)
    Timer {
        id: hrWindowTimer
        interval: app.hrWindowMs
        repeat: false
        onTriggered: {
            if (!app.hrWindow)
                return
            app.hrWindow = false
            console.log("gpxhike: heart rate window without reading")
            app.applyHrMeasurement()
        }
    }

    // The freshness of the displayed value changes with time, not with
    // data: tick every 5 s while the heart rate is shown (and at once when
    // it appears, e.g. after the display was off).
    Timer {
        interval: 5000
        running: app.hrWanted && app.displayOn
        repeat: true
        triggeredOnStart: true
        onTriggered: app.hrTick = Date.now()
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
    // While a recording runs (2.0.0) the display-off rate is 2 s instead
    // of 10 s: the way is the record here, 10 s would mean 12 m between
    // two points at hiking pace (the odometer needs its 8 m steps, too).
    readonly property int gpsIntervalRecOffMs: 2000
    property int gpsSlowAfterMs: 30 * 1000
    property bool gpsSlow: false         // display off long enough for 10 s
    readonly property int gpsIntervalMs: (!displayOn && gpsSlow)
                                         ? (recordPageOpen ? gpsIntervalRecOffMs : gpsIntervalOffMs)
                                         : gpsIntervalOnMs
    Timer {
        id: gpsSlowTimer
        interval: app.gpsSlowAfterMs
        onTriggered: if (!app.displayOn) app.gpsSlow = true
    }
    property int positionLogCount: 0
    // Fix pacing / stale fix detection (see PositionSource.onPositionChanged)
    property real lastFixMs: 0
    // The last accepted fix { ts: timestamp, lat, lon, foreign } for the
    // stale fix rule (fixstamp.js); null = none so far
    property var lastFix: null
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
        // Since 2.0.0 also while a recording is ongoing (page open or
        // paused on the list): the way shall not be cut short by the
        // display going off.
        app.setOverridesSystemGestures(app.track !== null || app.recording.ongoing)
    }
    onTrackChanged: syncOverrides()
    onRecordingChanged: syncOverrides()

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
            // The personal data of asteroid-fitbase may have changed in
            // its app meanwhile (2.0.0)
            loadFitbase()
        } else {
            gpsSlowTimer.start()
            if (track !== null)
                displayOffWithTrack = true
        }
        // Cheap moment to save the records (the app is about to idle)
        if (!displayOn) {
            persistHike()
            persistRecording()
        }
    }

    // Background: the flat mesh of the Application type animates its
    // triangles at ~11 Hz as long as it is visible, like in every AsteroidOS
    // app. The track list keeps that; the navigation and record pages are
    // looked at for hours during a hike, so the mesh is frozen there
    // (battery) - it still shows the same facets.
    property Item flatMesh: null
    property bool navPageOpen: false
    property var navItem: null       // the pushed NavPage instance
    function syncMesh() {
        if (flatMesh)
            flatMesh.animated = !(navPageOpen || recordPageOpen)
    }
    onNavPageOpenChanged: syncMesh()
    onRecordPageOpenChanged: syncMesh()
    // AsteroidOS convention: the edge indicator shows that a swipe leads to
    // another page. The right one appears when the stats page can be opened.
    readonly property bool navOnTop: navItem !== null && layerStack.currentLayer === navItem

    function findFlatMesh() {
        for (var i = 0; i < children.length; i++)
            if (children[i].animated !== undefined && children[i].centerColor !== undefined)
                flatMesh = children[i]
        syncMesh()
    }

    // Records (hike, recording): persisted every five minutes while
    // navigating (and on pause, display-off, leaving the page and at
    // shutdown), so closing the app costs at most that. Both functions
    // return early without a session.
    Timer {
        interval: 5 * 60 * 1000
        running: app.navigating
        repeat: true
        onTriggered: { app.persistHike(); app.persistRecording() }
    }
    // Graceful teardown (lipstick closing the app): last chance to save
    Component.onDestruction: { persistHike(); persistRecording() }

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

    // The turn alert's single short vibration (turnalert.js); the same
    // haptic event as the off-track alarm, played once
    NonGraphicalFeedback {
        id: turnFeedback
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

    // Name of a page on the layer stack for the journal
    function layerKind(layer) {
        if (!layer)
            return "?"
        if (layer.initialDraft !== undefined)
            return "settings page"
        if (layer.durationText !== undefined)
            return "summary page"
        if (layer.recording !== undefined)
            return "recording page"
        if (layer.trackFile !== undefined)
            return "detail page"
        return "navigation page"
    }

    function updateGpsError() {
        gpsError = (navigating && !positionSource.valid) ? qsTrId("id-gps-error") : ""
    }

    function onNewPosition() {
        if (!position)
            return
        // Recording mode (2.0.0): no track, the fix itself is the record.
        // (The record page being open tells the two sessions apart: a
        // paused hike and an interrupted recording may both be ongoing.)
        if (recordPageOpen) {
            onRecordFix()
            return
        }
        if (!track)
            return
        if (!position.reliable) {
            // No evidence (no accuracy reported or far too coarse, e.g.
            // indoors without reception): the dot moves (grey), but the
            // alarm, the statistics and the zoom leave it alone.
            distanceToTrack = NaN
            // The next-turn display goes with it (only on track with a fix)
            clearTurnAhead()
            // The way walked is not observed now: the next trusted fix
            // must not bridge the gap (stats.js odometer)
            Stats.lostPosition(stats)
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
        // The projected track position of this fix (metres from the start)
        // for the elevation figures (1.8.0), also before the statistics
        // start
        app.trackAlong = along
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
        // Hike statistics (stats.js) start with the first on-track fix and
        // then take every fix with evidence:
        //  * the projected position with the elevation of the track there
        //    (only up to elevFarM from the track: the profile of a far-away
        //    place says nothing about the way) -> ascent/descent walked
        //  * the coordinate itself -> the distance really walked (1.9.0)
        var ele = (trackElev && !(dist > elevFarM)) ? GPXJS.elevationAt(trackElev, along) : NaN
        Stats.onProgress(stats, along, ele, elevThresholdM)
        Stats.onPosition(stats, position.lat, position.lon, position.accuracy, Date.now())
        // Off-track alarm: evaluated right after the fix, at most every 10 s
        handleOffTrack(OffTrack.onFix(offTrack, dist, Date.now(), position.accuracy))
        // Turn alert (turnalert.js): a junction reached or passed while on
        // track -> one short vibration
        var onTrack = dist <= OffTrack.ON_TRACK_M
        var turn = TurnAlert.onFix(turnAlert, along, onTrack)
        if (turn)
            onTurnAlert(turn)
        // ... and the next-turn display of the navigation page (2.2.0)
        updateTurnAhead(along, onTrack)
    }

    // A fix while a recording runs (2.0.0): only fixes with evidence
    // become points of the way (record.js decides which: moved at least
    // 4 m, or a minute without moving); a fix without evidence (no
    // reception) starts a new <trkseg> after the gap, like a pause. The
    // distance is the odometer of stats.js over the fixes (as on a hike
    // since 1.9.0), so detours count and GPS drift does not.
    function onRecordFix() {
        if (!position.reliable) {
            Record.lostFix(recording)
            Stats.lostPosition(recordStats)
            return
        }
        var now = Date.now()
        var ele = altitudeAvailable ? altitude : NaN
        Record.onFix(recording, position.lat, position.lon, ele, now)
        Stats.onPosition(recordStats, position.lat, position.lon, position.accuracy, now)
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
        // "reverse" (2.0.0): the track the other way round -- a fresh one
        // according to the switch of the list, the hike's own track as the
        // hike was started (record.reverse). A copy (gpx.js reverseTrack);
        // the file is not touched.
        var rev = record ? record.reverse === true : reverseTracks
        if (rev) {
            t = GPXJS.reverseTrack(t)
            console.log("gpxhike: track reversed (reverse): start and goal swapped")
        }
        t.reversed = rev
        t.fileName = file.name
        t.path = file.path
        track = t
        overview = GPXJS.trackOverview(t)
        trackLengths = GPXJS.trackLengths(t.segments)
        // Elevation profile for the ascent/descent figures (1.8.0)
        trackElev = GPXJS.elevationProfile(t.segments, trackLengths)
        // Turn points of the track for the turn alert (1.9.0): computed
        // once here, compared per fix in onNewPosition
        turnAlert = TurnAlert.create(t.segments, trackLengths)
        console.log("gpxhike: track turns (main direction change > " + TurnAlert.TURN_DEG
                    + " deg, sustained " + TurnAlert.SUSTAIN_M + " m):", turnAlert.turns.length,
                    turnAlert.turns.map(function(x) { return Math.round(x.along) + " m/" + Math.round(x.angle) + " deg" }).join(", "))
        hasFix = false
        position = null
        navigating = false
        distanceToTrack = NaN
        nearestPoint = null
        trackAlong = NaN
        lastFixMs = 0
        lastFix = null
        staleFixRejects = 0
        lastFixReliable = false
        lastAltitude = NaN
        lastAccuracy = NaN
        accuracyCurrent = false
        clearTurnAhead()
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
            // The projected position of the hike goes on where it was (the
            // elevation figures of the statistics page need it until the
            // first new fix)
            trackAlong = isFinite(stats.progress) ? stats.progress : NaN
            // The heart rate course of the hike goes on where it stopped
            // (hr.js validates the record; none in records of older versions)
            hrRecord = HR.restore(record.hr)
            if (isFinite(record.lastLat) && isFinite(record.lastLon)) {
                position = { "lat": record.lastLat, "lon": record.lastLon, "accuracy": NaN,
                             "reliable": false, "alt": NaN, "altValid": false }
                hasFix = true
            }
            if (isFinite(record.lastAltMsl))
                lastAltitude = record.lastAltMsl
            console.log("gpxhike: hike continued: elapsed =", Math.round(stats.elapsedMs / 1000),
                        "s, walked =", Math.round(stats.walkedM), "m")
            if (HR.count(hrRecord) > 0)
                console.log("gpxhike: heart rate course continued:", HR.count(hrRecord),
                            "minutes,", hrRecord.mode)
        } else {
            stats = Stats.create()
            hrRecord = HR.create()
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

    // ---------- the detail page of a track (2.1.0) ----------
    // A tap on the list opens the detail page. "reverse" belongs to the
    // track shown (reverseTrackPath): another track starts with the
    // switch off. The page is pushed first, the file is parsed for the
    // total length when it has slid in (detailParseTimer).
    function openTrackDetails(file) {
        loadError = ""
        if (reverseTrackPath !== file.path) {
            reverseTracks = false
            reverseTrackPath = file.path
        }
        detailDistanceM = NaN
        detailFile = file
        console.log("gpxhike: opening the details of", file.path)
        detailItem = layerStack.push(detailLayer)
        detailParseTimer.restart()
    }

    // Total length of the detailed track (gpx.js). An unreadable file
    // shows the toast on the detail page ("Tour starten" would fail the
    // same way, see selectTrack).
    function parseDetailTrack() {
        if (detailItem === null || detailFile === null)
            return
        var text = gpxFiles.readTextFile(detailFile.path)
        var t = text ? GPXJS.parseGpx(text) : null
        detailDistanceM = t ? GPXJS.trackLengths(t.segments).total : NaN
        if (t)
            console.log("gpxhike: details:", detailFile.name, "total",
                        Units.fmtKm(imperial, detailDistanceM))
        else
            loadError = qsTrId("id-load-error")
    }

    // The detail page goes (without an animation: the LayerStack's pop
    // jumps; "Tour starten" pushes the navigation page right after, which
    // slides in over the track list). Back swipe and arrow pop the page
    // themselves -- see the LayerStack's onCurrentLayerChanged.
    function popDetails() {
        var item = detailItem
        detailItem = null
        detailFile = null
        detailParseTimer.stop()
        if (item !== null && layerStack.layers.indexOf(item) >= 0)
            layerStack.pop(item)
    }

    // "Tour starten" on the detail page: the track is loaded and the map
    // shown. The detail page makes room -- the navigation page takes its
    // depth, so the back gesture of the map leads to the track list as
    // before (the hike logic there is unchanged). A hike on this track is
    // continued; another session running is ended first (the question;
    // normally already asked when the list was tapped).
    function startFromDetails() {
        var file = detailFile
        if (!file)
            return
        if (recording.ongoing) {
            askEndRecording(questionEndRecordForOther)
            return
        }
        if (hike.ongoing && file.path !== hike.path) {
            askEndHike(questionEndForOther)
            return
        }
        popDetails()
        selectTrack(file, hike.ongoing ? loadHikeRecord() : null)
    }

    // Parses the detailed track once its page has slid in
    Timer {
        id: detailParseTimer
        interval: app.detailParseDelayMs
        onTriggered: app.parseDetailTrack()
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
        // ... and the turn alert measures anew (no alert bridging the pause)
        TurnAlert.reanchor(turnAlert)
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
        // Heart rate measurement (if switched on in the settings)
        startHrMeasurement()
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
        stopHrMeasurement()
        // Paused: the map is north-up again (user's wish, 13.12.) -- no
        // course without movement anyway, and so the direction of the track
        // is readable "like on a map" while standing.
        heading = Heading.create()
        course = NaN
        console.log("gpxhike: course none -> map north-up (paused)")
        resetOffTrack()
        TurnAlert.reanchor(turnAlert)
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
        stopHrMeasurement()
        // The last heart rate belonged to this visit of the page
        hrBpm = 0
        hrBpmMs = 0
        resetOffTrack()
        if (hike.ongoing)
            persistHike()
        clearRuntimeState()
        stats = Stats.create()
        gpxFiles.rescan()
        // A start question still waiting (a recording was not ended either)?
        askNextStartQuestion()
    }

    // The loaded track and everything derived from it (not the hike record)
    function clearRuntimeState() {
        track = null
        trackLengths = null
        trackElev = null
        trackAlong = NaN
        overview = null
        position = null
        hasFix = false
        nearestPoint = null
        distanceToTrack = NaN
        course = NaN
        heading = Heading.create()
        turnAlert = TurnAlert.create()
        clearTurnAhead()
        navPageOpen = false
        navItem = null
    }

    // ---------- recording a track (2.0.0): start, pause, end ----------
    // Pure state in record.js; the record page is RecordPage.qml. `navigating`
    // means "GPS (and heart rate) run" here as on the navigation page, so
    // everything that hangs on it (sources, fix timeout, evidence, HR
    // timers, keep-resident) works for the recording unchanged.

    function loadRecordingRecord() {
        return Record.parse(gpxFiles.settingValue(recordSettingKey, ""))
    }

    function persistRecording() {
        if (!recording.ongoing)
            return
        gpxFiles.setSetting(recordSettingKey, JSON.stringify(
                                Record.record(recording, Stats.snapshot(recordStats, Date.now()),
                                              position, lastAltitude, Date.now(),
                                              HR.serialize(recordHr))))
    }

    // "Track aufzeichnen" on the list (no hike running -- otherwise the
    // handler asked first): the recording starts at once and the record
    // page opens. The first point comes with the first fix with evidence.
    function startRecording() {
        recording = Record.begin(gpxFiles.recordDir(), Date.now())
        recordStats = Stats.create()
        // No track: the statistics start right away at "0 m along"; the
        // first fix anchors the odometer
        Stats.onTrack(recordStats, 0, true, Date.now())
        recordHr = HR.create()
        HR.setMode(recordHr, settings.hrMode)
        lastAltitude = NaN
        console.log("gpxhike: recording started,", recording.name, "->", recording.dir)
        openRecordPage(true)
        persistRecording()
    }

    // Opens the record page; play = the recording runs at once (start,
    // resume), otherwise paused (continue question, chevron on the list)
    function openRecordPage(play) {
        loadError = ""
        recordPageOpen = true
        recordItem = layerStack.push(recordLayer)
        recordPlay(play)
    }

    // Play phase of the recording on/off. Like startNavigation() /
    // pauseNavigation() without the track parts: a new GPS session
    // (fixes from before are not current), the statistics' play time, the
    // heart rate measurement, and a new <trkseg> of the way after every
    // interruption (nothing bridges the gap).
    function recordPlay(on) {
        var now = Date.now()
        if (on) {
            gpsError = ""
            resetOffTrack()
            lastFixMs = 0
            staleFixRejects = 0
            lastFixReliable = false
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
            Stats.setPlaying(recordStats, true, now)
            Record.lostFix(recording)        // the way goes on with a new segment
            startHrMeasurement()
            updateGpsError()
        } else {
            navigating = false
            stopHrMeasurement()
            resetOffTrack()
            gpsRestartTimer.stop()
            fixWatch.stop()
            gpsEnabled = true
            Stats.setPlaying(recordStats, false, now)
        }
        persistRecording()
        console.log("gpxhike: recording", on ? "running" : "paused,", Record.pointCount(recording),
                    "points,", Math.round(recordStats.walkedM), "m")
    }

    // Called when the record page is popped (back arrow or swipe): the
    // recording is paused and goes on -- the record keeps everything, the
    // list shows the stop button and the chevron; the track list is not
    // blocked (nothing loaded).
    function leaveRecordPage() {
        recordPlay(false)
        recordPageOpen = false
        recordItem = null
        // The last readings belonged to this visit of the page
        hrBpm = 0
        hrBpmMs = 0
        position = null
        hasFix = false
        // A start question still waiting (a hike was not ended either)?
        askNextStartQuestion()
    }

    // "Ja" on "end the recording now?" (stop button on the record page or
    // on the list): the recording ends -- the way is written as a GPX named
    // after the start into the track folder (GpxFileList::writeTextFile,
    // atomic), the session goes to asteroid-fitbase as a workout (type
    // "hike": distance, play time, calories, TRIMP, heart rate course --
    // FitbaseBridge::writeWorkout) and the summary is shown (title
    // "Recording finished"). Without a single recorded point nothing is
    // saved (the summary shows the time only). "+ Hm" stays "--": a
    // recording has no track profile, and the GPS altitude wobbles too
    // much for the threshold method (see stats.js).
    function finishRecording() {
        if (navigating)
            recordPlay(false)
        var rec = recording
        var st = recordStats
        var hr = recordHr
        var now = Date.now()
        var points = Record.pointCount(rec)
        var walked = st.started ? st.walkedM : 0
        // Play time of the statistics (pauses excluded); since the start
        // of the recording should the statistics be missing
        var elapsedMs = st.started ? Stats.elapsed(st, now) : Math.max(0, now - rec.startedMs)
        var gpxPath = ""
        if (points > 0) {
            gpxPath = rec.dir + "/" + rec.name + ".gpx"
            lastGpxPath = gpxPath
            if (!gpxFiles.writeTextFile(gpxPath, Record.toGpx(rec, "asteroid-gpxhike"))) {
                gpxPath = ""
                //% "The recording could not be saved"
                loadError = qsTrId("id-record-save-error")
            }
        }
        var avgHr = HR.avgWeighted(hr)
        var maxHr = HR.max(hr)
        var kcal = HR.kcal(hr, personalSex, totalWeightKg, personalAge)
        if (points > 0 && fitbase.fitbaseInstalled()) {
            lastWorkout = {
                "startMs": rec.startedMs, "endMs": Math.max(rec.startedMs, Record.lastPointMs(rec)),
                "durationS": elapsedMs / 1000, "distanceM": walked,
                "kcal": HR.count(hr) > 0 ? kcal : -1,
                "trimp": isFinite(avgHr) ? HR.trimp(elapsedMs / 60000, avgHr, restBpm, hrMax,
                                                     personalSex === Prefs.SEX_FEMALE) : -1,
                "hrAvg": isFinite(avgHr) ? Math.round(avgHr) : 0,
                "hrMax": isFinite(maxHr) ? Math.round(maxHr) : 0,
                "hr": HR.hrCourse(hr, rec.startedMs) }
            var wPath = fitbase.writeWorkout(lastWorkout.startMs, lastWorkout.endMs,
                                             lastWorkout.durationS, lastWorkout.distanceM,
                                             lastWorkout.kcal, lastWorkout.trimp,
                                             lastWorkout.hrAvg, lastWorkout.hrMax, lastWorkout.hr)
            console.log("gpxhike: workout for asteroid-fitbase:", wPath !== "" ? wPath : "not written")
        }
        summary = { "title": qsTrId("id-record-summary"), "name": rec.name,
                    "durationText": Stats.fmtDuration(elapsedMs),
                    "walkedText": Units.fmtKm(imperial, walked),
                    "ascentText": "--",
                    "descentText": "--",
                    "speedText": Units.fmtSpeed(imperial, Stats.speedKmh(st, now)) || "--",
                    "hrAvgText": isFinite(avgHr) ? "" + Math.round(avgHr) : "--",
                    "hrMaxText": isFinite(maxHr) ? "" + Math.round(maxHr) : "--",
                    "kcalText": HR.count(hr) > 0 ? Math.round(kcal) + " kcal" : "--" }
        console.log("gpxhike: recording finished:", summary.durationText + ",",
                    points, "points |", summary.walkedText, "| speed", summary.speedText,
                    "| HR avg", summary.hrAvgText, "max", summary.hrMaxText, "|",
                    summary.kcalText, "(", HR.count(hr), "minutes) | GPX", gpxPath || "none")
        endRecording()
        // The record page (the question came from its stop button) goes
        // away -- the summary replaces it. Popping it runs
        // leaveRecordPage() through the LayerStack's layer change.
        if (recordItem !== null && recordItem.pop) {
            recordItem.pop()
            if (recordItem !== null)
                leaveRecordPage()
        } else {
            leaveRecordPage()
        }
        layerStack.push(summaryLayer)
    }

    // The recording is over (or dropped at the start question): record
    // and heart rate course gone, the new GPX shows up in the list
    function endRecording() {
        recording = Record.create()
        recordHr = HR.create()
        recordStats = Stats.create()
        navigating = false
        stopHrMeasurement()
        resetOffTrack()
        gpxFiles.setSetting(recordSettingKey, "")
        gpxFiles.rescan()
        console.log("gpxhike: recording ended")
    }

    // Chevron on the list: back to the record page of the ongoing
    // recording (paused); the record page's play button resumes it
    function reopenRecording() {
        if (!recording.ongoing)
            return
        openRecordPage(false)
    }

    // "Ja" on the continue question at the start (2.0.0): the recording
    // goes on where it stopped -- points, distance, play time, heart rate
    // course and last altitude from the record; the record page opens
    // paused (the position only shows the last known place, grey)
    function continueRecording(rec) {
        recording = Record.fromRecord(rec)
        recordStats = Stats.restore(rec.stats)
        if (!recordStats.started)
            Stats.onTrack(recordStats, 0, false, Date.now())
        recordHr = HR.restore(rec.hr)
        lastAltitude = isFinite(rec.lastAltMsl) ? rec.lastAltMsl : NaN
        if (isFinite(rec.lastLat) && isFinite(rec.lastLon)) {
            position = { "lat": rec.lastLat, "lon": rec.lastLon, "accuracy": NaN,
                         "reliable": false, "alt": NaN, "altValid": false }
            hasFix = true
        }
        console.log("gpxhike: recording continued:", rec.name, Record.pointCount(recording),
                    "points, elapsed", Math.round(recordStats.elapsedMs / 1000), "s, walked",
                    Math.round(recordStats.walkedM), "m", HR.count(recordHr) > 0
                    ? "| heart rate course " + HR.count(recordHr) + " minutes" : "")
        openRecordPage(false)
    }

    // ---------- ending and continuing a hike (1.5.0) ----------

    // Stop button on the track list, or another track chosen while a hike
    // runs (the hike has to be ended first)
    function askEndHike(kind) {
        questionKind = kind
        //% "Do you want to end the hike now?"
        question = qsTrId("id-end-hike-question")
    }

    // The same for a recording (2.0.0): the stop button (on the list or on
    // the record page), or a track chosen while a recording runs
    function askEndRecording(kind) {
        questionKind = kind
        //% "Do you want to end the recording now?"
        question = qsTrId("id-end-record-question")
    }

    // Trash icon of a track (2.0.0): the question names the track ("Nein"
    // keeps it). The track of a running hike is not deleted -- the hike
    // would lose its basis; a toast says so instead (the hike is ended
    // first, then deleted).
    function askDeleteTrack(file) {
        if (hike.ongoing && file.path === hike.path) {
            //% "This track belongs to the running hike - end the hike first"
            loadError = qsTrId("id-delete-hike-track")
            console.log("gpxhike: track of the running hike not deleted:", file.path)
            return
        }
        pendingDelete = file
        deleteQuestions++
        questionKind = questionDelete
        //% "Delete track %1 from the watch?"
        question = qsTrId("id-delete-track-question").arg(file.name)
    }

    // "Ja" on the delete question: the file goes (GpxFileList::deleteTrack
    // only removes GPX files lying in the track folders) and the list is
    // rescanned there. Asked on the detail page (2.1.0): the page of the
    // deleted track goes too -- back to the list.
    function deleteTrack() {
        var file = pendingDelete
        pendingDelete = null
        if (file && gpxFiles.deleteTrack(file.path)) {
            console.log("gpxhike: track deleted:", file.path)
            if (detailFile !== null && detailFile.path === file.path)
                popDetails()
        }
    }

    // App start: an unfinished session asks whether to continue it -- a
    // hike (1.5.0) and, since 2.0.0, a recording; both may be waiting
    // (a paused hike and an interrupted recording). One question at a
    // time: the next one comes when the page the previous answer opened
    // is left again (askNextStartQuestion).
    function checkHikeAtStart() {
        pendingRecord = loadHikeRecord()
        pendingRecordRecord = loadRecordingRecord()
        askNextStartQuestion()
    }

    function askNextStartQuestion() {
        // Only over the track list: a question over a page that is not on
        // top would be invisible (the detail page since 2.1.0 asks again
        // when it goes)
        if (question !== "" || navPageOpen || recordPageOpen || detailItem !== null)
            return
        if (pendingRecordRecord) {
            questionKind = questionContinueRecord
            //% "Do you want to continue the recording %1?"
            question = qsTrId("id-resume-record-question").arg(pendingRecordRecord.name)
            console.log("gpxhike: unfinished recording found:", pendingRecordRecord.name,
                        pendingRecordRecord.segs.length, "segments")
        } else if (pendingRecord) {
            questionKind = questionContinue
            //% "Do you want to continue the hike %1?"
            question = qsTrId("id-resume-hike-question").arg(Hike.nameOf(pendingRecord))
            console.log("gpxhike: unfinished hike found:", pendingRecord.trackPath)
        }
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
        } else if (kind === questionContinueRecord) {
            var rrec = pendingRecordRecord
            pendingRecordRecord = null
            continueRecording(rrec)
        } else if (kind === questionDelete) {
            deleteTrack()
        } else if (kind === questionEndRecord || kind === questionEndRecordForOther) {
            finishRecording()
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
        } else if (kind === questionContinueRecord) {
            // Not continued: the recording is dropped (nothing is saved)
            pendingRecordRecord = null
            endRecording()
        } else if (kind === questionEnd) {
            reopenHike()
        } else if (kind === questionEndRecord) {
            // The stop button on the LIST: back to the record page, paused
            // (from the record page itself the question just goes away)
            if (recordItem === null)
                reopenRecording()
        }
        // questionEndForOther / questionEndRecordForOther: stay on the
        // list, the session goes on; questionDelete: the track stays
        pendingDelete = null
        askNextStartQuestion()
    }

    // "Ja" on "end now?": the hike is over, the summary is shown. Asked from
    // the track list, so the track is not loaded: the values come from the
    // record (its elapsed time is the snapshot incl. the running interval).
    // Since 1.8.0 also: the average speed, the average and maximum heart
    // rate and the calories of the heart rate course (hr.js; Keytel with
    // sex, age and weight from the settings). Since 1.9.0 the ascent and
    // descent are the ones REALLY walked (stats.js: accumulated per fix
    // from the track's elevation profile at the projected position,
    // including what is left below the threshold); records of versions up
    // to 1.8.0 have no such figures and fall back to the elevation of the
    // section covered on the track (from the hike's start position to its
    // end position -- the GPX is read again if the track is not loaded).
    // "--" where the data is missing (track without <ele>, no measurement).
    function finishHike() {
        var rec = loadHikeRecord()
        var st = rec ? Stats.restore(rec.stats) : Stats.create()
        var hr = rec ? HR.restore(rec.hr) : HR.create()
        var now = Date.now()
        var walked = st.started ? st.walkedM : 0
        var ele = st.started ? Stats.elevationDone(st) : { "up": NaN, "down": NaN }
        if (st.started && !isFinite(ele.up) && isFinite(st.startAlong) && isFinite(st.progress)) {
            // record of a version before 1.9.0: section on the track
            var prof = (track && track.path === hike.path && trackElev) ? trackElev : null
            if (!prof) {
                var text = gpxFiles.readTextFile(hike.path)
                var t = text ? GPXJS.parseGpx(text) : null
                if (t)
                    prof = GPXJS.elevationProfile(t.segments, GPXJS.trackLengths(t.segments))
                else
                    console.log("gpxhike: summary: track not readable, no elevation figures")
            }
            ele = GPXJS.elevationFrom(prof, Math.min(st.startAlong, st.progress),
                                      elevThresholdM, Math.max(st.startAlong, st.progress))
        }
        var avgHr = HR.avgWeighted(hr)
        var maxHr = HR.max(hr)
        // The calorie formula: sex, age and weight in use (2.0.0: from
        // asteroid-fitbase when installed, plus the backpack weight)
        var kcal = HR.kcal(hr, personalSex, totalWeightKg, personalAge)
        var durationMs = Hike.durationMs(hike, st, st.elapsedMs, now)
        summary = { "title": qsTrId("id-hike-summary"), "name": hike.name,
                    "durationText": Stats.fmtDuration(durationMs),
                    "walkedText": Units.fmtKm(imperial, walked),
                    "ascentText": Units.fmtEle(imperial, ele.up) || "--",
                    "descentText": Units.fmtEle(imperial, ele.down) || "--",
                    "speedText": Units.fmtSpeed(imperial, Stats.speedKmh(st, now)) || "--",
                    "hrAvgText": isFinite(avgHr) ? "" + Math.round(avgHr) : "--",
                    "hrMaxText": isFinite(maxHr) ? "" + Math.round(maxHr) : "--",
                    "kcalText": HR.count(hr) > 0 ? Math.round(kcal) + " kcal" : "--" }
        console.log("gpxhike: hike finished:", summary.durationText + ",", summary.walkedText,
                    "| up", summary.ascentText, "down", summary.descentText,
                    "| speed", summary.speedText, "| HR avg", summary.hrAvgText, "max",
                    summary.hrMaxText, "|", summary.kcalText, "(" + HR.count(hr), "minutes)")
        // Since 2.0.0 the hike also goes to asteroid-fitbase's unified
        // workout store (type "hike"): distance really walked, play time,
        // calories, TRIMP and the heart rate course (FitbaseBridge)
        if (fitbase.fitbaseInstalled()) {
            var endMs = isFinite(rec.savedAtMs) && rec.savedAtMs > hike.startedMs ? rec.savedAtMs : now
            lastWorkout = {
                "startMs": hike.startedMs, "endMs": endMs, "durationS": durationMs / 1000,
                "distanceM": walked, "kcal": HR.count(hr) > 0 ? kcal : -1,
                "trimp": isFinite(avgHr) ? HR.trimp(durationMs / 60000, avgHr, restBpm, hrMax,
                                                     personalSex === Prefs.SEX_FEMALE) : -1,
                "hrAvg": isFinite(avgHr) ? Math.round(avgHr) : 0,
                "hrMax": isFinite(maxHr) ? Math.round(maxHr) : 0,
                "hr": HR.hrCourse(hr, hike.startedMs) }
            var wPath = fitbase.writeWorkout(lastWorkout.startMs, lastWorkout.endMs,
                                             lastWorkout.durationS, lastWorkout.distanceM,
                                             lastWorkout.kcal, lastWorkout.trimp,
                                             lastWorkout.hrAvg, lastWorkout.hrMax, lastWorkout.hr)
            console.log("gpxhike: workout for asteroid-fitbase:", wPath !== "" ? wPath : "not written")
        }
        endHike()
        navigating = false
        stopHrMeasurement()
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
        loadFitbase()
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
                        : (layers.length === 1 ? "(" + app.layerKind(layers[0]) + " on top)"
                           : "(" + app.layerKind(layers[layers.length - 1]) + " on top)"))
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
            // The record page went (2.0.0): the recording is paused and
            // goes on; recordItem is still set when the page pops itself
            if (app.recordItem !== null && layers.indexOf(app.recordItem) < 0)
                app.leaveRecordPage()
            // The detail page went by the back swipe or its arrow (2.1.0;
            // start and delete clear the properties themselves). A start
            // question waiting meanwhile comes now.
            if (app.detailItem !== null && layers.indexOf(app.detailItem) < 0) {
                app.detailItem = null
                app.detailFile = null
                console.log("gpxhike: details closed")
                app.askNextStartQuestion()
            }
            if (currentLayer === null && app.track !== null)
                app.leaveNavPage()
        }
    }

    Component {
        id: selectLayer
        SelectPage {
            loadErrorText: app.loadError
            // Stop button and chevron for a hike (1.5.0) or a recording (2.0.0)
            hikeOngoing: app.hike.ongoing
            hikeName: app.hike.name
            recordingOngoing: app.recording.ongoing
            recordingName: app.recording.ongoing ? app.recording.name : ""
            question: app.question
            onSelectRequested: (file) => {
                if (app.recording.ongoing) {
                    // A track while a recording runs: one session at a
                    // time, the recording has to be ended first
                    app.askEndRecording(app.questionEndRecordForOther)
                } else if (app.hike.ongoing && file.path !== app.hike.path) {
                    // Another track while a hike is running: one hike at a
                    // time, the running one has to be ended first
                    app.askEndHike(app.questionEndForOther)
                } else {
                    // The details of the track (2.1.0); "Tour starten" there
                    // continues the hike's own track or loads a fresh one
                    app.openTrackDetails(file)
                }
            }
            onDismissError: app.loadError = ""
            onStopRequested: {
                if (app.recording.ongoing)
                    app.askEndRecording(app.questionEndRecord)
                else
                    app.askEndHike(app.questionEnd)
            }
            onOpenRequested: {
                if (app.recording.ongoing)
                    app.reopenRecording()
                else
                    app.reopenHike()
            }
            onRecordRequested: {
                if (app.hike.ongoing) {
                    // A hike runs: it has to be ended first (one session
                    // at a time), then the record row is tapped again
                    app.askEndHike(app.questionEndForOther)
                } else if (!app.recording.ongoing) {
                    app.startRecording()
                }
            }
            onYes: app.answerYes()
            onNo: app.answerNo()
        }
    }

    // Detail page of a track (2.1.0): plain layer on the stack, pushed by
    // a tap on the track list (openTrackDetails). The back swipe and the
    // arrow pop it (the LayerStack's onCurrentLayerChanged clears
    // detailItem); "Tour starten" replaces it with the navigation page
    // (startFromDetails), the delete question comes over it and "Ja"
    // returns to the list (deleteTrack).
    Component {
        id: detailLayer
        TrackDetailPage {
            trackFile: app.detailFile
            distanceText: Units.fmtKm(app.imperial, app.detailDistanceM) || "--"
            // "reverse": the switch of this track (per track for the
            // session); with a hike on this track the hike's direction,
            // locked
            reverse: app.reverseTracks
            reverseLocked: app.hike.ongoing && app.detailFile !== null
                          && app.hike.path === app.detailFile.path
            hikeReverse: app.hike.reverse === true
            // The questions (delete / end another session) and loading
            // errors appear over the page that is on top
            question: app.question
            errorText: app.loadError
            onStartRequested: app.startFromDetails()
            onDeleteRequested: app.askDeleteTrack(app.detailFile)
            onReverseToggled: (on) => {
                app.reverseTracks = on
                console.log("gpxhike: reverse", on ? "on: the track is walked the other way round" : "off",
                            "-", app.detailFile.path)
            }
            onYes: app.answerYes()
            onNo: app.answerNo()
            onDismissError: app.loadError = ""
        }
    }

    // Summary after ending a hike (main.qml: finishHike): plain layer on the
    // stack; "OK" pops it, the back gesture works as well (the hike is
    // already ended when the page appears).
    Component {
        id: summaryLayer
        SummaryPage {
            titleText: app.summary.title
            trackName: app.summary.name
            durationText: app.summary.durationText
            walkedText: app.summary.walkedText
            ascentText: app.summary.ascentText
            descentText: app.summary.descentText
            speedText: app.summary.speedText
            hrAvgText: app.summary.hrAvgText
            hrMaxText: app.summary.hrMaxText
            kcalText: app.summary.kcalText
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
            // Next turn ahead (2.2.0): symbol + distance below the accuracy,
            // only while on track with a current fix (the page checks
            // navigating and fixReliable itself, like the accuracy label)
            turnAheadM: app.turnAheadM
            turnKind: app.turnKind
            // Heart rate (1.7.0): shown while the measurement is switched
            // on (Play and Pause); the heart red only while the sensor measures
            hrVisible: app.settings.hr
            hrText: app.hrText
            hrColor: app.hrColor
            hrHeartColor: app.hrHeartColor
            displayOn: app.displayOn
            // Units of the labels: metric or feet/miles (1.9.0)
            imperial: app.imperial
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
                // The elevation figures are computed for this visit of the
                // page only (1.8.0)
                app.refreshElevation()
                layerStack.push(statsLayer)
            }
        }
    }

    // Record page (2.0.0): plain layer on the stack like the navigation
    // page. Its strings depend on the time and on fields of the stats
    // object that do not notify: a tick per second while it is on top and
    // the display is on (like the statistics page).
    property real recordTick: 0
    Timer {
        interval: 1000
        running: app.recordPageOpen && app.displayOn
        repeat: true
        triggeredOnStart: true
        onTriggered: app.recordTick = Date.now()
    }

    Component {
        id: recordLayer
        RecordPage {
            recording: app.navigating
            // Units of the labels: metric or feet/miles (1.9.0)
            imperial: app.imperial
            // Distance: the odometer of the recording (stats.js), whole
            // metres below a kilometre (no raster -- the figure grows with
            // every counted step); elapsed: the play time (pauses excluded)
            // as h:mm:ss / m:ss
            distanceText: {
                app.recordTick
                return Units.fmtDistM(imperial, app.recordStats.walkedM) || "--"
            }
            elapsedText: {
                app.recordTick
                return Record.fmtClock(Stats.elapsed(app.recordStats, app.recordTick))
            }
            altitude: app.lastAltitude
            altitudeCurrent: app.altitudeCurrent
            satsInView: app.satsInView
            satsUsable: app.satsUsable
            fixReliable: app.fixReliable
            gpsErrorText: app.gpsError
            // Heart rate like the navigation page
            hrVisible: app.settings.hr
            hrText: app.hrText
            hrColor: app.hrColor
            hrHeartColor: app.hrHeartColor
            // The end question of the stop button lies on this page (the
            // track list's overlay would be invisible below it)
            question: app.question
            onStartRequested: app.recordPlay(true)
            onPauseRequested: app.recordPlay(false)
            onStopRequested: app.askEndRecording(app.questionEndRecord)
            onYes: app.answerYes()
            onNo: app.answerNo()
        }
    }

    Component {
        id: statsLayer
        StatsPage {
            altitude: app.lastAltitude
            altitudeCurrent: app.altitudeCurrent
            // Units of the values: m / km or ft / mi (units.js, 1.9.0).
            // "Gegangen" is the distance really walked since 1.9.0
            // (stats.js odometer over the GPS fixes).
            imperial: app.imperial
            walkedText: {
                app.statsTick
                return (app.stats.started ? Units.fmtKm(imperial, app.stats.walkedM) : "") || "--"
            }
            toGoText: {
                app.statsTick
                // the whole track until the statistics start (1.8.0-r2)
                return Units.fmtKm(imperial, Stats.remainingOrTotal(app.stats, app.trackLength)) || "--"
            }
            // Ascent/descent still ahead: computed when the page is opened
            // (main.qml: refreshElevation), not per fix
            ascentText: app.elevUpText
            descentText: app.elevDownText
            elapsedText: {
                app.statsTick
                // "--" until the statistics start (like walked and the speed)
                return (app.stats.started ? Stats.fmtDuration(Stats.elapsed(app.stats, app.statsTick)) : "") || "--"
            }
            speedText: {
                app.statsTick
                return Units.fmtSpeed(imperial, Stats.speedKmh(app.stats, app.statsTick)) || "--"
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
            // 2.0.0: with asteroid-fitbase the personal data are shown
            // from there (read-only), the backpack weight is added
            fitbaseMode: app.fitbaseOn
            fitbasePersonal: app.fitbasePersonal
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