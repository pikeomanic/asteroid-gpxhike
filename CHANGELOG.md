# Changelog

All versions are built with the AsteroidOS Qt 6 toolchain for the Polar M600
("pike"). `r<n>` is the package revision of the same version. Logic tests =
`tests/gpxtest.qml`, UI smoke test = `tests/host/run.sh` (see README).

## 2.3.0 (25.12.2026) — finish flag with the distance to the goal, fix timestamps from the HAL's clock

* **Finish flag** (user's wish): when no turn lies ahead of the position
  any more -- past the last turn, or a track without turns -- the next-turn
  row of the map page shows a **small flag** (pole with a triangular pennant,
  `TurnIcon.qml` kind `finish` = `turnalert.js FINISH`) **with the distance
  to the goal** (`turnalert.js goalAhead`: the end of the track in the
  direction of travel, `trackLength - along`), formatted like the turn
  distance (whole metres to 100 m, 10 m steps, \"1.2 km\"; imperial ft/mi)
  down to \"0 m\" at the goal. The row is thus visible during the whole
  navigation while on track with a fix; off the track (> 10 m), without
  reception, without evidence and in Pause nothing is shown as before.
  Walking back, the flag counts down to the start (the goal in that
  direction).
* **Reverse mode needs no extra code** (checked on request): `gpx.js
  reverseTrack` turns the track around when it is loaded, so `along`, the
  turn points, their side, the distances and the goal all belong to the
  direction the hiker walks. Now also tested: the logic test reverses a
  track (the turn that was \"left\" at 120 m lies ahead at total - 120 m as
  \"right\", goal = total - along), the smoke test loads the test track with
  the reverse switch and walks it (junction 36 m ahead as a turn to the
  **right** -- in track order it was left; past the last turn the flag with
  the distance to the old start, \"0 m\" at the goal).
* **Fix timestamps from the HAL's clock** (from the GPS analysis): the HAL
  stamps a fix with `mktime()` on the NMEA's UTC fields in the provider's
  zone -- on the M600 every fix of a session carried a timestamp **1 h (2 h
  in summer) ahead of the system clock** (journal `age = -3608 s`), west of
  UTC it would be hours behind. Such fixes are fresh all the same. Two
  layers:
  * **App**: the stale fix rule moved into the new pure `fixstamp.js`
    (`reason` -> \"\" / \"old\" / \"older\" / \"repeat\"); `main.qml` keeps
    the last accepted fix as `lastFix { ts, lat, lon, foreign }`. A fix
    whose timestamp agrees with the system clock is taken even when its
    stamp is \"older\" than the last accepted one, if that one was stamped
    ahead of the system clock (`foreign`) -- the stamps changed their clock;
    until 2.2.0 every fix had then been dropped for up to an hour. Journal
    once per change: `fix timestamps ahead of the system clock by N s (HAL
    clock) -- accepted` / `... in step with the system clock again (were N
    s ahead)`. Old (> 2 min), out-of-order (same clock) and verbatim
    repeats are dropped as before; the log now names the reason.
  * **Provider** (`geoclue-provider-hybris-hal` **r10**, patch `0006-
    implausible-fix-timestamps-take-system-clock`): `setLocation()`
    replaces a timestamp further than 60 s from the system clock by the
    system clock (plausible ones stay = the real time of measurement); the
    GPS week rollover workaround runs before, unchanged. With r10 the
    stamps agree with `Date.now()` for every consumer; the app's rule is
    the safety net for devices with the stock provider.
* No new texts, i18n unchanged (52). New file `fixstamp.js` (CMake qml
  module). Recipe PV 2.3.0 / PR r1.
* Logic tests **426/426 (+12)**: `FINISH`, `goalAhead` forwards / backwards
  / at the end and beyond / NaN, the reversed track (turn positions and
  side mirrored, goal), `fixstamp.js` (foreign, first fix also 1 h ahead,
  old, older, repeat, new position in the same second, the clock change in
  both directions). Smoke **421/421 (+20)**: the flag as a symbol (`isFlag`,
  branch 0, 20 x 16 px), the page's mapping of `finish` + \"2.5 km\", past
  the last turn of the test track the flag with the distance to the goal,
  the walk on the reversed track (right turn 21/16/12 m, flag 22 m, 0 m at
  the goal), a fix 1 h ahead of the system clock taken and marked foreign,
  the stamps back on the system clock taken (re-anchored), a verbatim
  repeat and an older stamp still dropped. The stub now delivers
  whole-second timestamps like the real plugin (`fromSecsSinceEpoch`) --
  until now the \"repeat\" case could only match by chance.

## 2.2.0 (25.12.2026) — turn alert 12 m ahead, next-turn display (user's wish)

* **The turn alert comes earlier**: the vibration now comes **12 m before**
  the junction (`turnalert.js AHEAD_M`, until 1.9.0: 5 m; the user asked
  for 10-15 m). With the display on (2 Hz) the fix lands 11-12 m before
  it at walking pace; with the display off (a fix every 10 s = 12-15 m)
  the 12 m window catches the junction with the fix before it, so the
  buzz comes between 12 m before and, in the worst case, just after it.
  Everything else about the rule is unchanged (once per turn point,
  re-arm beyond 40 m, no bridging of jumps / off-track phases / pauses).
* **New: the next turn on the map page** (`NavPage.qml`): below the
  accuracy label, same font and size, right-aligned like the status
  block, a **symbol + distance** ("56 m", from 100 m in 10 m steps
  "350 m", from 1 km "1.2 km"; imperial "182 ft" / "0.93 mi"; new
  `units.js fmtAhead`). The symbol (new `TurnIcon.qml`, a Canvas like
  the mountain) is a **vertical line -- the direction of travel -- with
  the turn branching off its middle**: up at 45° for a slight turn,
  straight out sideways for a normal turn, down at 45° for a sharp one
  (clearly more than 90°), each to the left or to the right -- **six
  symbols** chosen by `turnalert.js kindOf` (slight below 67.5°, normal
  below 135°, sharp from 135°). Green like the accuracy, black outline.
  * The display only exists **on track with a current fix**: off the
    track (> 10 m), without reception (fix timeout, no evidence), in
    Pause, without a turn ahead -- nothing is shown.
  * `turnalert.js nextTurn(state, along, onTrack)` gives the turn point
    ahead in the **direction of travel** (walking back mirrors the side
    and shows the turns towards the start); `distanceAhead` the metres.
    A turn point counts as the next one until the position is 5 m past
    it (`PASSED_M`, shown with "0 m" until then) -- GPS jitter at the
    junction must not let the display flicker between "0 m" and the
    following turn. Whether the point is still armed (buzz to come)
    does not matter for the display.
  * `main.qml`: `turnAheadM`/`turnKind` set with every fix with evidence
    right after `TurnAlert.onFix` (`updateTurnAhead`), cleared without
    evidence, on track change and when leaving the page.
* No new texts (the unit comes from `units.js` like the other labels),
  i18n unchanged (52 texts). New files: `TurnIcon.qml`; CMake qml module
  + `tests/host/run.sh` glob pick it up.
* Logic tests **414/414 (+15)**: the alert rule at 12 m (12.1 m before:
  nothing; 11.8 m: alert; creeping; display off 80 -> 92 m alerts),
  `nextTurn`/`distanceAhead` forwards and backwards, 0 m up to 5 m past a
  turn, nothing past the last turn / without turns, `kindOf` at the class
  borders, `fmtAhead` metric and imperial. Smoke **401/401 (+44)**: the
  six symbols' directions and size, the row hidden before the start /
  without a fix / 12 m beside the track / without evidence / 1 km off /
  fix timeout / paused / past the last turn, shown on track with layout
  (below the accuracy, same right margin, symbol left of the text on
  the same centre line, same font size, inside the round display),
  counting down 56/14/8/5/3 m, "15 ft"/"9 ft" in imperial units, 0 m at
  the junction, the page's own mapping of all six kinds, the buzz now
  at 7.6 m and 11.2 m before the junction and no second one when
  creeping on.

## 2.1.0 (23.12.2026) — detail screen of a track (user's wish)

* **A tap on a track no longer starts it**: it opens the new **detail
  page** one layer to the right (`TrackDetailPage.qml`). Back to the list
  with the **arrow top left** or the usual swipe from the right edge (the
  LayerStack pops the page itself, `main.qml: detailItem` cleared in
  `onCurrentLayerChanged`).
* The page shows **more than a list row could**: the **file name as a block
  of up to two lines** (a short name centred in the block, so the rest
  does not move), below it **"Total distance"** ("Gesamtstrecke") with
  the whole length of the track large (`id-detail-distance`; `gpx.js
  parseGpx` + `trackLengths`, formatted like "To go" on the statistics
  page, `units.js fmtKm` -- m / km or ft / mi). The file is parsed once
  the page has slid in (300 ms timer), so a long GPX does not stall the
  swipe; an unreadable file shows the known toast.
* **"reverse" moved from the list to the detail page** -- it belongs to
  exactly this tour now: the switch is **kept per track for the session**
  (`reverseTrackPath`; another track starts with off, the same track
  remembers its setting; off at every app start as before). With a hike
  running on this track the switch is **locked** and shows the hike's
  direction (the direction was fixed with the hike's start, `hike.js`).
* **Delete moved to the detail page** too: trash icon top right, full
  IconButton size (48 px touch area), level with the arrow. The question
  ("Delete track %1 from the watch?") comes as the modal overlay over the
  page; **Ja** deletes and returns to the list (the page of the deleted
  track goes), **Nein** keeps the page. The track of a running hike is
  still refused with the toast (now over the detail page).
* **"Tour starten"** (`id-start-tour`) at the bottom loads the track and
  shows the map: the detail page **makes room** -- `LayerStack.pop()` of
  the page first (no animation), then the navigation page is pushed. So
  the map lies at depth 1 as before and **the back gesture of the map
  leads to the track list** with the stop button (the whole hike logic
  there is unchanged); with a hike on this track the tour is continued
  (paused). The stock `LayerStack` has no "replace", and a pop *under* a
  freshly pushed page would fight the push animation (its target is
  computed at push time) -- hence pop, then push.
* The **track list loses the reverse switch and the trash icons** (the
  list starts right below the title bar again). Questions while another
  session runs are asked on the list before anything opens, as before.
* New texts: "Start tour", "Total distance" -- **52 texts** in the nine
  catalogs.
* Logic tests 399/399 (unchanged), smoke test **357/357** (+17: detail
  page content and layout, reverse per track, delete from the page, back
  arrow, locked switch, continuation from the page). The stub
  `LayerStack` got the real `pop(layer)`. Two test pitfalls fixed on the
  way: `navPage()` means "first layer" (now the detail page), and the
  heart-rate test could hit the 6 s minute raster by chance.

## 2.0.0 (23.12.2026) — reverse, delete, recording mode, asteroid-fitbase

* **Title bar on the track list** (user's wish): the launcher icon
  (`ios-navigate-outline`, the app has no logo of its own) and "GPXHike",
  below it "Track selection" (`id-title-app`, `id-title-select`); under it
  the new **"reverse" switch** and then the list. The list starts ~80 px
  lower than before (three rows instead of four on the round display).
* **"reverse"** (default off, not persisted): the NEXT track loaded from
  the list is walked the other way round -- `gpx.js reverseTrack` makes a
  copy with the segments in reverse order and the points of every segment
  reversed (start and goal swap; lengths, elevation profile, turn alert
  and the statistics' start detection follow on their own, since
  everything is computed from `segments`; the GPX file is not touched).
  The flag belongs to the hike from then on (`hike.js` record field
  `reverse`, state `hike.reverse`), so continuing the hike keeps the
  direction even if the switch is changed meanwhile; records of older
  versions say `false`.
* **Trash icon on every track row** (`ios-trash-outline`, smaller than a
  corner button, right row margin): "Delete track %1 from the watch?" →
  **Ja** deletes, **Nein** keeps. `GpxFileList::deleteTrack` removes only
  regular `*.gpx`/`*.GPX` files lying DIRECTLY in one of the track
  folders (anything else is refused with a warning) and rescans. The
  track of a running hike is not deleted -- a toast says so ("This track
  belongs to the running hike - end the hike first"): the hike would lose
  its basis; it is ended first (summary!), then deleted.
* **"Record track"** -- the recording mode (user's wish): the last row of
  the list (with the list, so it costs no permanent room; without tracks
  it stands alone at the bottom). Tapping it starts the recording AT ONCE
  and opens the new **record page** (`RecordPage.qml`): time of day,
  distance walked, elapsed time (play time, pauses excluded, `m:ss` /
  `h:mm:ss`) and the current altitude large and centred; SAT and the
  heart rate small in the top right corner; back arrow top left; small
  play/pause and stop buttons at the bottom; "Waiting for GPS" while
  recording without a reliable fix, "Paused" in pause. The stop button
  asks "Do you want to end the recording now?" ON THE PAGE (the list's
  overlay would be invisible below it); **Nein** just closes the
  question.
  * `record.js` (new, pure): which fixes become points -- only fixes with
    evidence (fixevidence.js), a point when the position moved ≥ 4 m from
    the last one or a minute passed without moving (a break shows in the
    time stamps without flooding the file), a fix faster than 7 m/s is a
    GPS jump (dropped, the way starts anew), a new `<trkseg>` after every
    pause, dropout and jump; `toGpx` writes GPX 1.1 (coordinates with six
    decimals, `<ele>` when the 3D fix carried an altitude, `<time>` ISO
    with milliseconds -- the fixes come with 2 Hz); `record`/`parse`/
    `fromRecord` carry everything through the QSettings like the hike
    (points, statistics snapshot, last position/altitude, heart rate
    course). The app's own parser reads the result: a recorded track can
    be walked later like any other.
  * The distance is the odometer of `stats.js` over the fixes (as on a
    hike since 1.9.0), started right away (no track); the record page
    shows whole metres below a kilometre (`units.js fmtDistM`). The heart
    rate goes to a record of its own (`recordHr`, `hrTarget()`); the
    hike's record stays untouched.
  * **End → Ja:** the way is written as `<yyyy-MM-dd_HHmmss>.gpx` (local
    time of the start, sorts chronologically) into the track folder
    (`GpxFileList::recordDir`: the first existing search directory,
    otherwise `$HOME/gpx` created on demand; `writeTextFile` atomic via
    QSaveFile) and shows up in the list; then the **summary** ("Recording
    finished": duration, kilometres, "+ Hm" always "--" -- a recording has
    no track profile and the GPS altitude wobbles too much for the
    threshold method --, speed, Ø/Max Puls, calories). Without a single
    recorded point nothing is saved.
  * Like a hike: paused by leaving the page (stop button and chevron on
    the list, the name under the stop button), persisted every 5 minutes
    and on pause/display-off/leaving/shutdown, "Do you want to continue
    the recording %1?" at the start. GPS runs at 2 s instead of 10 s with
    the display off while the record page is open (`gpsIntervalRecOffMs`:
    the way is the record, 10 s would mean 12 m between two points).
  * **One session at a time:** while a recording runs, choosing a track
    asks to end the recording first (and a recording cannot be started
    while a hike runs). Both may be ongoing PAUSED (a paused hike and an
    interrupted recording): the open page tells the fixes and the heart
    rate readings where they belong (`recordPageOpen`), the list's stop
    button and chevron handle the recording first, and the start
    questions come one after the other (`askNextStartQuestion`: the next
    one when the page opened by the previous answer is left again).

* **asteroid-fitbase** (user's wish: data that are the same for every
  sports app are maintained there, once): new `fitbasebridge.{h,cpp}`
  (context property `fitbase`, the pattern of asteroid-workout's
  `WorkoutSupport`).
  * With fitbase installed (launcher entry or app library) sex, age and
    body weight come from its settings -- read at the start and whenever
    the display goes on. The settings page shows the three rows read-only
    (opacity 0.7, "Personal data from asteroid-fitbase" above, the weight
    caption "Body weight") and keeps what is this app's own: length units,
    heart rate measurement on/off and its rate, plus the new **"Backpack
    / gear weight"** (0–40 kg, default 10; `prefs.js packKg`, settings
    before 2.0.0 get the default). The pack weight is added to the body
    weight for the Keytel formula (`prefs.js totalWeight`: fitbase's
    weight + pack). Without fitbase everything is as before (the "body
    weight + gear" row already contains the gear). HFmax follows the age
    in use (`hrMax`).
  * Finished hikes AND recordings go to the **unified workout store**
    (`~/.asteroid-workouts/<yyyy-MM-dd>-<HHmmss>-hike.json`, format
    "asteroid-workout" v1, app "asteroid-gpxhike", type "hike": start,
    end, active duration, distance really walked, kcal, TRIMP -- Banister
    as fitbase computes it, `hr.js trimp`, with the resting heart rate
    from fitbase's table, default 60 --, Ø/Max Puls, heart rate course
    with t = seconds since the start). Unknown values are null.
* 13 new texts in 9 catalogs (de, en, fr, es, it, nl, pt, pl, sv; fr–sv
  first, unreviewed translations): title bar, "reverse", "Record track",
  the delete/end/continue questions, "Recording finished", the save
  error, the fitbase note, "Backpack / gear weight", "Body weight".
* Tests: logic 399 (+41: reverseTrack, the hike's reverse flag, packKg/
  totalWeight/clampAge, TRIMP/hrCourse, record.js -- file name, point
  rules, GPX writer incl. escaping and re-parsing, record round trip,
  validation), smoke 340 (+73: title bar/reverse/delete including the
  refused deletion of the hike's track, the whole recording flow with
  points, pause, HR, leaving/reopening, stop question on the page, GPX
  and summary, continue question, both sessions pending, fitbase mode of
  the settings page, workout export). Stubs: `ListRow` got
  `actionSlotPadding` like the real row; `gpxFiles` stub with
  `deleteTrack`/`writeTextFile`/`recordDir`/a `rescan` that shows written
  files, a `fitbase` stub.
* The smoke test caught two real problems on the way: the settings page
  ended up with duplicated age/weight blocks after the fitbase rework
  ("id is not unique" -- the app did not load at all), and "Nein" on the
  delete question kept `pendingDelete`. The host test has no catalog:
  "id-title-app" is wider than the real "GPXHike", so the test puts the
  real text into the title bar before the geometry checks.

## 1.9.0 (19.12.2026) — distance really walked, elevation really walked, turn alert, feet / miles

* **"Walked" is the distance really walked** (user's wish: no longer the
  theoretical distance along the GPX track). `stats.js` keeps an odometer
  over the GPS fixes with evidence instead of the dead-band odometer over
  the projected track position (until 1.8.0): detours beside the track and
  the way back count. GPS noise does not inflate it: a step counts once the
  position is `ODOM_MIN_M` = 8 m from the last counted point (with a coarse
  fix up to `ODOM_MAX_M` = 30 m, 2.5 × the accuracy, like heading.js), and
  only at a plausible pace — below `ODOM_MIN_SPEED_MPS` = 0.3 m/s over
  that way the user is standing (drift inside the error circle), above
  `ODOM_MAX_SPEED_MPS` = 7 m/s (25 km/h) it is a GPS jump; neither counts,
  the measurement starts anew at that fix. After a pause, a fix without
  evidence or a restore the next fix only anchors (`reanchor`/
  `lostPosition`; nothing bridges the gap). The way is cut short by at most
  one step at the end of a walk and in tight bends. Ø Tempo and the
  projected time left use this distance (`speedKmh` unchanged in
  signature); "to go" stays the way along the track. Records of older
  versions keep their `walkedM` (it was the distance walked so far in
  either definition). `DEADBAND_M`/`refProgress` are gone.
* **"+ Hm ↑ | + Hm ↓" on the summary page are the ascent/descent really
  walked** (user's wish "also for the completed Hm"). `stats.js` accumulates
  them per fix with the threshold method of `gpx.js elevationFrom` (10 m):
  the elevation of the track's `<ele>` profile at the projected position of
  every fix with evidence (`elevationAt`, only up to `elevFarM` = 2 km from
  the track) — deliberately NOT the GPS altitude, which wobbles by several
  metres per fix and would inflate the figures even with a 10 m threshold.
  Walking the same way back counts again (up to 1.8.0: the section between
  the hike's start and end position on the track, which misses every way
  walked twice). `elevationDone()` adds what is left between the last
  counted level (`eleRef`) and the last sample (`eleLast`), so up − down is
  the net height difference of the way; a jump of the projection (> 60 m
  between two fixes: switchbacks, continuity lost) or a sample without data
  starts anew at the new level. Tracks without `<ele>` show "--". The
  figures are part of the hike record (`eleUp/eleDown/eleRef/eleLast`,
  NaN-safe); records of versions up to 1.8.0 have none and fall back to the
  old section on the track. The statistics page's "+ Hm ↑/↓" (still ahead,
  from the `<ele>` profile to the goal) are unchanged.

* **Turn alert** (user's wish: a short vibration shortly before a marked
  change of the track's main direction — presumably a junction). New pure
  `src/qml/turnalert.js`: the turn points are computed ONCE per track when
  it is loaded (`findTurns`, journal `gpxhike: track turns (main direction
  change > 45 deg, sustained 30 m): N …`). The direction before and after
  every track point is measured as the bearing over 30 m of track on
  either side (a chord), not between neighbouring points: a narrow,
  winding nature path changes its direction constantly, but its main
  direction — the chord — stays roughly the same, the windings cancel out;
  a junction turns the two chords by more than 45° towards each other — a
  change with staying power. Neighbouring points of one junction give one
  turn point (the largest angle), junctions closer than 25 m one decision;
  turns within 30 m of the start or the end are not reported. Per fix with
  evidence (`onFix`, a few comparisons — no sensor, no higher GPS rate,
  no battery effect) while on track (≤ 10 m): a turn point alerts when it
  is at most 5 m ahead or was passed between two fixes (with the display
  off a fix comes every 10 s ≈ 15 m: the alert follows a little late, but
  comes). Each point alerts once (`notif_normal` played ONCE — the short
  haptic event of the off-track alarm, ~300 ms on the pike); it re-arms
  once the hiker is more than 40 m away without having crossed it in that
  step (walking back: the junction is a decision again). Jumps of the
  projection (> 60 m between two fixes), phases off the track and
  pause/resume (`reanchor`) bridge nothing. Journal:
  `gpxhike: turn alert: 162 deg right at 111 m along, 5 m ahead`.
  Parameters at the top of turnalert.js: `TURN_DEG` 45, `SUSTAIN_M` 30,
  `AHEAD_M` 5, `REARM_M` 40, `JUMP_M` 60, `MIN_SEP_M` 25.
* **Length units feet / miles** (user's wish: the usual measures of the
  English-speaking world; the settings option said "yd / mi" up to 1.8.0,
  which no display used). The option is **"ft / mi"** now (SettingsPage,
  catalog-independent literal) and every length and speed shown follows
  it through the new pure `src/qml/units.js` (formatting only — everything
  is computed in metres as before, no battery effect): map — distance to
  the track in whole feet, scale in feet (10 ft raster) up to a mile, then
  miles with one decimal (whole above 10 mi), altitude in whole feet,
  accuracy "± N ft"; statistics page and summary — walked / to go in feet
  below 1000 ft, then miles with two decimals (whole from 10 mi), ascent /
  descent in whole feet, speed "x.x mph". Metric strings are exactly the
  ones of 1.8.0 (`units.js` took over `fmtKm/fmtKmh/fmtEle` from stats.js
  and `fmtDist/fmtDistM` from gpx.js's display use). **Zoom levels**
  (`minViewRadius`, toggle): 50 m / 500 m, or **150 ft / 1500 ft**
  (45.7 m / 457 m) in the imperial units — round values that correspond
  roughly to the metric ones (user's rule). `prefs.js unitFactor` (yards)
  removed. No new translatable texts.
* Build: recipe PV 1.9.0, PR r1; new files `units.js`, `turnalert.js` in
  `src/CMakeLists.txt` (qml module). No i18n change.
* Tests: **logic 358** (+52: odometer — first fix anchors, step 8 m /
  12.5 m / 30 m by accuracy, standing drift, GPS jump, same millisecond,
  100 m out and back = 200 m, lost position, pause; elevation walked —
  first sample, wobble under 10 m, +15/−15/−20 with rest, jump, NaN,
  101 m up and back = 101/101, record round trip, null/half records; speed
  from the odometer; units — metric strings unchanged, feet/miles in all
  variants, scale raster, zoom levels; turnalert — L, zigzag path, gentle
  curve, 60° bend, switchback, two junctions 60 m / corners 15 m apart,
  start/end zone, sparse track, alert rule with window, once, re-arm,
  walking back, reanchor, passed between fixes, jump, off track, creeping,
  constants) and **smoke 267** (+22: walked expectations follow the
  odometer (the test's jumps are no way walked), summary elevation from
  the record; a second hike walks the test track in plausible steps (3 m,
  then 6 m per fix, 3 m accuracy): 9/18/30/42/51 m counted, the track's
  junction at 111 m alerts exactly once 4.6 m before it (buzz +1,
  disarmed, no second buzz while creeping), imperial units switched during
  the navigation: "1969 ft", "± 10 ft", "0 ft", scale in ft, zoom 1500 ft,
  statistics page in ft/mph ("167 ft" walked), back to metric). The logic
  test caught a real bug at once: the rewritten `onTrack` had lost its
  "start only once" guard.

## 1.8.0 (15.12.2026) — elevation figures, average speed, extended summary; bigger heart, smaller cog

* **Cosmetics (user's wishes after the wrist test of 1.7.0-r3):** heart
  icon on the navigation page `l(7.5)` (was 6.5), the beats-per-minute
  value `l(7)` (one step, was 6.5); the cog on the statistics page
  `IconButton` `l(16)` = 38 px instead of the standard 48 px (the back
  chevron stays 48 px).
* **Statistics page: three more rows.**
  * **"+ Hm ↑" / "+ Hm ↓"** — ascent and descent still ahead, the usual
    short forms of the German hiking guides (catalog `id-stat-ascent` /
    `id-stat-descent`). Source: the **`<ele>` values of the GPX points**,
    which the parser now reads (`gpx.js _parseTrackPoints`: points become
    `{ lat, lon, ele }`, `ele` NaN without a usable `<ele>`; self-closing
    points and `<rtept>` included). Basis is the **projected track position**
    like the other figures (new `main.qml trackAlong`: the metres along the
    track of every fix with evidence — also before the statistics start,
    restored with the hike from the statistics' progress). **More than 2 km
    from the track (or without any position) the whole track (start – goal)
    counts** (user's rule). **Computed only when the statistics page is
    opened** (`refreshElevation()` in `onStatsRequested`), not per fix.
    Tracks without elevation data show "--".
  * **Threshold method with 10 m** (user's choice, `GPXJS.ELE_THRESHOLD_M`):
    a change between track points only counts once it exceeds 10 m from
    the last counted level, which then becomes the new reference — GPS
    recordings wobble by several metres per point, a plain sum would
    inflate the figures many times over (unit test: ±3 m noise on flat
    ground → 0 m with, 12 m without the threshold). What is left of the
    movement at the end (below the threshold) is applied too, so that
    **up − down is always the net height difference** of the section
    (start altitude + up − down = end altitude). Gaps between `<trkseg>`
    segments count as legs, as in `trackLengths`. Pure functions in
    `gpx.js`: `elevationProfile` (one `{ along, ele }` per vertex, computed
    once per track), `elevationAt` (interpolated), `elevationFrom(prof,
    fromM, thresholdM, toM)` (section, `toM` optional).
  * **"Ø Tempo"** (`id-stat-avgspeed`) — the average speed so far from the
    kilometres walked and the play time (`Stats.speedKmh`: walkedM × 3600 /
    elapsed ms, pauses excluded), "x.x km/h" (`Stats.fmtKmh`), refreshed
    with the other rows once a second; "--" until the statistics started.
  * **Scrollable:** the seven rows do not fit a round display in one piece
    any more — the column now lies in a `Flickable` (`statsList`): centred
    as before while it fits (nothing to scroll on the square Pike, where
    everything is visible at once: clock 8..33 px, rows 56..221 px), on
    round watches it scrolls. Row spacing `h(1)` → `h(0.5)`.
* **Summary page (after ending a hike): six rows instead of two.**
  Dauer, Gegangen, **"+ Hm ↑ | + Hm ↓"** of the **section covered on the
  track** (user's decision: from the hike's start position on the track to
  its end position, `min/max(startAlong, progress)` — not the whole track;
  the GPX is read again when the track is no longer loaded, which is the
  normal case when the hike is ended from the list), **"Ø Tempo"**,
  **"Ø Puls | Max Puls"** (weighted average of the heart rate course —
  minutes weighted by their number of readings, `HR.avgWeighted` — and
  `HR.max`), **"Kalorien"**. Missing data shows "--" (track without `<ele>`,
  statistics not started, no heart rate measurement).
  Eight values on 240 px: `StatsRow` got settable sizes (`rowWidth`,
  `rowHeight`, `captionFont`, `valueFont`) and a **second caption/value
  pair** (`caption2`/`valueText2`: two halves side by side with the smaller
  pair fonts `l(5)`/`l(6.5)`) — the elevation and the heart rate figures
  share a row each. The summary's rows are `l(9)` high with `l(7)` values
  and `l(5.5)` captions (statistics page: 9.5 / 7.5 / 6); title margin
  `h(16)` → `h(9)`, OK button `h(9)` → `h(4)` (like "Speichern" on the
  settings page). Layout on the 240 px host: title 22..42, name 43..57,
  rows 62..196, OK 202..230 — everything inside the round display's circle
  too (smoke test).
* **Calories — Keytel et al. 2005 without VO2max** (`hr.js kcalPerMinute`/
  `kcal`, J Sports Sci 23(3):289–297): EE (kJ/min) = −55.0969 + 0.6309 × HR
  + 0.1988 × kg + 0.2017 × age (male), −20.4022 + 0.4472 × HR − 0.1263 × kg
  + 0.07471 × age (female); kcal = kJ / 4.184. **Every stored minute of the
  heart rate course counts as one minute at its value** (continuous: the
  minute's average; once a minute: the measurement); minutes without a
  reading cost nothing; a minute cut short by a pause counts as a whole one
  (at most one per pause). Sex, age and weight (+ gear, as entered) come
  from the settings at the time the hike is ended. Never negative (the
  male formula turns negative below ~80 bpm with a light body), readings
  without value and artifacts (> 250 bpm) never count. Worked example
  (unit test): male, 75 kg, 40 years, 120 bpm → 43.59 kJ/min = 10.42
  kcal/min; 102 and 150 bpm for one minute each → 22.65 kcal.
* Translations: 6 new IDs in all 9 catalogs (de en fr es it nl pt pl sv):
  "+ Hm ↑" / "+ Hm ↓" / "Ø Tempo" / "Ø Puls" / "Max Puls" / "Kalorien"
  (fr–sv as usual first, unreviewed short forms: "D+ ↑", "Desn. + ↑",
  "Disl. + ↑", "Stijgen ↑", "Subida ↑", "Podejście ↑", "Upp ↑" …).
* Build: recipe PV 1.8.0, PR r1 (snapshot in `yocto/recipes/`, synced to
  the workspace layer); `i18n/` changed → `bitbake -c clean` before the
  build. No new files (QML module list unchanged).
* Tests: **305 logic** (+34: `<ele>` parsing, profile/elevationAt/
  elevationFrom incl. threshold, noise, gaps, clamping, sections without
  data; speed/format; weighted average; Keytel numbers, signs, limits) and
  **236 smoke** (+19: the test track now carries `<ele>` — 600/630/700 //
  650/620, i.e. up 100 / down 80 for the whole track, up 70 / down 80 from
  the first on-track point; profile parsed, `trackAlong` follows the fixes,
  stats page with seven rows in the right order and figures, the 2-km rule
  (whole track when far away), tracks without `<ele>` → "--", no profile →
  "--", cog 38.4 px, rows centred in the Flickable and all visible on
  240 px; summary with six rows, covered-section elevation read from the
  GPX again, speed from the record, "--" without heart rate, pair rows
  without overlap, and for the second hike the heart rate figures and
  calories against values computed from the record; heart 18 px / value
  16.8 px). Two smoke findings were test expectations, not app bugs: after
  leaving the navigation page `app.stats` is fresh (the expected summary
  figures have to come from the hike record), and the whole smoke run takes
  place within one wall-clock minute, so the heart rate record of the
  second hike holds ONE merged minute (129 bpm). One real layout bug was
  caught: inside the 240 px wide Flickable column the 192 px rows sat at
  the left edge — the column keeps its own width and is centred again.
* **r2 (15.12.2026) — three points from the wrist test of r1:**
  * **Bug: back arrow and cog on the statistics page did nothing, only the
    edge swipe worked.** Cause: the new `Flickable` (rows, `anchors.fill:
    parent`) was declared AFTER the two IconButtons and therefore lay on
    top of them in the stacking order — it swallowed every touch (the
    swipe is the compositor's, hence unaffected). The smoke test called
    `clicked()` directly on the stubs and could not see it. Fix: `z: 1`
    on both buttons (they stay above the list explicitly); new smoke
    check `checkButtonsOnTop` (coveredButtons: an interactive item above
    any ancestor of a button covering its centre = fail, z-aware) on the
    navigation, statistics, settings and summary pages — verified by a
    negative run without `z: 1` (it reports "backButton under statsList
    z=0; settingsButton under statsList z=0").
  * **Cog sits level with the back arrow:** in r1 both had the same top
    margin, but the smaller cog's centre was 4.8 px higher. Now the cog's
    centre line is the arrow's (`verticalCenter`) and it is as far from
    the right edge as the arrow from the left (`rightMargin =
    cornerMargin + (48 − 38.4)/2`).
  * **Row order:** *Dauer* first, then *Gegangen* (like the summary page),
    then Bis Ziel, + Hm ↑, + Hm ↓, Ø Tempo, Restzeit.
  * **"Bis Ziel" before the start = whole track** (`Stats.remainingOrTotal`):
    until the first on-track fix (or without a position) the complete
    track length is shown instead of "--"; NaN only without a track. The
    smoke test visits the statistics page once before Play now (to go
    "0.3 km", + Hm whole track, the rest "--").
  * *Dauer* shows "--" until the statistics start as well (it said
    "0:00 h" — never visible before, the page had nothing to show before
    the start).
* Tests after r2: **logic 306** (+1: remainingOrTotal) and **smoke 245**
  (+9: the statistics page before the start; the z-aware covered-buttons
  check on the navigation, statistics, settings and summary pages — the
  negative run without `z: 1` reports both buttons "under statsList
  z=0"; cog and arrow level (same centre line, symmetric); the new row
  order with all figures).

## 1.7.0 (13.12.2026) — heart rate measurement

* **Sensor:** the watch's PPG sensor via QtSensors' `HrmSensor` — the same
  binding asteroid-health and asteroid-skedaddle use (`import QtSensors`,
  `reading.bpm`). Measured **only** while navigating (**Play**) *and* with
  "heart rate / calorie tracking" switched on in the settings: switching
  it off during a hike stops the measurement at once, switching it on
  starts it; **Pause** stops it like GPS (battery).
* **HFmax = 208 − 0.7 × age** (Tanaka, whole bpm) from the age in the
  settings: recalculated whenever the settings are saved and at every app
  start (`prefs.js`), stored with the settings (`hrMax`; 40 years → 180).
* **Rates.** *kontinuierliche Messung*: the sensor runs during the play
  phase and reports in its own rhythm, every reading updates the display.
  *ein Mal pro Minute*: the sensor is switched on for a 15 s window at the
  start of every wall-clock minute and the first valid reading is taken
  (PPG off in between). Readings without a value (not worn) and artifacts
  above 250 bpm never count; a minute without a value is skipped.
* **Display** on the navigation page, bottom right a little above the
  distance: a small **red heart** (theme icon `ios-heart`) with the
  **beats per minute** to its right, without unit; "--" until the first
  reading of the play phase. Text **grey** by default (also below all
  zones, and for the last value when no reading is current: 15 s
  continuous / 150 s once a minute), otherwise by the share of HFmax:
  **blue** 58–68 %, **green** 69–78 %, **yellow** 79–88 %, **red** from
  89 % (whole percent, rounded — no gaps between the zones).
* **Course of the hike:** one value per minute (continuous: the average of
  the minute just passed; once a minute: the measurement) in the new pure
  `hr.js`, carried in the hike record (`"hr"`) — so it survives an app or
  watch restart and goes on when the hike is continued. On pause and on
  saving the partial minute is kept; readings that follow within the same
  minute are merged by their number (the minute keeps its real average).
  Records of older versions (no `"hr"`) restore an empty course.
* Journal (state changes only): `heart rate sensor on/off (continuous |
  once a minute)`, `heart rate minute <bpm> bpm (<n> minutes)` once per
  stored minute, `reading without value (not worn?)` and `window without
  reading` at most once a minute.
* Build: `ecm_find_qmlmodule(QtSensors 6.7)`, `DEPENDS += qtsensors`,
  `RDEPENDS += qtsensors-qmlplugins qtsensors-plugins sensorfw` (all
  already in the image). No new texts (nothing to translate). Recipe
  PV 1.7.0, PR r1.
* Tests: 271 logic (+38: `hr.js`, HFmax/zones, hike record), 214 smoke
  (+40; new stub `QtSensors/HrmSensor`, silent like the real sensor while
  off). The smoke test caught a real bug: the windows after the first one
  opened without switching the sensor on (the timer path did not run the
  state derivation) — fixed.
* **r1 on the wrist (13.12.2026, installed 15:52) — the sensor chain verified
  with a cross-compiled harness (`tests/watch/hrmcheck.cpp`, QtSensors
  `QHrmSensor`, 20 s):** `sensorfw.hrmsensor` is found, starts with error 0
  and delivers **95–100 bpm on the wrist** (status Unreliable → NoContact →
  AccuracyLow → Medium → High). Two findings changed the app:
* **r2 — the sensor is created in C++ and never destroyed.** Destroying a
  started `QHrmSensor` **crashes** on the watch: the destructor runs
  through, then SIGSEGV at the `delete d` at the end of
  `QObject::~QObject` — with every sequence tried (destroyed while active,
  after stop, 2 s after stop); a never started sensor is fine, a never
  destroyed one exits 0 (also while still running). A QML `HrmSensor {}`
  is destroyed by the engine teardown, i.e. at every app exit after the
  measurement ran — before the root's `Component.onDestruction`
  (`persistHike`): signal 11 instead of exit 0 and the last save lost. Now:
  `main.cpp` creates the sensor (`new QHrmSensor`) and hands it to QML as
  the context property `gpxHrSensor` (owned by C++, never deleted); QML
  only binds `active` and reacts to the signals. No `import QtSensors` in
  QML any more → `find_package(Qt6 Sensors)` + link `Qt6::Sensors`
  instead of `ecm_find_qmlmodule(QtSensors)`, `RDEPENDS qtsensors` instead
  of `qtsensors-qmlplugins`. Qt 6.11 has no `QSensor::disconnectFromBackend()`
  any more, so "disconnect, then destroy" was not an option.
* **r2 — the once-a-minute window is 30 s (r1: 15 s).** Measured from a
  cold start: bpm 0 at +0 s and at +10 s, **the first usable value after
  13.4–16.3 s**, then every ~2 s; warm (shortly after it ran) the first
  value comes within 1 s. With 15 s most minutes would have been skipped
  ("window without reading").
* Tests unchanged in count and green after the change: 271 logic, 214
  smoke (the host test stands in for the context property with the
  `HrmSensor` stub).
* **First wrist test of r2 (13.12. 16:51–17:03, journal):** the app starts
  cleanly with the C++ sensor (`settings loaded … HFmax 170`, no QML
  errors), heart rate works end to end — once a minute a value 10 s after
  every window (87, 94, 81, 79, 81 bpm), continuous one stored value per
  minute (85–96, later 75–89 bpm). Reported "GPS has no fix any more":
  **not the app** — the receiver saw 1–2 satellites at 18–27 dBHz for the
  whole 12 minutes (indoors, at the desk, on the wrist: pulse at rest),
  the provider start is identical to the sessions with fixes earlier that
  day (12:21–12:57: "5 of 12 in view, strongest 32"), and no GPS line of
  the app changed since 1.6.0. To be confirmed outdoors.
* **r3 — two wishes from that test.**
  * Heart and value a bit bigger: `l(6.5)` instead of `l(5.5)` / `l(6)`
    (like the status block).
  * The heart is **red only while the sensor is measuring** (`hrSampling`:
    continuous the whole play phase, once a minute only during the
    windows), grey the rest of the time and in Pause. The row is now shown
    whenever the measurement is switched on: in Pause with the last value
    in grey (like the altitude); on leaving the page the value is reset
    ("--" when the hike is continued). The value keeps its zone colour
    between the once-a-minute windows while it is fresh.
* Tests after r3: 271 logic, 217 smoke (+3: heart red only while
  measuring / grey between windows, sizes, pause and continue states).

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
