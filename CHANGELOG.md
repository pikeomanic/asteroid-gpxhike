# Changelog

All versions are built with the AsteroidOS Qt 6 toolchain for the Polar M600
("pike"). `r<n>` is the package revision of the same version. Logic tests =
`tests/gpxtest.qml`, UI smoke test = `tests/host/run.sh` (see README).

## 1.6.0 (13.12.2026) — settings menu

* **Cog on the statistics page** (top right) opens a settings page one
  layer further right, in the usual AsteroidOS list style (scrollable
  rows: `OptionCycler`, `LabeledSwitch`, `IntSelector`, `ListRow`): back
  arrow top left, title "Einstellungen", then
  * **Length units** "m / km" / "yd / mi",
  * **Heart rate / calorie tracking** on/off (default off),
  * **Measurement**: "kontinuierliche Messung" / "ein Mal pro Minute"
    (default once a minute),
  * **Sex** male/female (default male), **Age** 10–100 (default 40),
    **Body weight + gear** 20–200 kg (default 75).
  The last four stay visible but disabled and dimmed until the tracking is
  switched on; switching it off disables them again.
* **Save** at the bottom: disabled (dimmed) until the draft differs from the
  saved settings, disabled again after saving. Leaving the page with unsaved
  changes (back arrow or the LayerStack's back swipe -- the stack pops a
  page itself, so the question lives at app level) asks "Änderungen
  speichern?" over the statistics page: Ja saves, Nein drops the draft.
* **Persistence**: one JSON string in the QSettings (key `settings`), read
  at start; garbage takes the defaults, numbers are clamped (new pure
  `prefs.js`, unit tested).
* Translations: 14 new IDs in all 9 catalogs (de en fr es it nl pt pl sv).
* The settings do not take effect yet -- units in the labels and the heart
  rate measurement are the next steps (towards version 2).
* Tests: 233 logic (+14 prefs.js), 174 smoke (+22: open, defaults, disabled
  rows, draft reporting, save, leave question, Nein, reopen, restart
  simulation; new stubs ListRow/OptionCycler/IntSelector/LabeledSwitch/Switch).
  Two real bugs were caught by the smoke test: the draft was only reported
  on the clean→dirty transition (the first dirty snapshot would have been
  saved), and the property initial values fired the change handlers during
  construction (the defaults were reported as a draft and reloaded).
* Needs `qtpositioning-geoclue` r2 and `asteroid-launcher` r2 as 1.5.2.

## Release 1.5.2 — frozen as `v1.5.2` (13.12.2026)

* Tag `v1.5.2` (commit `85f8e9a`), release folder
* `~/asteroidos/releases/asteroid-gpxhike-1.5.2/` (+ copy under
  `C:\Users\Heino\gpxhike-release-1.5.2\`): `dist/` (app 1.5.2-r1, provider
  r9, Qt geoclue plugin r2 + chain, install scripts, watch package lists),
  `launcher/` (asteroid-launcher r2, the keep-alive prerequisite),
  `SHA256SUMS`, `BINARIES.md5` (four binaries on the watch incl. the
  launcher), `source/asteroid-gpxhike-1.5.2.tar.gz`, `RESTORE.md`,
  `restore.sh` (downgrade via `opkg --force-downgrade`).
* Confirmed outdoors by the user ("funktioniert hervorragend"); tests
  219 logic, 152 smoke.

## 1.5.2 (13.12.2026) — paused means no current fix; qtpositioning-geoclue r2

* **Outdoor test of 1.5.1 with the patched plugin (11:42–11:55): everything
  works** — several pause/play and list/chevron rounds, satellite data
  throughout (313 lines), 0× "satellite info is stale". The keep-alive
  held across the display-off phases too.
* **Pause = no current fix.** Outdoors, Pause only let the SAT label
  disappear (it is hidden while paused anyway); position dot, altitude and
  distance stayed green because the last fix kept counting as "reliable".
  `fixReliable` now needs `navigating`: paused shows the same grey as a
  reception loss (dot, altitude with its last value, distance), the
  position stays as the map centre. **Play after a pause keeps the old
  position grey until the first new fix** of the play phase
  (`fixTimedOut = hasFix` at start) instead of turning green again with a
  fix from an hour ago; the "fix back after N s" log only with a known
  last fix time.
* **qtpositioning-geoclue r2:** `stopUpdates()` drops the broadcast match
  at once. With r1 it was left to the deferred cleanup (request timer, which
  every incoming update restarts), so the source kept delivering for up to
  30 s after a stop while the provider was still relaying the shutting-down
  chip — harmless, but needless wake-ups. Verified with the harness: after
  stop immediately silent, after start 2 Hz again.
* Tests: 219 logic, 152 smoke (+2: paused → dot/altitude/distance grey,
  stats page altitude grey while paused; Play → old position grey until the
  first fix). Installed on watch 1 (app 1.5.2-r1, plugin 1.0-r2); the main
  dist holds both (verify.sh OK).

## 1.5.1a (13.12.2026) — satellite source fixed at the root: qtpositioning-geoclue r1

* **Outdoor test of 1.5.1:** map → list (stop symbol) → chevron → map
  (paused) → Play: full function for ~30 s, then SAT grey and "no function".
* **Journal:** on every Play after a stop the satellite source delivered ~1 s
  and went silent (11:15:37 → gap 11:15:42 → "satellite info is stale" at
  11:15:50; again 11:16:41 → 11:16:55) while positions kept coming (2–5 m).
  The first Play of a session was always fine.
* **Cause in the stock plugin** (`qgeosatelliteinfosource_geocluemaster.cpp`):
  with no valid provider yet (no fix) it subscribes to the `SatelliteChanged`
  **broadcast** (any sender) — reliable. Once the master reports a valid
  provider it disconnects that and subscribes **provider-specific** — and a
  restart into that mode dies after ~1 s. Indoors (no fix) the bug cannot
  happen, which is why the earlier wrist tests never showed it; the new
  pause/list round-trips of the hike trigger it on every resume.
* **Fix:** bbappend for `qtpositioning-geoclue` (workspace layer, snapshot in
  `yocto/appends/qtpositioning-geoclue/`): `positionProviderChanged()` always
  uses the broadcast match (one GNSS provider, nothing to filter), and a real
  stop drops it (`cleanupSatelliteSource`). Package r1, IPK in the dist
  (replaces r0), installed on watch 1 (13.12. 11:31).
* **Verified on the watch** with a cross-compiled test program
  (`/tmp/sattest`: position + satellite source, start → 10 s → stop → 5 s →
  start → 45 s): with r1 the satellite updates keep flowing at 2 Hz across
  the restart (83 updates, no gap). With r0 the same test passes **indoors**
  (broadcast mode throughout) — the outdoor case is covered by the code
  change (the specific mode no longer exists); the wrist proof is the next
  pause/resume outdoors.
* App unchanged (1.5.1). No app rebuild needed.

## 1.5.1 (13.12.2026) — chevrons on the list and the statistics page, hike name = file name

* After the first wrist test of 1.5.0 ("works great"):
  * **Track list with a running hike: forward chevron** (`ios-arrow-forward`,
    top right, margins like the navigation page's top row) straight back to
    the track view of the hike (paused; `SelectPage.openRequested` →
    `main.reopenHike()`, also used by "Nein" on the end question). Hidden
    while the question is up.
  * **Statistics page: back chevron** (`ios-arrow-back`, top left) back to
    the navigation page without the swipe.
  * **The hike is named like the start screen**: the file name without
    extension (`hike.js begin` → `track.fileName`; `nameOf` always derives it
    from the path, so records of 1.5.0 with the GPX `<name>` show the right
    name too).
* Tests: 219 logic, 150 smoke (+3: chevron on the list, back chevron on the
  statistics page, name from the file). Installed on watch 1 (13.12. 11:07),
  headless load test clean; the main dist holds 1.5.1 (verify.sh OK).

## 1.5.0 (13.12.2026) — the hike: end it explicitly, continue it after closing the app

* **A hike starts with the first Play of a track and ends only explicitly.**
  The track and everything collected in it (statistics, last position; later
  e.g. heart rate) are held until then -- across closing the app, lipstick
  killing it or a reboot.
* **Ending:** back from the map to the track list the hike goes on: the
  list is dimmed with a **stop button** in the centre (track name below).
  Tap -> "Wollen Sie die Wanderung nun beenden?" (modal, Ja/Nein; new
  `QuestionOverlay.qml`, `StopButton.qml`, `TextButton.qml`). **Nein** ->
  back to the map (paused). **Ja** -> summary "Wanderung beendet" (new
  `SummaryPage.qml`): track name, duration, kilometres walked, **OK** ->
  track list for the next track. Tapping the hike's own track re-opens it;
  another track asks to end the hike first.
* **Continuing:** an app start with an unfinished hike (record in the
  QSettings, key `hike`) asks "Wollen Sie die Wanderung {name} fortsetzen?".
  **Ja** -> map with all data (statistics, last position as a grey dot,
  altitude, "Paused"; Play starts GPS). **Nein** -> record dropped. Missing
  GPX file -> record dropped with the load error.
* **Record** (new pure `hike.js`): track path/name, start time, statistics
  as a snapshot incl. the running play interval (`Stats.snapshot`), last
  position, altitude. Saved every 5 min, on pause, display-off, leaving the
  page and at shutdown (`Component.onDestruction`). Replaces the 12-h
  statistics restore of 1.4.0. `Stats.restore` is now null-safe (JSON turns
  NaN into null, and `isFinite(null)` is true -- pitfall).
* Translations: 6 new IDs (`id-end-hike-question`, `id-resume-hike-question`
  with %1, `id-yes`, `id-no`, `id-ok`, `id-hike-summary`) in all 9 catalogs.
* Tests: 218 logic (+16 hike.js/snapshot/restore), 147 smoke (+14: the stub
  LayerStack now instantiates the first page; the whole hike is driven
  through: stop button, question, Nein/Ja, summary, OK, start question,
  other track, missing file). Installed on watch 1 (13.12. 10:40); the app
  IPK in the main dist is now 1.5.0 (verify.sh OK).

## 1.4.16 (13.12.2026) — the "N" symbol is gone: new basis

* Third outdoor test of 1.4.15: **very good.** The "N" orbiting the
  own-position dot bothered → removed (`TrackCanvas.northMarker`, the
  heading beak on the dot stays). `TrackCanvas.courseUp` (readonly) tells
  whether the map is turned.
* This version leaves the experimental status: **basis for the next steps**
  (resume function = 1.5.0). Tests: 202 logic, 133 smoke.

## 1.4.15 (13.12.2026) — course-up tuning ("works, a bit more sensitive please") + pause = north-up

* Second outdoor test of 1.4.14: **it works.** The journal showed the brake
  for slow walking: the receiver's **speed** figure reads 0.0 m/s for minutes
  while walking slowly (136, 88, 112 deg at 0.0 m/s) and the course was right
  every time -- the 0.5 m/s gate discarded it and the map pointed the wrong
  way for 2.5 minutes.
* **No speed gate** for the receiver's course any more (standing garbage is
  still caught by the two-sample turn confirmation); smoothing 0.2 → **0.3**
  per fix, turn threshold 60 → **50°**, confirmation 45 → **50°**, display
  step 2 → **1°**, course log every 3 s.
* **Pause shows the map north-up** (course reset; journal `course none ->
  map north-up (paused)`); resume starts north-up until the first course.
* Tests: 202 logic, 133 smoke. Installed on watch 1 (13.12. 09:40).

## 1.4.14 (13.12.2026) — course-up fix after the first outdoor test

* **First outdoor test of 1.4.13 (10 m across a terrace, back and forth):
  the map never turned.** Two findings in the journal:
  * The receiver's course **does** reach the app (`receiver course = 100 deg`
    on nearly every position line): the Qt geoclue plugin subscribes to the
    provider's Position/Velocity interfaces directly (service/path from the
    master's `positionProviderChanged`); the master client's missing Velocity
    is irrelevant. 1.4.13's claim ("never arrives") was wrong. The receiver
    course is now the **primary source**: used while moving (speed ≥ 0.5 m/s),
    smoothed 0.2 per fix, deviations > 60° only after the next fix confirms
    them (then taken as is -- blending would be ambiguous at ~180°).
  * The position fallback stayed under its threshold: the 10 s position
    samples of the walk lie at most ~10 m from the anchor (the user estimates
    "about 10 m"), 10 m were needed. Threshold now 8 m (2.5 × accuracy, max
    30 m) -- only relevant for receivers without a course.
  * `course none -> map north-up` was logged on **every** fix (NaN assigned
    to NaN counts as a change for QML, 2 lines/s): NaN-aware assignment
    (`heading.js differs`), the course line only on a real change and at
    most every 5 s; the position log shows `receiver course = N deg at X m/s`.
* A border swipe can finish more than once (journal: `layers = 2/3/4` within
  150 ms, the statistics page had to be swiped away three times): the page
  is only pushed while the navigation page is on top.
* Tests: 200 logic (+12 receiver path, NaN-aware differs), 131 smoke (+7).
  Installed on watch 1 (13.12. 08:52).

## 1.4.13 (13.12.2026) — EXPERIMENT: course-up map (direction of travel up)

* **The map turns with the direction of travel** while navigating, once a
  course over ground is known: `TrackCanvas.rotationDeg` (course, degrees
  clockwise from north) rotates the picture in `metrics()` (lat/lon box of
  the view = circumscribing box of the turned rectangle, so the culling
  stays correct), a small "N" orbits the own-position dot towards north and
  the dot gets a heading beak. North-up before the first course and after a
  new track selection; no toggle (experiment).
* **Course from the GPS positions** (new `src/qml/heading.js`, pure and unit
  tested): the receiver's RMC course never reaches the app — the geoclue
  0.12 master client implements no Velocity interface ("TODO: implement
  velocity"), so `position.directionValid` is never true (the position log
  now shows `no receiver course` / `receiver course = N deg`). Rules: at
  least 10 m of displacement from an anchor (2.5 x accuracy, max 30 m),
  not below 0.5 m/s (standing/drift), new bearings within 60 deg smoothed
  (0.5), larger deviations only after the next segment confirms them
  (one outlier never turns the map), fixes without evidence only re-anchor,
  shown course changes in steps of >= 2 deg. Lag: ~7 s after the start,
  ~15 s after a sharp turn.
* Tests: 188 logic (+27 heading), 124 smoke (+14: canvas rotation, turned
  lat/lon box and culling, direction arrow and N marker in the turned map,
  app-level course 180 after a 1 km jump, reset on a new track).

## 1.4.12 (13.12.2026) — EXPERIMENT: keep-alive = launcher patch only

* **The `gpxhike-keeper` helper is gone** (binary, systemd user unit, resume
  flag, local socket connection, MCE display tracking in the app). The app
  stays resident across display-off solely through the lipstick compositor
  patch of `asteroid-launcher` r2 (windows with `overridesSystemGestures`
  are not closed 5 s after display-off; patch snapshotted in
  `yocto/appends/asteroid-launcher/`). Field proof in the journal:
  `gpxhike: back from display-off with the track loaded - app stayed resident`.
* Single instance guard and the flag sync (`syncOverrides`) stay. Without
  the patched launcher the app is closed like any other app at display-off;
  the hike statistics are restored on re-selecting the track, GPS has to be
  started again. The app now always starts at the track list (no resume
  into navigation).
* Package: no `/usr/libexec/gpxhike-keeper`, no unit file; postinst stops a
  keeper of the previous installation and drops stale resume flags. App
  no longer links Qt6::DBus. 161 logic, 110 smoke.

## 1.4.11 (12.12.2026) — after the frozen release 1.4.10

* **Localization fixed and extended.** ID-based strings showed the raw ID
  (`id-stat-walked`) on every watch whose language has no catalog — including
  `en_GB` (the state of watch 1 until 1.4.10; the journal said
  `Failed to load "en_GB" translations`). `main.cpp` now installs an English
  fallback catalog and then the locale catalog again (translators are
  searched in reverse installation order): locale wins, English fills the
  rest, never raw IDs. Catalogs: de, en, fr, es, it, nl, pt, pl, sv (fr–sv
  first, unreviewed translations). Startup log:
  `gpxhike: translations: locale <lang> loaded|none - English fallback …`.

## 1.4.10 — release, frozen as `v1.4.10` (12.12.2026)

* Accuracy label follows the fix timeout like the SAT label: without a
  current fix that has evidence it is "--" in grey (indoors the receiver
  stops delivering and the last green value used to stick).
* Tests: 161 logic, 108 smoke. GPS provider `geoclue-provider-hybris-hal` r9
  belongs to this release (see 1.4.7).

## 1.4.9 (12.12.2026)

* Horizontal accuracy of the fix, "± N m", below the SAT label: green with a
  fix that has evidence, otherwise "--". A fake fix's claimed figure is not
  shown. 161 logic, 106 smoke.

## 1.4.8 (12.12.2026)

* **Evidence of a real fix needs a living satellite picture** (new
  `src/qml/fixevidence.js`): accuracy ≤ 50 m AND at least four satellites with
  signal ≥ 20 AND satellite information not older than the fix timeout AND a
  picture that changed within the last minute. Indoors the MTK engine kept
  "fixing" for two hours with 1–8 m claimed while the position wandered
  20–60 m and the satellite list stood still (twelve false alarms).
* SAT label shows "with signal / in view" instead of the unusable "in use".
* "Nothing changed" shortcut also compares the evidence state (same
  coordinate, different reliability used to keep the old colour).
  161 logic, 100 smoke.

## 1.4.7 (12.12.2026)

* **Single instance guard** (`src/singleinstance.{h,cpp}`, `instancepaths.h`):
  the running instance holds an flock and listens on a local socket; a second
  instance asks it to quit and waits (3 s, then SIGTERM) before its own window
  exists. The keeper does not relaunch while an instance is alive.
* Needs **`geoclue-provider-hybris-hal` r9**: after every positioning stop
  with a fix before, the provider stayed as a zombie (the MTK HAL stop blocks
  the main thread) and every later GPS start timed out ("no reception",
  25 s freezes of the app). r9: stop on a helper thread, process exit after
  the stop, main loop watchdog. 139 logic, 94 smoke.

## 1.4.6 (12.12.2026)

* Track legs are clipped at the view edge (Liang–Barsky): long legs of sparse
  tracks, or any track when zoomed in, used to vanish as soon as their far end
  was off screen.
* Start (open ring with a dot) and finish (chequered flag) of the track are
  marked; small mountain icon in front of the altitude (map and statistics
  page, new `MountainIcon.qml`). 139 logic, 94 smoke.

## 1.4.5 (12.12.2026)

* 2 Hz position updates with the display on (the receiver delivers 2 Hz
  anyway; 1 Hz was an app-side throttle). Stale rule accepts the second fix
  of a second when the position changed.
* Direction arrow moves ahead along the track when it would touch the
  own-position dot (`pointAhead`, `pointTriangleDist`). 126 logic, 87 smoke.

## 1.4.4 (12.12.2026)

* **Altitude finally shows.** The app asked `coordinate.altitudeValid`, which
  the QML `coordinate` value type does not have (silently `undefined`), so
  every 3D fix was logged as "no altitude" although the HAL delivered it. Now
  `isFinite(coordinate.altitude)`. Display is mean sea level: the MTK HAL
  reports the ellipsoidal height (MSL + geoid separation, 47.8 m here), the
  app subtracts `geoidSepM`. Smoke test stubs now mirror Qt. 108 logic,
  84 smoke.

## 1.4.3 and earlier

See `git log` and `STATUS.md` (detailed session notes in German).

## GPS stack shipped alongside (`~/asteroidos/gpxhike-dist`)

`geoclue-provider-hybris-hal` +git0+6d13f89535-r9 (patches 0001–0005, see
`yocto/appends/geoclue-provider-hybris-hal/`), `geoclue` 0.12.99,
`qtpositioning` 6.11.3 with the geoclue plugin 1.0, plus their runtime
dependencies. `install.sh` installs the whole set over adb, `verify.sh`
checks the dependency closure.
