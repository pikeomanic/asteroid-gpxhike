SUMMARY = "GPX track navigation app for AsteroidOS"
DESCRIPTION = "Follow a preloaded GPX track while hiking: shows the track \
relative to the current GPS position with automatic scaling and the \
distance to the nearest point on the track."
LICENSE = "GPL-3.0-or-later"
LIC_FILES_CHKSUM = "file://LICENSE;md5=84dcc94da3adb52b53ae4fa38fe49e5d"

PV = "2.3.0"
PE = "1"
# 2.3.0 (25.12.): FINISH FLAG with the distance to the goal (user's wish):
#     when no turn lies ahead of the position any more (past the last turn
#     or a track without turns), the next-turn row of the map page shows a
#     small flag (TurnIcon.qml kind "finish" = turnalert.js FINISH) with
#     goalAhead = the end of the track in the direction of travel, formatted
#     like the turn distance, down to "0 m". Reverse mode (2.0.0) needs no
#     extra code (the track is turned around when it is loaded) -- now
#     tested in the logic and the smoke test. FIX TIMESTAMPS: the HAL
#     stamps fixes on the provider's zone clock (on the M600 1 h ahead of
#     the system clock); the stale fix rule moved into the new pure
#     fixstamp.js and takes a fix whose stamp agrees with the system clock
#     even when it is "older" than the last accepted one, if that was
#     stamped ahead (the stamps changed their clock; until 2.2.0 every fix
#     was dropped for up to an hour then). At the source: provider
#     geoclue-provider-hybris-hal r10 (patch 0006) replaces implausible
#     stamps by the system clock. No new texts. Logic 426/426 (+12),
#     smoke 421/421 (+20).
# 2.2.0 (25.12.): the turn alert comes 12 m before the junction (user's
#     wish: 10-15 m; until 1.9.0 5 m) and the map page shows the NEXT
#     TURN below the accuracy label (same font and size): a symbol --
#     vertical line = direction of travel, turn line branching off up
#     (slight, ~45 deg), sideways (normal) or down (sharp, more than
#     135 deg), left or right: six symbols, TurnIcon.qml, chosen by
#     turnalert.js kindOf -- with the distance (units.js fmtAhead: whole
#     metres to 100 m, 10 m steps, then km). Only on track with a current
#     fix: off the track, without reception, paused or without a turn
#     ahead nothing is shown. turnalert.js nextTurn/distanceAhead take
#     the direction of travel (walking back mirrors the side) and keep a
#     turn point 5 m past it as "0 m" against GPS jitter. No new texts.
#     Logic 414/414 (+15), smoke 401/401 (+44).
# 2.1.0 (23.12.): detail screen of a track (user's wish). A tap on the
#     track list no longer loads the track but opens TrackDetailPage.qml
#     one layer to the right: back arrow top left (or the edge swipe),
#     trash top right, the file name as a block of two lines, "Total
#     distance" (the whole track, parsed 300 ms after the push so the
#     slide is not stalled; fmtKm), the "reverse" switch -- moved here
#     from the list, now per track for the session (reverseTrackPath),
#     locked and showing the hike's direction while a hike runs on this
#     track -- and "Tour starten" at the bottom: the detail page is popped
#     (LayerStack.pop) and the navigation page pushed in its place, so the
#     map lies at depth 1 as before and its back gesture leads to the
#     list. Delete from the page: the question over the page, "Ja"
#     deletes and returns to the list. The list lost the switch and the
#     trash icons. Two new IDs in 9 catalogs (52 texts). Logic 399/399,
#     smoke 357/357 (+17).
# 2.0.0: five wishes of 22./23.12. (a) Title bar on the track list: the
#     launcher icon and "GPXHike", below it "Track selection"; a
#     "reverse" switch (default off): the NEXT track loaded is walked
#     the other way round (gpx.js reverseTrack: a copy with the segments
#     and points reversed -- start and goal swap, lengths, elevation
#     profile and turn alert follow; the file is not touched); the flag
#     belongs to the hike (hike.js record field "reverse"), so
#     continuing keeps the direction. (b) A trash icon per track:
#     "Delete track %1 from the watch?" -- GpxFileList::deleteTrack
#     removes only GPX files lying directly in the track folders; the
#     track of a running hike is refused with a toast. (c) "Record
#     track": a recording mode without a loaded track -- new record.js
#     (points only from fixes with evidence, one per 4 m or per minute
#     when standing, a new <trkseg> after every pause/dropout/jump; GPX
#     1.1 writer; record for QSettings like the hike) and RecordPage.qml
#     (time, distance, elapsed time, altitude large; SAT/HR small top
#     right; small play/pause + stop; the stop question lies on the
#     page). End -> GPX <yyyy-MM-dd_HHmmss>.gpx into the track folder
#     (GpxFileList::recordDir/writeTextFile, atomic), summary
#     ("Recording finished"), continue question at the start. GPS 2 s
#     instead of 10 s with the display off while recording. One session
#     at a time: a recording and a hike never run together (the other
#     has to be ended first); both may be ongoing PAUSED. (d) The bridge
#     to asteroid-fitbase (fitbasebridge.{h,cpp}, context property
#     "fitbase", the pattern of asteroid-workout): with fitbase
#     installed sex, age and body weight come from there (settings page
#     shows them read-only; this app keeps units, heart rate on/off and
#     rate, and the new "Backpack / gear weight", default 10 kg, added
#     to the body weight for Keytel -- prefs.js totalWeight); finished
#     hikes and recordings go to the unified workout store
#     (~/.asteroid-workouts/<date>-<time>-hike.json: distance, play
#     time, kcal, TRIMP (hr.js trimp, fitbase's formula, resting HR from
#     its table), HR course). 13 new texts in 9 catalogs. New files
#     record.js, RecordPage.qml, fitbasebridge.{h,cpp}.
#     Tests: logic 399 (+41), smoke 340 (+73).
# 1.9.0: three wishes of 19.12. (a) "Gegangen" is the distance REALLY
#     walked: stats.js keeps an odometer over the GPS fixes with evidence
#     (step 8 m, with coarse fixes up to 30 m; standing drift < 0.3 m/s
#     and jumps > 7 m/s do not count; after a pause / a fix without
#     evidence the next fix only anchors) instead of the dead-band
#     odometer over the projected track position; the summary's "+ Hm"
#     are the ascent/descent really walked (threshold 10 m over the
#     track's <ele> profile at the projected position of every fix -- not
#     the GPS altitude; part of the hike record, old records fall back to
#     the section on the track). (b) Turn alert: new turnalert.js finds
#     the marked changes of the track's main direction once per track
#     (chord over 30 m before/after every point > 45 deg = a junction
#     with staying power; zigzag paths cancel out); while on track a turn
#     point at most 5 m ahead or passed between two fixes vibrates once
#     (notif_normal), re-arms more than 40 m away; no sensor, no higher
#     GPS rate. (c) Length units feet / miles: the option is "ft / mi"
#     (was "yd / mi", unused); new units.js formats every length and
#     speed of the map, the statistics page and the summary (feet below
#     1000 ft / a mile, miles above; mph; zoom 150 ft / 1500 ft instead
#     of 50 m / 500 m). Pure formatting, no battery effect. New files
#     units.js, turnalert.js (qml module). No new texts.
#     Tests: logic 358 (+52), smoke 267 (+22).
# r2: three points from the wrist test of r1 (15.12.). (a) BUG: back arrow
#     and cog on the statistics page did nothing (only the edge swipe
#     worked): the new Flickable of the rows (anchors.fill) was declared
#     after the two IconButtons and lay on top of them -- it swallowed
#     every touch. Fix: z: 1 on both buttons; the smoke test got a
#     z-aware "covered buttons" check (verified by a negative run).
#     (b) Cog level with the back arrow: same centre line and equally far
#     from its edge (it sat 4.8 px higher in r1 because of its smaller
#     size); anchored via topMargin (verticalCenter landed 0.2 px off with
#     fractional heights). (c) Row order: elapsed time first, then walked
#     (as on the summary page); "to go" shows the WHOLE track until the
#     statistics start (Stats.remainingOrTotal), elapsed "--" until then.
#     Tests: logic 306 (+1), smoke 245 (+9).
# 1.8.0: statistics and summary extended, two cosmetic wishes.
#     Statistics page: "+ Hm up" / "+ Hm down" (ascent and descent still
#     ahead) and "Avg speed" (km walked / play time). The elevation figures
#     come from the <ele> values of the GPX points, which the parser now
#     reads (gpx.js: elevationProfile/elevationAt/elevationFrom; threshold
#     method with a 10 m threshold against GPS noise -- user's choice; up -
#     down is always the net height difference). Basis is the projected
#     track position like the other figures (trackAlong in main.qml, also
#     before the statistics start, restored with the hike); more than
#     2 km from the track (or without a position) the whole track counts
#     (user's rule). Computed only when the statistics page is opened, not
#     per fix. "--" for tracks without elevation data. The rows lie in a
#     Flickable now: seven rows do not fit a round display in one piece
#     (they scroll there); on the square Pike everything is visible.
#     Summary page: ascent/descent of the section covered on the track
#     (from the hike's start position to its end position; the GPX is read
#     again if the track is not loaded), average speed, average (weighted
#     by the readings per minute) and maximum heart rate and the calories
#     of the heart rate course (hr.js kcal: Keytel et al. 2005 without
#     VO2max, one minute per stored value, sex/age/weight from the
#     settings; never negative). Eight values on 240 px: the elevation and
#     the heart rate figures share a row each (StatsRow caption2/valueText2
#     = two caption/value pairs side by side), the rows are a little
#     smaller than on the statistics page.
#     Cosmetics: heart icon l(7.5) (was 6.5), heart rate value l(7) (was
#     6.5); the cog on the statistics page l(16) = 38 px instead of the
#     IconButton's 48 px.
#     Translations: 6 new IDs (ascent, descent, avg speed, avg HR, max HR,
#     calories) in all 9 catalogs. Tests: logic 305 (+34), smoke see below.
# r3: two wishes after the first wrist test of r2 (13.12. 16:51-17:03):
#     (a) the heart and the value a bit bigger (l(6.5) instead of
#     l(5.5)/l(6)). (b) The heart symbol RED ONLY WHILE THE SENSOR IS
#     MEASURING (continuous: the whole play phase; once a minute: only
#     during the windows), grey the rest of the time and in Pause. The row
#     is shown whenever the measurement is switched on now: in Pause with
#     the last value in grey (like the altitude); on leaving the page the
#     value is reset ("--" when the hike is continued).
#     The wrist test of r2 itself: heart rate fine (once a minute: a value
#     10 s after every window, 79-94 bpm; continuous: one stored value per
#     minute, 75-96 bpm; no QML errors, exit path not exercised yet).
#     "GPS no fix" in that test was reception, not the app: the receiver
#     saw 1-2 satellites at 18-27 dBHz for 12 minutes (indoors, at the
#     desk, on the wrist -- pulse 75-96 = at rest); the GPS code and all
#     GPS files are unchanged since 1.6.0, provider start identical to
#     the sessions with fixes (see STATUS).
# r2: two findings from the watch (13.12.2026, cross-compiled hrmcheck
#     harness, see STATUS 1.7.0) worked in. (a) DESTROYING a started
#     QHrmSensor crashes (destructor runs through, then SIGSEGV in
#     QObject::~QObject; active, stopped, stopped long ago -- always; a
#     never started sensor is fine, a never destroyed one exits 0). A QML
#     HrmSensor {} would be destroyed by the engine teardown at every app
#     exit after the measurement ran -- signal 11 and the root's
#     onDestruction (persistHike) lost. So the sensor is now created in
#     main.cpp (QHrmSensor, context property gpxHrSensor, deliberately
#     never deleted) and QML only binds `active` / reacts to its signals:
#     no QtSensors QML import any more (RDEPENDS qtsensors instead of
#     qtsensors-qmlplugins, find_package(Qt6 Sensors) instead of
#     ecm_find_qmlmodule). (b) The PPG sensor needs 13.4-16.3 s from a
#     cold start to its first usable value (bpm 0 at +0 s and +10 s,
#     then every ~2 s; warm: within 1 s) -- the once-a-minute window is
#     30 s now instead of 15 s, otherwise every minute would be skipped.
#     The sensor chain itself is fine: sensorfw.hrmsensor found, started
#     with error 0, 95-100 bpm with accuracy Low/Medium/High on the wrist.
# 1.7.0: heart rate measurement. HFmax = 208 - 0.7 x age from the age in
#         the settings (prefs.js, recalculated on save and at start).
#         Sensor: the watch's PPG sensor via QtSensors HrmSensor (as
#         asteroid-health and asteroid-skedaddle do), only while
#         navigating and only with "heart rate" switched on in the
#         settings; switching it off during a hike stops it at once,
#         Pause stops it like GPS. "kontinuierliche Messung": the sensor
#         runs in its own rhythm, every reading updates the display;
#         "ein Mal pro Minute": the sensor is switched on for a 30 s
#         window at the start of every wall-clock minute and the first
#         valid reading is taken (PPG off in between). Display on the
#         navigation page, bottom right above the distance: small red
#         heart (ios-heart) + beats per minute without unit; grey by
#         default, blue 58-68 % / green 69-78 % / yellow 79-88 % / red
#         from 89 % of HFmax, grey again without a current reading.
#         Record (new hr.js): one value per minute -- continuous: the
#         average of the minute just passed; once a minute: the
#         measurement -- carried in the hike record ("hr") and restored
#         with it (continue / app restart). Readings without value (not
#         worn) and artifacts above 250 bpm never count.
#         New: hr.js; QtSensors import (ecm_find_qmlmodule, DEPENDS
#         qtsensors, RDEPENDS qtsensors-qmlplugins/-plugins). No new
#         texts. Tests: 271 logic (+38: hr.js, HFmax/zones, hike record),
#         214 smoke (+40, stub QtSensors/HrmSensor). The smoke test caught
#         a real bug: the windows after the first one opened without
#         switching the sensor on.
# 1.6.0: settings menu (cog on the statistics page, one layer further
#         right): length units m/km | yd/mi; heart rate / calorie tracking
#         on/off (default off) with measurement rate (continuous | once a
#         minute, default once a minute), sex (m/w, default male), age
#         (default 40) and body weight + gear (default 75 kg) -- the last
#         four visible but disabled and dimmed until the tracking is on.
#         "Save" at the bottom is disabled until something differs; leaving
#         the page with unsaved changes asks "Save?" (ja/nein). Persisted
#         in the QSettings ("settings", JSON): survives app and watch
#         restart. New: prefs.js (pure), SettingsPage.qml; 14 new IDs in 9
#         catalogs. Uses the AsteroidOS controls OptionCycler,
#         LabeledSwitch, IntSelector, ListRow. The features consuming the
#         settings (units in the labels, heart rate) follow.
#         Tests: 233 logic, 174 smoke.
# 1.5.2: paused = no current fix. On Pause (outdoors, reception) only the
#         SAT label disappeared (it is hidden while paused anyway); the
#         position dot, the altitude and the distance stayed green because
#         the last fix kept counting as "reliable". fixReliable now needs
#         navigating: paused shows the same grey as a reception loss (dot,
#         altitude with its last value, distance), the position stays as the
#         map centre. Play after a pause keeps the old position grey until
#         the first new fix of the play phase (fixTimedOut = hasFix at
#         start), instead of turning green again with a fix from an hour ago.
#         Tests: 219 logic, 152 smoke.
# 1.5.1: three small wishes after the first wrist test of 1.5.0 ("works
#         great"): (a) the dimmed track list with a running hike gets a
#         forward chevron (ios-arrow-forward, top right, like the navigation
#         page) straight back to the track view; (b) the statistics page gets
#         a back chevron (ios-arrow-back, top left) so the swipe is not
#         needed; (c) the hike is named like the start screen shows the track
#         -- the FILE name without extension, not the <name> from the GPX
#         (hike.js begin -> track.fileName, nameOf -> always from the path).
#         Tests: 219 logic, 150 smoke.
# 1.5.0: "Fortsetzen" (resume): a hike starts with the first Play of a track
#         and ends only explicitly. Track list with a running hike: dimmed,
#         stop button in the centre -> "Wollen Sie die Wanderung nun beenden?"
#         (Ja/Nein modal); Nein -> back to the track view (paused); Ja ->
#         summary (track name, duration, km walked) with OK -> track list.
#         The record (track, name, start time, statistics incl. the running
#         play interval, last position, altitude) is persisted in QSettings
#         ("hike") every 5 min, on pause, display-off, leaving the page and at
#         shutdown (Component.onDestruction). App start with a record: "Wollen
#         Sie die Wanderung <name> fortsetzen?" -- Ja -> track view with all
#         data (paused, grey dot from the last position), Nein -> record
#         dropped. Another track while a hike runs asks to end it first.
#         New: hike.js (pure), TextButton, StopButton, QuestionOverlay,
#         SummaryPage; 6 new IDs in 9 catalogs (de en fr es it nl pt pl sv).
#         Replaces the 12-h statistics restore of 1.4.0. Tests: 218 logic,
#         147 smoke.
# 1.4.16: the "N" symbol (orbiting the position dot in course-up mode) is
#         gone on request after the third outdoor test ("very good"); the
#         heading beak on the dot stays, TrackCanvas.courseUp tells whether
#         the map is turned. Leaves the experimental status: new basis.
# 1.4.15: course-up tuning after the second outdoor test ("works, but could
#         be a bit more sensitive") + pause shows the map north-up. The
#         journal of 1.4.14 showed the receiver's SPEED figure as the brake:
#         it read 0.0 m/s for minutes while walking slowly and the course was
#         right every time (136, 88, 112 deg at 0.0 m/s) -- the 0.5 m/s gate
#         discarded it and the map pointed the wrong way for 2.5 minutes.
#         Now: no speed gate for the receiver's course (standing garbage is
#         still caught by the two-sample turn confirmation), smoothing 0.2 ->
#         0.3 per fix, turn threshold 60 -> 50 deg, confirmation 45 -> 50,
#         display step 2 -> 1 deg, course log every 3 s. Paused: course reset,
#         map north-up (journal: "course none -> map north-up (paused)");
#         resume = new start (north-up until the first course).
# 1.4.14: course-up fix after the first outdoor test (13.12.): the map never
#         turned on a 10 m terrace walk. Two findings in the journal:
#         (a) the receiver's course DOES reach the app (`receiver course =
#         100 deg` on nearly every position line): the Qt geoclue plugin
#         subscribes to the provider's Position/Velocity interfaces directly,
#         the master client (no Velocity) is bypassed -- 1.4.13's "never
#         arrives" was wrong. It is now the primary source: used while
#         moving (speed >= 0.5 m/s), smoothed 0.2 per fix, deviations > 60
#         deg only after the next fix confirms them (then taken as is).
#         The position fallback (way covered) stays for receivers without a
#         course, threshold 10 -> 8 m (the walk stayed 0.1 m under it).
#         (b) `course none -> map north-up` was logged on EVERY fix (NaN
#         assigned to NaN counts as a change for QML, 2 lines/s): NaN-aware
#         assignment (heading.js differs), course line only on a real change
#         and at most every 5 s. Position log shows the receiver course with
#         speed. Also: a border swipe can finish more than once (layers =
#         2/3/4 in 150 ms) -- the statistics page is only pushed from the
#         navigation page.
# 1.4.13: EXPERIMENT course-up map. While navigating and a course over
#         ground is known, the map is turned so that the direction of
#         travel points up; a small "N" orbits the own-position dot towards
#         north and the dot gets a heading beak. The course comes from the
#         GPS positions (new src/qml/heading.js: >= 10 m displacement from
#         an anchor (2.5 x accuracy, max 30 m), not below 0.5 m/s, smoothed
#         0.5, deviations > 60 deg only after the next segment confirms
#         them, fixes without evidence only re-anchor, shown value changes
#         in steps of >= 2 deg) -- the receiver's RMC course does not reach
#         the app: the geoclue 0.12 master client implements no Velocity
#         interface ("TODO: implement velocity"), position.directionValid
#         is never true. TrackCanvas.metrics() does the rotation (lat/lon
#         box of the view = circumscribing box of the turned rectangle for
#         the culling). North-up before the first course and after a new
#         track selection. No toggle (experiment).
# 1.4.12: EXPERIMENT keep-alive = launcher patch only. The gpxhike-keeper
#         helper (binary, systemd user unit, resume flag, socket
#         connection, MCE display tracking in the app) is gone. The app
#         stays resident across display-off solely through the compositor
#         patch of asteroid-launcher r2 (0001-compositor-do-not-close-
#         gesture-overriding-apps.patch, snapshot in yocto/appends/
#         asteroid-launcher): windows with overridesSystemGestures set are
#         not closed 5 s after display-off. Single instance guard and the
#         flag sync stay. Without the patched launcher the app is closed
#         like every other app at display-off (stats record is restored on
#         re-selecting the track, GPS has to be started again).
# 1.4.11: localization: English fallback catalog + locale catalog installed
#         again after it (raw IDs like "id-stat-walked" were shown on watches
#         without a catalog, en_GB included); catalogs de, en, fr, es, it,
#         nl, pt, pl, sv.
# 1.4.10: accuracy label follows the fix timeout like the SAT label: without
#         a current fix with evidence it is "--" in grey (indoors the receiver
#         stops delivering and the last green value used to stick).
# 1.4.9: horizontal accuracy of the fix ("± 12 m") below the SAT label: green
#        with a fix that has evidence, grey for the last trusted value, "--"
#        if there never was one; a fake fix's claimed figure is not shown.
# 1.4.8: evidence of a real fix needs a living satellite picture: indoors the
#        MTK engine kept "fixing" for two hours with 2-4 m claimed accuracy
#        (position wandering 20-60 m, twelve false off-track alarms) while the
#        satellite list stood still (1/12 unchanged). Now: accuracy <= 50 m AND
#        >= 4 satellites with signal >= 20 AND satellite info fresh AND the
#        picture changed within the last minute (fixevidence.js). SAT label
#        shows "with signal / in view" instead of the unusable "in use".
# 1.4.7: single instance guard: "invoker --single-instance" is a no-op on
#        AsteroidOS, so a keeper relaunch plus a tap on the icon ran two app
#        processes (12.12.2026). A new instance now asks the running one to
#        quit and waits for it (flock + local socket, 3 s then SIGTERM); the
#        keeper does not relaunch while an instance is alive. Needs
#        geoclue-provider-hybris-hal r9 (the provider exited only as a
#        zombie after a stop; all later positioning requests timed out).
# 1.4.6: track legs are clipped at the view edge (Liang-Barsky) -- long legs
#        of sparse tracks, or any leg when zoomed in, used to vanish as soon
#        as their far end was off screen; start (open ring with a dot) and
#        finish (chequered flag) of the track are marked; small mountain
#        icon in front of the altitude (map and statistics page).
# 1.4.5: 2 Hz position updates with the display on (the receiver, provider
#        and Qt plugin deliver 2 Hz anyway -- 1 Hz was only an app throttle;
#        stale rule now accepts the second fix of a second when the position
#        changed); direction arrow moves ahead along the track when it would
#        touch the own-position dot (gpx.js pointAhead/pointTriangleDist).
# 1.4.4: altitude finally shows: the app asked coordinate.altitudeValid, which
#        the QML coordinate value type does not have (silently undefined), so
#        every 3D fix was logged as "no altitude" although the HAL delivered
#        it (provider log `Set location ... 362.3`). Now isFinite(altitude);
#        the display subtracts the geoid separation (47.8 m) because the MTK
#        HAL reports the ellipsoidal height (MSL + geoid). Host smoke test
#        stubs now mirror Qt (no altitudeValid on the coordinate).
# 1.4.3: satellite source runs continuously while navigating (no start/stop per
#        display toggle: the geoclue plugin emits empty lists on each restart
#        and died with AccessError after a few cycles = "SAT 0/0 / frozen");
#        GPS interval drops to 10 s only after 30 s of display-off (no GNSS
#        engine reconfiguration on every wrist movement); off-track alarm only
#        with evidence: fix needs a horizontal accuracy <= 50 m, alert only if
#        distance - accuracy > 15 m, reminder only with a fix < 60 s old;
#        stale fixes always rejected (timestamp monotonic + 2 min age).
# 1.4.2: keeper only on demand: the gpxhike-keeper user service is no longer
#        enabled at boot; the app starts it when navigation starts and holds
#        a socket connection ("app alive"); the keeper relaunches the app on
#        wake only if lipstick closed it while the display was off, and exits
#        by itself when the app ends (user close) or nothing connects. Fixes
#        the app reappearing (with a CSD window frame) from a stale resume
#        flag on every wake (GpxFileList: setResumeFlag starts the keeper,
#        shutdown() drops the flag on user close).
# 1.4.1: track fully visible after (re)selection (zoom toggle per session), forward
#        arrow next to the clock opens the stats page, stats start = earliest track
#        position within 10 m (round tours), continuity for close positions, to-go
#        capped at total - startAlong.
# 1.4.0: stats page (swipe left): time, altitude, km walked/to go, play time,
#        projected time left (stats.js, persisted for the keeper relaunch);
#        position dot green/yellow/red/grey; altitude green/grey (last value
#        kept); zoom toggle 500 m <-> 50 m, auto zoom min. 50 m; status block
#        in the top right corner with larger font; dark flat mesh background,
#        mesh frozen on the navigation page; GpxFileList: settingValue/setSetting.
# 1.3.0: off-track vibration alarm (r2/r3: defensive PositionSource
#        recreation after a fatal start error, max. 3 tries) (ngfd via Nemo.Ngf: arms after being on
#        track, alerts > 15 m, reminder after 2 min, checks every 10 s);
#        GPS 10 s with the display off; no repaint/animation while the
#        display is off; satellite source and battery polling only with the
#        display on; canvas culls off-screen track parts; larger status
#        fonts, right column follows the round bezel.
# 1.2.0: arrowhead on the nearest track point pointing along the track
#        (next GPX point); battery: adaptive GPS rate (1 s display on,
#        5 s off via MceDisplay), satellite updates 5 s, throttled logging,
#        canvas zoom repaints coalesced to 10/s (r2).
# 1.1.4: battery percent from kernel power_supply (MCE D-Bus method is denied
#        for the user session; MceBatteryLevel only as a change trigger).
PR = "r1"

# The recipe lives in the workspace layer and builds directly from the
# local source directory (same style as devtool modify).
SRC_URI = ""
inherit qt6-cmake externalsrc
EXTERNALSRC = "/home/heino/asteroidos/apps/asteroid-gpxhike"
EXTERNALSRC_BUILD = "${WORKDIR}/build"

# Same base dependencies as asteroid-app.inc (qmake-free, self-contained
# here because this recipe does not sit next to asteroid-app.inc).
DEPENDS += "qml-asteroid asteroid-generate-desktop-native qttools-native qtdeclarative-native qtpositioning qtsensors mce-qt6 libngf-qt"

FILES:${PN} += "/usr/share/translations/ ${libdir}/${PN}.so"

# Runtime: the Qt6 nightly image for pike does NOT ship the GPS stack,
# so pull the whole geoclue chain in (geoclue itself drags in the
# hybris HAL provider via meta-pike's bbappend on MACHINE=pike).
# Heart rate (1.7.0): QtSensors (library, linked since r2) and its sensorfw
# backend (qtsensors-plugins: libqtsensors_sensorfw.so, hrm included) with
# the sensorfw daemon -- all already in the image (mlite/ngfd pull sensorfw
# in). The QML plugin qtsensors-qmlplugins is not needed any more since r2
# (the sensor is created in C++, see the comment above).
RDEPENDS:${PN} += " \
    asteroid-icons-ion \
    asteroid-machine-config \
    mce-qt6 \
    libngf-qt \
    qtpositioning \
    qtpositioning-qmlplugins \
    qtpositioning-geoclue \
    geoclue \
    qtsensors \
    qtsensors-plugins \
    sensorfw \
"

# Cleanup of the keep-alive helper that <= 1.4.11 shipped (removed in
# 1.4.12): opkg deletes the binary and the unit file with the old package
# ("Removing obsolete file"), a keeper process started by the old app
# version may still run, and a resume flag may be left behind. Disable and
# stop the unit (no-op once the file is gone), reload, drop the flag.
# <= 1.4.1 enabled the keeper at boot (package symlink, on the watch
# additionally via "systemctl --user enable" in ~/.config/systemd/user).
# systemctl --user only works as the session user (root gets "Operation not
# permitted", no machined for -M), hence su. Failures must never block the
# installation (|| true, see STATUS.md).
pkg_postinst:${PN}() {
    for d in /run/user/*; do
        [ -d "$d" ] || continue
        rm -f "$d/asteroid-gpxhike.resume"
        [ -x /usr/bin/systemctl ] && command -v su >/dev/null 2>&1 || continue
        u=$(id -nu "${d##*/}" 2>/dev/null) || continue
        cmd="export XDG_RUNTIME_DIR=$d DBUS_SESSION_BUS_ADDRESS=unix:path=$d/bus"
        cmd="$cmd; /usr/bin/systemctl --user disable asteroid-gpxhike-keeper"
        cmd="$cmd; /usr/bin/systemctl --user stop asteroid-gpxhike-keeper"
        cmd="$cmd; /usr/bin/systemctl --user daemon-reload"
        su "$u" -c "$cmd" || true
    done
}
