SUMMARY = "GPX track navigation app for AsteroidOS"
DESCRIPTION = "Follow a preloaded GPX track while hiking: shows the track \
relative to the current GPS position with automatic scaling and the \
distance to the nearest point on the track."
LICENSE = "GPL-3.0-only"
LIC_FILES_CHKSUM = "file://LICENSE;md5=84dcc94da3adb52b53ae4fa38fe49e5d"

PV = "1.6.0"
PE = "1"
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
DEPENDS += "qml-asteroid asteroid-generate-desktop-native qttools-native qtdeclarative-native qtpositioning mce-qt6 libngf-qt"

FILES:${PN} += "/usr/share/translations/ ${libdir}/${PN}.so"

# Runtime: the Qt6 nightly image for pike does NOT ship the GPS stack,
# so pull the whole geoclue chain in (geoclue itself drags in the
# hybris HAL provider via meta-pike's bbappend on MACHINE=pike).
RDEPENDS:${PN} += " \
    asteroid-icons-ion \
    asteroid-machine-config \
    mce-qt6 \
    libngf-qt \
    qtpositioning \
    qtpositioning-qmlplugins \
    qtpositioning-geoclue \
    geoclue \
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
