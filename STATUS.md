# Projektstatus asteroid-gpxhike

> Stand: 11.12.2026 — **1.4.3-r4 AUF UHR 1 INSTALLIERT (Sat-Quelle läuft durchgehend, GPS-Takt erst nach 30 s
> Display-aus langsamer, Alarm nur mit Evidenz, Fix gilt nur 15 s/25 s als aktuell → SAT/Punkt/Entfernung grau ohne
> Empfang, SAT „in use/in view“, Entfernung in Punktfarbe und in Metern; Logiktests 109/109, Smoke 82/82). Davor 1.4.3-r3 (Keeper nur noch auf Verlangen der App, auf der Uhr
> durchgetestet: Start bei Play, Socket-Verbindung, Self-Exit bei User-Beenden, Relaunch nach lipstick-Kill im
> Display-aus, Self-Exit ohne App). Vorher 1.4.1-r1 (Feedback-Runde: Track komplett sichtbar, Pfeil zur
> Statistik, Statistik-Start/Stetigkeit). Logiktests 97/97, UI-Smoke-Test 71/71.**

## 🧭 11.12.2026 — 1.4.3: SAT 0/0/Einfrieren und Alarm ohne Empfang (Nutzer-Fehlermeldung, Draußen-Test 12:21–12:38)

### Befund aus dem Journal der Nutzersitzung ✅
- Nutzer: „Anfangs gut, nach ein paar Minuten friert die Sat-Anzeige ein / springt spontan auf 0/0,
  obwohl gerade 12/2 da war; skedaddle hält die Satelliten. Drinnen ohne Empfang kam der Vibrationsalarm.“
- Journal: `SatelliteSource active = true/false` **14× in 7 Minuten** (jeder Display-Weck, Display-Timeout
  ~5–10 s). Plugin-Quelle (`qtpositioning-geoclue/qgeosatelliteinfosource_geocluemaster.cpp`):
  `startUpdates()`/`stopUpdates()` reißen die geoclue-Satelliten-Session ab/neu auf; `requestUpdateTimeout()`
  **emittiert leere Listen**, wenn innerhalb des Intervalls (5 s) kein Update kam → „0/0“ immer 5 s nach
  einem Restart (12:31:36, 12:32:08). Nach vielen Zyklen: `SatelliteSource error = 0` (AccessError,
  12:38:03) → Quelle tot, Anzeige eingefroren. Skedaddle toggelt nichts (Display via `Nemo.KeepAlive` an).
- Dazu: jeder Display-Wechsel schaltete das GPS-Intervall 1 s ↔ 10 s → `HybrisProvider::SetOptions` →
  HAL `set_position_mode` (GNSS-Chip neu konfiguriert).
- Alarm: 12:32:56 `off-track alarm, distance = 18 m` mit schwachem Fix (kurz vorher 0/0), 12:34:56 Reminder
  per Timer — die Genauigkeit des Fixes ging nie in die Bewertung ein.

### Fixes (`main.qml`, `offtrack.js`, `gpxfilelist.cpp`; 1.4.3-r2) ✅
- **Sat-Quelle durchgehend** während der Navigation (`active: navigating && satEnabled`, kein Display-Bezug);
  Zähler sind nur zwei ints. Defensive Neuerstellung bei AccessError/UnknownSourceError (max. 3, wie bei der
  PositionSource). **Lückenfilter**: leere `satellitesInView` innerhalb 15 s nach einer nicht-leeren Liste
  wird ignoriert (auch das zugehörige leere `satellitesInUse`, Flag `satGap`).
- **GPS-Takt**: `gpsSlow` erst nach `gpsSlowAfterMs` = 30 s Display-aus (Timer), bei Display-an sofort zurück
  auf 1 s. Kurz-Wechsel berühren den Chip nicht mehr.
- **Evidenz** (`offtrack.js`): `reliable(acc)` = Genauigkeit endlich, 0…50 m (`MAX_ACCURACY_M`); unzuverlässige
  Fixes ändern den Zustand nicht, `lastAccuracyM`/`lastFixMs` im Zustand; **Alarm nur wenn `dist − acc > 15 m`**;
  **Reminder nur mit Fix < 60 s** (`EVIDENCE_MAX_AGE_MS`), sonst `RESIGNED` ohne Vibration. `main.qml`: Fix
  ohne Evidenz → `distanceToTrack = NaN` (Punkt grau), kein `onNewPosition`-Rest (Alarm/Statistik/Zoom);
  Position-Log jetzt mit Genauigkeit; Wechsel zu „ohne Evidenz“ wird geloggt.
- **Stale Fixes**: immer verwerfen, wenn älter als 2 min **oder** Zeitstempel ≤ letzter akzeptierter
  (`lastFixTsMs`); `staleFixRejects` drosselt nur noch das Log (1.4.2: nach 3 wurden sie akzeptiert!).
- **r2**: App-Start bei ausgeschaltetem Display (im Gerätetest passiert): `shutdown()` fragt bei fehlendem
  Display-Signal `get_display_status` ab (`m_displayKnown`), sonst hätte sie das Flag bei lipstick-Kill gelöscht.
- Genauigkeit kommt 1:1 aus dem HAL-Fix (`GPS_LOCATION_HAS_ACCURACY` → `location->accuracy`), ohne Fix
  kein Attribut → NaN. Was MTK für schwache Fixes meldet, sehen wir jetzt im Journal (drinnen kein Fix).

### Nutzer-Test 14:34–14:41 mit r3 → „drinnen bleibt SAT grün“ ✅ (r4)
- Draußen wie gewünscht: 15 m → 5 m an den Track, Entfernung unten rechts korrekt, SAT dauernd grün (Fixes 1 Hz,
  1–2 m Genauigkeit, 11 in view, `inUse` wieder 0/1/2 — auch bei bestem Empfang, also nicht „Wetter“).
- Drinnen: letzter Fix ~14:39:07, danach **keine Positions-Updates mehr** (Positions-Log endet 14:38:59 = jeder
  10. Fix), geoclue meldet erst 14:39:37 `error = 4` (UpdateTimeout). Die Sat-Listen laufen weiter (11 in view,
  drinnen ebenso — „in view“ heißt nur: Signal über der Schwelle). `hasFix`/`reliable` blieben vom letzten Fix
  stehen → grün. Die App hatte keinen „Fix zu alt“-Zustand.
- r4: `fixWatch`-Timer — `fixReliable` verlangt einen Fix jünger als `fixTimeoutMs` (15 s bei 1 Hz, 25 s bei
  10 s); ohne Update → `fixTimedOut` → SAT, Punkt, Entfernung grau, Höhe „letzter Wert grau“, Position bleibt
  (Karte/Entfernung); neuer Fix → sofort grün, Log `fix lost …` / `fix back after N s`. Alarm unbetroffen
  (eigene 60-s-Regel in offtrack.js). Die Farbe hängt weiterhin **nicht** an `inUse`.
- r4 auf Wunsch: SAT-Label wieder **`inUse/inView`** („SAT 2/11“, wie skedaddle, nur die Zahl — Farbe nach
  Evidenz+Aktualität), Entfernung in der **Farbe des Punktes** (Alarm-Sonderfarbe entfernt) und in **Metern**
  (`fmtDistM`, statt 5-m-Schritten; Maßstabslabel bleibt 5-m-gerastert).
- Höhe: nach wie vor kein Fix mit Höhe (`GPS_LOCATION_HAS_ALTITUDE` des MTK-HAL wird nie gesetzt — der Provider
  reicht sie nur mit diesem Flag durch). Positions-Log zeigt jetzt `alt = N` / `no altitude`, einmalig
  `first fix with altitude`. Unter WearOS kam die Höhe offenbar erst nach Minuten (3D-Fix des Motors).
- Smoke 82/82 (+4: SAT-Label 4/6 grün, Entfernung „12 m“ in Punktfarbe, Fix-Timeout → grau bei gehaltener
  Position, Fix zurück → grün; `fixTimeoutOverrideMs` nur für den Host-Test, 400 ms unter dem 900-ms-Schritt).

### Nutzer-Test 13:34–13:41 mit r2 → „SAT x/0 grau, aber Entfernung ändert sich korrekt“ ✅ (r3)
- Journal: durchgehend **11 in view, Positionen mit 1–2 m Genauigkeit** (draußen offensichtlich guter Empfang),
  aber `inUse` springt 0/1/2 (16× 0, 20× 1, 6× 2). Ein 3D-Fix mit 2 m Genauigkeit braucht ≥ 4 Satelliten → das
  `used_in_fix_mask` des MTK-HAL (Provider: `svStatus->used_in_fix_mask & (1 << i)`) ist **unbrauchbar**.
- Deshalb konnte die Entfernung korrekt sein: Position/Alarm laufen über die Genauigkeit (Evidenz), nur
  Anzeige (SAT-Grün, Punkt-Farbe, Höhe-3D-Wächter) hingen noch an `satsInUse` → grau trotz Fix. Kein Zufall.
- r3: `fixReliable = hasFix && position.reliable`; `positionColor` grau nur ohne Evidenz; `altitudeAvailable =
  fixReliable && altValid` (HAL-Flag HAS_ALTITUDE statt `satsInUse >= 4`); **SAT-Label zeigt nur inView**
  („SAT 11“), grün bei verlässlichem Fix. `satsInUse` bleibt nur fürs Log. Smoke 78/78 („ohne Evidenz“ jetzt
  per Fix ohne Genauigkeit statt `emitSats(3,0)`).
- Im Test sichtbar: 30-s-Wechsel hat funktioniert (`GPS interval = 10000 ms` 13:37:08 nach Display-aus 13:37:3x,
  zurück auf 1 s beim Wecken); Alarm 13:40:38 bei 17 m / 2 m Genauigkeit (regelkonform), zurück 13:41:06 (7 m).
- Migration auf der Uhr: alte r2-Instanz der Nutzersitzung bei Display-aus beendet → Keeper-Relaunch mit r3,
  Track/Navigation resumed (`started, resumeFlag = true` … `app connected (1)`). Sitzung läuft weiter.

### Tests ✅
- Logik +12 (reliable, ohne/80 m/60 m Genauigkeit, 20 m/10 m, 30 m/10 m → Alarm, Reminder mit/ohne frischen
  Fix) = **109/109**; alte onFix-Aufrufe mit 5 m Genauigkeit, „16,5 m“ ist mit 5 m Genauigkeit kein Alarm mehr.
- Smoke +7 (Lückenfilter, Sat-Quelle bei Display-aus aktiv, GPS bleibt 1 s, unzuverlässige Fixes ohne Alarm
  mit grauem Punkt/NaN, 20 m bei 40 m, 90 m bei 8 m → Alarm) = **78/78**. Fallstricke dabei: Fixes brauchen
  ≥ 800 ms Abstand (Pacing) **und** der Alarm wird nur alle 10 s bewertet → `lateFix`-Timer 10,5 s.

### Gerätetest (Uhr 1, 1.4.3-r2) ✅
| Fall | Journal |
|---|---|
| 4× schnell Display aus/an (Wisch-Simulation) | `SatelliteSource active = true` genau einmal, `GPS interval = 1000 ms` bleibt, App lebt, Keeper verbunden |
| App bei Display-aus gestartet → lipstick-Kill nach 5 s | `app gone with the display off`, **Flag bleibt** (r1: weg → kein Relaunch) |
| Wake danach | `display on, relaunch pending` → `relaunched asteroid-gpxhike` → App resumpt, `app connected (1)` |
| Beenden bei Display-an | `app ended with the display on` → Keeper inactive, nichts übrig |
- Nicht per adb prüfbar: der 30-s-Wechsel auf 10 s (die nach einem D-Bus-Weck gestartete App wird beim
  nächsten Display-aus von lipstick gekillt, bekanntes Wake-Problem) → Smoke-Test deckt ihn ab; echte
  Werte der MTK-Genauigkeit draußen im Journal (`gpxhike: position … accuracy = N m`) prüfen.
- Der Nutzer-Test 12:21–12:38 lief noch unter 1.4.2 (alte .so im Booster): reproduziert das SAT-Problem
  (error 0 bei 13:10:32 nochmal in der alten Instanz sichtbar).

## 🧭 11.12.2026 — 1.4.2: Keeper läuft nur noch, wenn die App ihn braucht (Nutzer-Fehlermeldung)

### Symptom (Nutzer) und Befund auf der Uhr ✅
- „Keeper-Daemon läuft ständig, auch ohne App; die App kommt nach dem Beenden nach einer Zeit von selbst
  wieder hoch, zwischendurch spontan **mit Fensterrahmen**.“
- Uhr-Zustand vor dem Fix: `gpxhike-keeper` PID 367 ab Boot aktiv, **Resume-Flag von 11:56 vorhanden,
  keine App-Instanz**. Zwei Enable-Symlinks: Paket (`/usr/lib/systemd/user/default.target.wants/`,
  aus dem alten CMake-`install(CODE)`) **und** `~/.config/systemd/user/default.target.wants/` (vom
  manuellen `systemctl --user enable` am 05.12.).
- Ursache: altes Keeper-Design = Boot-Dienst + „Flag existiert“ ⇒ Relaunch bei jedem Display-on. Das Flag
  klebt aber, wenn die App nicht über Pause/Zurück geht (User-Wisch, lipstick-Kill, Teardown-Absturz).
  Der Fensterrahmen ist der bekannte CSD-Effekt eines Fensters, das während des Display-Übergangs
  entsteht (Relaunch direkt im `display_status_ind on`).

### Neues Design (`keeper.cpp`, `gpxfilelist.*`, `main.cpp`, Service, CMake, Rezept) ✅
- Keeper startet **nicht mehr ab Boot** (kein `[Install]`, kein Wants-Symlink mehr im Paket; Unit „static“).
  Die App startet ihn bei Play: `setResumeFlag(true)` → `systemctl --user start asteroid-gpxhike-keeper`
  (asynchron per QProcess, Exit-Code nur geloggt; XDG_RUNTIME_DIR/DBUS_SESSION_BUS_ADDRESS notfalls
  ergänzt) und hält eine **QLocalSocket-Verbindung** zu `$XDG_RUNTIME_DIR/asteroid-gpxhike.keeper` offen
  (Retry 1 s × 15). Diese Verbindung ist das „App lebt“-Signal — kein PID-Polling, kein klebriger Zustand.
- Keeper-Regeln: Abbruch der Verbindung bei **Display-aus** → „lipstick hat sie gekillt“, `relaunchPending`;
  beim nächsten Display-on (+1 s, gegen den Fensterrahmen) Start von `/usr/bin/asteroid-gpxhike`, aber nur
  wenn das Resume-Flag noch existiert. Abbruch bei **Display-an** → „User hat geschlossen“ → Flag löschen,
  Exit 0. Keine Verbindung 10 s nach Start → Exit 0 (`Restart=on-failure` greift dann nicht;
  `StartLimitBurst=3/60 s`). Zweiter Keeper auf dem Socket → Exit 0. Display-Status per
  `get_display_status` beim Start (einziges für ceres erlaubte MCE-Request!) + `display_status_ind`.
- App: `GpxFileList::shutdown()` hängt an `QCoreApplication::aboutToQuit` (lipstick schließt graceful:
  `sendQuitMessage`/`close`, im lipstick-Quelltext geprüft; `delayTimer.stop()` bei vorzeitigem Wake).
  Display-an → Flag löschen; Display-aus → Flag behalten (Keeper übernimmt). MCE-Status per eigenem
  D-Bus-Abo in `GpxFileList` (`m_displayOff`), unknown = an. `pauseNavigation`/`leaveNavPage` →
  `setResumeFlag(false)` → Keeper beendet sich (Display-an-Pfad). QML-API unverändert, Smoke-Test 71/71.
- Rezept: PV 1.4.2, **postinst** (r3): Resume-Flag löschen, `systemctl --user disable/stop` + `daemon-reload`
  **per `su ceres`** — als root kommt „Failed to connect to user scope bus … Operation not permitted“
  (r1 auf der Uhr gesehen), kein machined für `-M`. r2/r3 = postinst-Fix + `get_display_status`.
- Qt6: `QLocalSocket` braucht `Qt6::Network` (App + Keeper gelinkt), `find_package` in `src/CMakeLists.txt`.

### Gerätetest (Uhr 1, per adb, App-Start über Resume-Flag + `systemd-run --unit=gpxhike-check`) ✅
| Fall | Ergebnis (Journal) |
|---|---|
| Play (Resume-Pfad) | `starting asteroid-gpxhike-keeper` → systemd „Started …“ → Keeper `app connected (1)` → App `connected to gpxhike-keeper` |
| Display-aus, App bleibt resident (Launcher-Patch) | App-PID unverändert, GPS 10 s, Keeper ruhig |
| lipstick-Kill 5 s nach Display-aus (D-Bus-Wake-Problem, unten) | Keeper `app gone with the display off … will relaunch on wake` |
| Display-on danach | `display on , relaunch pending` → `relaunched asteroid-gpxhike` → neue Instanz resumpt Track, `startNavigation`, Keeper-Start No-Op (gleiche PID), `app connected (1)` |
| App endet bei Display-an | `app ended with the display on (closed by the user)` → Service inactive, Flag + Socket weg, `ExecMainStatus=0`, `NRestarts=0` |
| Keeper manuell ohne App | `started, display = off` → `no app connected within 10000 ms - exiting` |
| Nach alles | keine Prozesse, kein Flag, `is-enabled` = static, Display aus |

- Offen fürs Handgelenk: ob der legitime Relaunch (nach lipstick-Kill) noch den CSD-Rahmen zeigt (1-s-Verzögerung
  eingebaut, Screenshot zeigt nur den ersten Frame). Echter Knopfdruck-Wake ≠ D-Bus-Wake (siehe 10.12.).
- Programmatischer D-Bus-Wake (`req_display_state_on`) ist **unzuverlässig**, kurz nach Display-aus wird er
  von MCE ignoriert (`get_display_status` bleibt „off“) — Tests daher immer mit Status-Abfrage absichern.
- Aufgeräumt: beide Enable-Symlinks entfernt (opkg nimmt den Paket-Symlink beim Upgrade selbst weg), Keeper
  gestoppt, IPK 1.4.2-r3 in `gpxhike-dist`, `C:\Users\Heino\gpxhike-dist`, `C:\Users\Heino\apps-dist`.

## 🧭 11.12.2026 — 1.4.1: Feedback zu 1.4.0 (Übersicht, Pfeil, Statistik-Start)

### Track nach (Wieder-)Auswahl komplett sichtbar ✅
- Ursache: der Zoom-Toggle-Zustand (`zoomManual`/`zoomFar`) blieb über den Trackwechsel erhalten
  (1.4.0: „für die Laufzeit der App“) — nach Toggle-Test stand die Karte beim erneuten Auswählen
  weiterhin auf 50/500 m. Jetzt: `selectTrack()` setzt `zoomManual = zoomFar = false` und
  `viewRadius = overview.radius`; der Toggle gilt für die laufende Navigationssitzung.
  `manualRadius()` entfällt.

### Pfeil zur Statistikseite ✅
- Oben links jetzt eine `Row`: Zurück-Pfeil (48 px) · Uhrzeit (l(7) bold) · Vorwärts-Pfeil
  (`ios-arrow-forward`, 48 px) → `statsRequested`. Nicht mittig: der Statusblock belegt die rechte
  Ecke (auf der Pike ab x ≈ 166), die Reihe endet bei x ≈ 154; auf runden Uhren (cornerMargin l(8))
  bei x ≈ 166, dort liegen Batterie/Höhe erst ab x ≈ 171 und SAT tiefer. Wisch bleibt.
- Smoke-Test: `IconButton`-Stub ist ein MouseArea — Klick per `clicked(null)` auslösen (`clicked()`
  ohne Argument wirft „Insufficient arguments“ und beendet das Script!).

### Statistik-Startpunkt und Stetigkeit (`gpx.js`, `stats.js`, `main.qml`) ✅
- `nearestOnTrack(segments, lat, lon, lengths, options)` jetzt zweipassig: Pass 1 = nächste Distanz,
  Pass 2 = Auswahl nach Regel. `{earliest: true, withinM: 10}`: kleinste `along`-Position unter allen
  Kandidaten innerhalb max(dNearest, 10 m) → beim ersten On-track-Fix der Start (Rundtour: Start
  statt Ziel). `{preferAlong: a, toleranceM: 8}`: unter Kandidaten innerhalb dNearest + 8 m der
  mit dem kleinsten |along − a| → Stetigkeit (kein Sprung am Rundungsschluss, Serpentinen);
  ohne Optionen unverändert die nächste Position.
- `onNewPosition`: beim ersten On-track-Fix zusätzlich die Startposition (earliest) ermitteln,
  `Stats.onTrack(stats, startAlong, …)`, auch Anzeige/Pfeil/Distanz auf diesen Kandidaten; danach
  jede Fix-Suche mit `preferAlong = stats.progress`.
- `stats.js`: `startAlong` im Zustand (auch serialisiert; Restore-Default = progress),
  `remaining = min(total − progress, total − startAlong)` → „Bis Ziel“/Restzeit nur ab dem
  Start, nie der davor liegende Trackteil.
- Tests: Logik +10 (Rundtour-Quadrat 400 m: earliest → Start, Stetigkeit Ziel-/Startseite,
  Radius-Grenze, Toleranz-Grenze, NaN = nearest, Pfeilrichtung; remaining-Deckel, restore mit
  startAlong) = **97/97**. Smoke +2 (Pfeil vorhanden, Pfeil-Klick öffnet die Seite; Wisch separat;
  Re-Selection → Übersicht/Automatik; startAlong = 55,6 m) = **71/71**.

### Build/Install
- PV 1.4.1, PR r1. IPK in `gpxhike-dist`, `C:\Users\Heino\apps-dist`, `C:\Users\Heino\gpxhike-dist`.
- Installiert 11.12. per adb (Upgrade von 1.4.0-r12, `.so`-MD5 geprüft). Ladelog: keine QML-Fehler,
  `layers = 1 (navigation page on top)`, frischer Fix verarbeitet, danach GPS aus (`WMT turn off`).
  Uhr-Zustand wie vorgefunden: Keeper läuft, kein Resume-Flag, keine App-Instanz.
- **Am Handgelenk zu prüfen:** Top-Row (◀ Uhrzeit ▶ links, Statusblock rechts, kein Überlappen),
  ▶ öffnet die Statistikseite (Journal `opening the statistics page` / `layers = 2`), Track nach
  Wieder-Auswahl komplett sichtbar, Rundtouren-Start/Bis-Ziel.

## 🧭 10.12.2026 abend — 1.4.0: Statistikseite, Farben, Zoom-Toggle, Look

### Statistikseite (`src/qml/StatsPage.qml`, `src/qml/stats.js` — neu) ✅
- Öffnen per **Wisch vom rechten Rand nach links** auf der Kartenseite (`BorderGestureArea` mit
  `acceptsLeft` in NavPage → Signal `statsRequested` → `layerStack.push(statsLayer)`), zurück per
  üblichem Wisch nach rechts (LayerStack-Idiom). Der rechte Rand-Indikator der Application
  (`rightIndicVisible`) ist nur sichtbar, solange die Kartenseite oben liegt (AsteroidOS-Konvention).
  Die StatsPage deklariert `depth`/`pop` wie jede Layer-Seite (der echte LayerStack setzt sie beim
  Push — der Stub hat das als Erstes bemerkt).
- Inhalt: Uhrzeit (WallClock, Minuten), zuletzt ermittelte Höhe (grün/grau), vier Zeilen
  Beschriftung/Wert: Gegangen, Bis Ziel, Dauer, Restzeit (ids `id-stat-*`, Übersetzungen im `.ts`).
- **Definitionen (stats.js, rein, getestet):** Start mit dem ersten On-track-Fix (≤ 10 m);
  *gegangen* = Odometer über den projizierten Fortschritt entlang des Tracks mit 20-m-Totband
  (Zappeln zählt nicht, Rückweg zählt); *bis Ziel* = Tracklänge ab der Projektion (Segmente als
  ein Weg, Lücken zwischen trkseg als Verbindungsstück — `GPXJS.trackLengths()` + `along` aus
  `nearestOnTrack(…, lengths)`); *Dauer* = Summe der Play-Zeit seit dem ersten On-track-Fix
  (Pausen aus); *Restzeit* = Rest / Durchschnittstempo, erst ab 50 m und 60 s, sonst „--“.
- **Persistenz:** Record (JSON) in QSettings via neue `GpxFileList::settingValue/setSetting`
  (generisch), gespeichert alle 5 min (Timer läuft mit `navigating`), bei Display-aus und Pause;
  gelöscht beim Verlassen der Kartenseite; Wiederherstellung nur für denselben Track und ≤ 12 h
  (Keeper-Relaunch nach App-Kill), immer als „pausiert“ (laufendes Intervall geht verloren, max.
  5 min). Zoom-Toggle bleibt bewusst NICHT persistent (Nutzerwunsch: App-Laufzeit).
- Seite pausiert nichts am Navigationssystem: PositionSource läuft weiter, die Karte darunter
  zeichnet nicht (`covered` → `repaintEnabled` false, ein Nachhol-Repaint beim Zurückkehren).

### Positionspunkt gefärbt ✅
- `positionColor` in main.qml: grau ohne Satellitenempfang (`satsInUse === 0`), sonst grün ≤ 10 m,
  gelb 10–15 m („leicht neben“, vor dem Alarm), rot > 15 m (Alarmschwellen aus offtrack.js).
  TrackCanvas.`userColor` ist jetzt setzbar (vorher readonly), Punkt etwas größer (r 5,5 + Ring).
- Hinweis: Gelb ist ein schmales Band (5 m) und kann bei GPS-Zappeln im Grenzbereich flackern;
  Schwellen sind eine Zeile in main.qml, falls der Nutzer ein breiteres Gelb möchte.

### Höhe grün/grau ✅
- `lastAltitude` (gemerkt), `altitudeCurrent` (= altitudeAvailable && endlich); NavPage: grün wenn
  aktuell, grau mit letztem Wert wenn nicht, „--“ nur wenn nie eine Höhe ermittelt wurde (Reset bei
  neuem Track). SAT-Zeile ebenfalls grau bei 0 Satelliten in Verwendung (konsistent zum Punkt).

### Zoom ✅
- Auto-Zoom-Untergrenze 25 m → **50 m** (`minViewRadius`). Toggle-Button (IconButton, links neben
  der Bildmitte, frei von Zurück-/Play-Button, Eckentexten und Indikatoren): erster Druck → 500 m
  (herauszoomen), weiterer Druck → 50 m (hineinzoomen), dann wieder 500 m … `zoomManual` schaltet
  `updateScale` ab; gilt für die App-Laufzeit, auch über Trackwechsel (`selectTrack` setzt dann
  den manuellen Radius statt der Übersicht). Icon zeigt die nächste Aktion
  (`ios-remove-circle-outline` = herauszoomen, `ios-add-circle-outline` = hineinzoomen).
- Fallstrick beim Testen: `Behavior on viewRadius` animiert auch Zuweisungen aus dem Test
  (700 ms) — Werte erst nach einer Wartezeit prüfen.

### Statusblock in der Ecke, größere Schrift ✅
- Schrift `Dims.l(5.5)` → `l(6.5)` (13 → 16 px auf 240 px, QFont rundet). Block rechts oben mit den
  gespiegelten Rändern der unteren Beschriftungen: `rightMargin = labelCornerMargin (w(12))`,
  `topMargin = labelBottomMargin (h(13)) + l(1)`; gerader rechter Rand statt Treppung. Erste Zeile
  endet an der Lünette (Box-Ecke hängt wie bei den unteren Labels über die Scheibe, Tinte inside).
- Geometrie-Check im Smoke-Test umgestellt: Prüfung an der vertikalen Mittellinie jedes Labels
  gegen die Kreishalbbreite (±1,5 px), untere Labels weiter nur Info.

### Hintergrund: AsteroidOS-Look ✅
- Recherche: Alle Apps nutzen den `Application`-Typ mit FlatMesh (C++ `FlatMesh`, Dreiecksnetz mit
  Farbfacetten zwischen `centerColor` und `outerColor`); Beispiele: health `#0097A6/#00060C`,
  gps-test `#b04d1c/#421c0a`, skedaddle `#181f54/#031cfc`, FirstRun `#222222/#000000`.
  Neu: `centerColor "#2c3138"` (dunkles Blaugrau zur Karte passend), `outerColor "#070809"`.
- **FlatMesh animiert dauerhaft** (QTimer 90 ms, `setAnimated(true)` im Konstruktor, solange
  sichtbar) — auf der stundenlang betrachteten Kartenseite wird sie eingefroren
  (`findFlatMesh()` über `children` mit `animated`/`centerColor` → `animated = !navPageOpen`);
  auf der Trackliste läuft sie wie überall. Mit Display aus waren es vorher schon 0 ms CPU
  (gemessen), der Gewinn liegt in den Blicken bei Display an.

### Tests ✅
- `tests/gpxtest.qml` **87/87** (+32: trackLengths/along/distanceM, stats.js komplett inkl.
  Totband, Pause/Resume, ETA, serialize/restore, Formatierung).
- `tests/host/run.sh` **69/69** (+43: Zoom-Toggle/Untergrenze/Halt über Trackwechsel, Punkt-
  farben grün/gelb/rot/grau + Canvas-Binding, Höhe grün/grau/„--“, Statistikwerte, Persistierung
  bei Display-aus, Wisch nach links (Stub `BorderGestureArea.trigger`), StatsPage-Inhalt und
  Geometrie, covered→kein Repaint, Zurück, Verlassen löscht Record, Restore-Regeln, FlatMesh
  eingefroren/animiert, rechter Indikator). Neue Stubs: `BorderGestureArea`, Application-Stub mit
  Indikatoren + FlatMesh-Kind, DeviceSpecs.borderGestureWidth, TestProbe.registerGestureArea.
- Keine QML-Warnungen, keine Binding-Loops. Bitbake 1.4.0-r1 sauber (qmlcachegen ohne Warnung).

### Gerätetest auf Uhr 1 (10.12. abend, r1 → r12) ✅/⚠️
- **Roter Faden: die Pike hat ein eckiges Display.** Start-Log `gpxhike: screen 240x240 round = false
  machine = pike flatTire = 0 border = 0.1` → `DeviceSpecs.hasRoundScreen` ist auf der Uhr **false**
  (machine.conf hat einen leeren `[Display]`-Abschnitt). Alle Rundungs-Zweige (Treppenlayout 1.3.0,
  „bezelRightMargin“) liefen auf der Uhr nie; der Nutzer sah immer die eckigen Werte (Maßstab/Abstand
  5 %/4 % vom Rand, Statusblock in 1.3.0 bei `l(15)/l(16)`). Der „Kreis“, von dem der Nutzer spricht, ist
  die abgedunkelte Karten-Scheibe des TrackCanvas (`rgba(0,0,0,0.30)`, r = 118 px). Der Statusblock sitzt
  jetzt in der Ecke wie gewünscht: rechts 12 px, oben 12 px (gespiegelt zu den unteren Labels, nichts
  wird abgeschnitten). Die Rundungszweige bleiben für runde Uhren (Host-Smoke-Test prüft sie mit 240 px
  rund) — Bewusstsein: auf der Pike inaktiv.
- **`WallClock is not a type` in StatsPage.qml (r1–r6):** Die StatsPage ließ sich auf der Uhr nicht
  kompilieren (`Type StatsPage unavailable` → `StatsPage.qml:NN:5: WallClock is not a type`), obwohl
  NavPage.qml dieselben Imports (`Nemo.Mce 1.0`) hat und läuft. Getestet: Inline-Komponente raus (r2),
  JS-Import raus (r3), `mce-qt6`/`libngf-qt` in DEPENDS damit qmlcachegen die Module zur Build-Zeit
  kennt (r4), minimaler Dateiinhalt (r5), Component-Reihenfolge in main.qml getauscht (r6) — alles ohne
  Erfolg. **Lösung: zusätzliches `import org.asteroid.utils` in StatsPage.qml (r7+)** — warum auch immer
  die Nemo-Mce-Typen in einer Datei ohne zweiten Plugin-Import nicht auflösbar sind (qmlcachegen
  `--bare`/Importtabelle?); nicht weiter untersucht. Merken: jede QML-Datei, die Nemo.Mce-Typen nutzt,
  importiert bei uns auch `org.asteroid.utils`.
- Zoom-Button: zuerst links neben der Mitte (überlappt den linken Wisch-Indikator der Application) →
  jetzt unten links über dem Maßstab, linksbündig mit ihm (r11).
- Neuer Start-Log `gpxhike: screen …` (Auflösung, rund?, Machine, Border-Gesture-Breite) und
  `gpxhike: layers = N (…)` bei jedem Layer-Wechsel (Field-Debugging: zeigt, ob die Statistikseite
  geöffnet wurde) + `opening the statistics page`.
- Ladelog r10/r11 sauber: Resume → NavPage, GPS an, Stale-Fix verworfen, kein QML-Fehler.
- **Wisch-Injektion per `/system/bin/sendevent /dev/input/event1`** (cyttsp5_mt, MT-B, X/Y 0–240,
  Tracking-Id): Kernel nimmt die Events an (getevent), MCE meldet bei Display aus „gesture ignored due
  to display state“; mit Display an kam **kein** `opening the statistics page`-Log (r9) — entweder
  schluckt lipstick/Qt die injizierten Touches, oder das Display war schon wieder aus (Timeout ~5 s).
  Nicht geklärt → Wisch am Handgelenk prüfen. Kein `pkill` auf der Uhr (`kill <pid>`), `sendevent`
  nur mit vollem Pfad.
- **Screenshots:** `saveScreenshot` liefert live den *ersten Client-Frame* (jetzt mit dunklem Mesh,
  SelectPage + CSD-Titelleiste „GPX Hike“), nicht die aktuelle Seite — für die Kartenseite unbrauchbar.
- Zustand am Ende: 1:1.4.0-r11 installiert (r12 folgt mit Log-Kosmetik), Keeper läuft, Resume-Flag wie
  vorgefunden gesetzt, keine App-Instanz läuft (Testunit gestoppt).

### Build/Install
- IPK `asteroid-gpxhike_1.4.0-r12_armv7vehf-neon.ipk` in `~/asteroidos/gpxhike-dist/`,
  `C:\Users\Heino\apps-dist`, `C:\Users\Heino\gpxhike-dist` (ältere entfernt), `verify.sh` grün.
  Rezept: PV 1.4.0, PR r12, DEPENDS jetzt auch `mce-qt6 libngf-qt` (qmlcachegen kennt die QML-Module).
- Host-Tests: Logik 87/87, Smoke 69/69 (StatsRow ist eine eigene Datei `StatsRow.qml`, Texte der
  Statistikseite kommen aus main.qml, 1-s-Tick `statsTick` nur solange die Seite oben liegt).

## 🧭🔋 10.12.2026 — 1.3.0: Off-track-Vibrationsalarm, GPS 10 s, Strom sparen

### Abweichungs-Alarm (`src/qml/offtrack.js`, neu) ✅
- Reine Zustandsmaschine ohne Qt (headless testbar): `IDLE → ARMED → ALERTED → RESIGNED`.
  On track = ≤ 10 m zur Tracklinie; scharf erst nach einem On-track-Fix der laufenden Play-Phase
  (nach Start/Pause/Resume); > 15 m → `ALERT` (Vibration + 2-min-Timer); zurück ≤ 10 m → `CANCEL`;
  Timer abgelaufen ohne Rückkehr → `REMIND` (zweite Vibration) + `RESIGNED` (ruht bis wieder on
  track). 10–15 m = Hysterese, keine Zustandsänderung. Prüfung höchstens alle 10 s (`onFix`),
  direkt nach einem neuen Fix. Reset bei startNavigation/pauseNavigation/leaveNavPage/selectTrack.
- `main.qml`: `NonGraphicalFeedback { event: "notif_normal" }` (Nemo.Ngf, ngfd; Paket `libngf-qt`
  → auf der Uhr `libngf-qt6-1`, `Provides: libngf-qt` wie bei mce-qt6) — auf pike greift
  `ngfd-plugin-droid-vibrator`: `short = on=300` → „mittellang“. Muster „zwei mal mittellang“ =
  `play()` + `play()` nach 600 ms (`secondBuzzTimer`). Erinnerungstimer `offTrackTimer` (120 s).
  `offTrackAlert` färbt die Abstandsanzeige rot. Vibration folgt der Systemeinstellung
  (ngfd `haptic.type = event` ist an `profile.current.vibrating.alert.enabled` gegated).
- **Nebenbefund:** Das QtPositioning-geoclue-Plugin *emittiert beim Start die zwischengespeicherte
  letzte Position* (`startUpdates()` → `positionUpdated(m_lastPosition)` aus
  `~/.local/share/qtposition-geoclue`). Die kann von der letzten Wanderung stammen (Parkplatz = on
  track) → hätte den Alarm sofort scharfgeschaltet und beim ersten echten Fix (30 km weiter) einen
  Fehlalarm ausgelöst. Jetzt: Fixes älter als 120 s werden verworfen (`maxFixAgeMs`), max. 3 in
  Folge (Schutz bei umlaufender Uhrzeit), danach fail-open. Log: `ignoring stale fix, age = … s`.

### GPS-Rate & Strom ✅
- `gpsIntervalOffMs` 5 s → **10 s** (Display aus), 1 s bei Display an. Verifiziert im
  Provider-Quellcode (mer-hybris/geoclue-providers-hybris, `HybrisProvider::SetOptions`): das
  QtPositioning-`updateInterval` geht als `UpdateInterval` an den Provider, der
  `gnssSetPositionMode(..., updateInterval)` aufruft → der Chip wird wirklich umkonfiguriert
  (MinimumInterval 1000 ms). Zusätzlich App-seitige Fix-Drossel (`lastFixMs`, 200 ms Toleranz)
  als Sicherheitsnetz, falls der HAL schneller weiterliefert.
- `SatelliteSource.active: navigating && displayOn` — Satelliten werden nur bei eingeschaltetem
  Display abonniert (die Zähler füttern nur Labels; letzter Wert bleibt stehen). Hinweis: das
  `updateInterval` der SatelliteSource war nie eine echte Ratensteuerung (das Plugin ruft dafür
  kein SetOptions), nur ein Timer für Einzelabfragen.
- Kein Neuzeichnen ohne Display: `TrackCanvas.repaintEnabled` (gebunden an MCE-Displayzustand);
  Anfragen werden geparkt, beim Display-an genau ein Repaint. Zoom-`Behavior` nur bei Display an
  (`enabled: displayOn`), GPS-Icon-Puls stoppt, wenn unsichtbar (eigene `SequentialAnimation`
  mit `running: gpsIcon.visible`).
- Nur neu rechnen, wenn sich die Position wirklich ändert (lat/lon/alt identisch → kein
  `onNewPosition`, kein Repaint) — hilft, wenn der Receiver den letzten Fix wiederholt.
- Canvas-Culling: `GPXJS.segmentBounds()` (getestet) + Sichtfenster-Culling im `onPaint`
  (Segmente per Bounding-Box überspringen, „Stift absetzen“ außerhalb des Views, Sub-Pixel-Punkte
  zusammenfassen) → Repaint-Kosten ∝ sichtbarem Trackteil statt Gesamtlänge.
- Batterie-Polling (60 s, C++) nur bei Display an: `GpxFileList::setBatteryPolling(bool)`
  (Q_INVOKABLE), geschaltet von `onDisplayOnChanged`; MCE-`battery_level_ind` aktualisiert weiter.
- Logging weiter gedrosselt: Satelliten nur bei `inUse`-Wechsel (inView zappelt je Fix).

### Layout ✅
- Schriftgrößen (`Dims.l`, % der kleinsten Bildschirmkante; M600 240 px): Uhrzeit 6→7 (16,8 px),
  Abstand 5→6 (14,4 px), Maßstab 4→5 (12 px), rechte Spalte 4,5→5,5 (13,2 px).
- Rechte Spalte „nach oben rechts": geometrisch kann die **oberste** Ecke nicht weiter nach außen
  (sie liegt bereits auf dem 45°-Punkt der Kreisscheibe). Deshalb Treppenlayout: jede Zeile
  bekommt `rightMargin: page.bezelRightMargin(topY)` = `W/2 − sqrt(R² − (H/2 − y)²)` mit
  `R = W/2 − Dims.l(1.5)`, d. h. die rechte Kante folgt der Rundung. Verifiziert im Host-Smoke-Test
  (240×240): Batterie rechts 200,6 / Höhe 215,5 / SAT 225,5 (vorher alle 201,6); Eckenabstand
  konstant 116,4 px (Radius 120). Nicht-runde Screens: unverändert `Dims.l(16)`.
- Untere Labels (Abstand/Maßstab) behalten ihre 1.2.0-Ränder bewusst (Box-Ecke hängt über die
  Lünette, Tinte liegt innen; der Nutzer will sie nicht nach innen).

### Tests ✅
- `tests/gpxtest.qml`: **55/55** (28 alt + 5 `segmentBounds` + 22 Zustandsmaschine). Stub für
  libGLESv2 jetzt auch aus libQt6OpenGL/libQt6Quick (sonst fehlt `glGenerateMipmap`) — Rezept im
  Testkopf aktualisiert.
- **Neu: `tests/host/run.sh`** — UI-Smoke-Test des echten QML-Baums (main/NavPage/TrackCanvas)
  gegen Stub-Module (`org.asteroid.controls`, `org.asteroid.utils`, `Nemo.Mce`, `Nemo.Ngf`,
  `QtPositioning`, `TestProbe`) mit dem SDK-`qml`: kopiert `src/qml` nach /tmp, ersetzt die drei
  Typ-Enums (`MceDisplay.DisplayOn`, `WallClock.Minute`,
  `PositionSource.SatellitePositioningMethods` → 1; reine QML-Stubs können keine Typ-Enums),
  lädt `main.qml` per Loader (Context-Property `gpxFiles` als Stub-QtObject) und fährt eine
  Session durch: Track wählen → Start → Stale-Fix → On-track-Fix (armed) → Off-track innerhalb
  10 s (gedrosselt) → nach 10,5 s Alarm (2 Buzzes, Alert an) → Display aus (10 s, Sats aus,
  Canvas/NavPage gegated, Batterie-Polling aus) → zurück on track (Alert aus) → Pause (Reset) →
  Neustart (IDLE, Off-track-Fix ohne Alarm) + simulierter PositionSource-Startfehler (Retry).
  **26/26 PASS**, keine QML-Warnungen, kein
  Binding-Loop. Dauert ~30 s (10-s-Rhythmus ist Echtzeit). Dims-Stub skaliert auf feste 240 px
  (Offscreen-Screen meldet 800×800).
- `qmllint` (SDK) parst alle QML ohne Syntaxfehler; Bitbake-Build (qmlcachegen inkl.
  `offtrack.js`) ohne Warnungen.

### Stromverbrauch: Messung auf Uhr 1 (10.12., adb, USB verbunden) ✅
- **Die Uhr suspendiert tatsächlich:** `/sys/power/autosleep = mem`, `suspend_stats`: success 163 /
  fail 59 (failed_freeze 57, failed_suspend 2) seit Boot; `/proc/stat` erfasst nur ~24.400 s von
  ~158.000 s Uptime → **~85 % der Zeit suspended**. Wakelock-/sysfs (`/sys/power/wake_lock`) leer,
  wakeup_sources nur MCE/DSME-Timer. Governor `ondemand` (598 MHz–1,209 GHz), `time_in_state`: 92 %
  der aktiven Zeit im untersten Takt; cpuidle-States nicht im sysfs. Load average ~7 ist ein
  Artefakt des Android-Kernels (CPU zu 98,8 % idle, 5-s-Messung) — kein rennender Prozess.
- **Bei USB/adb-Verbindung suspendiert die Uhr nicht** (0 Zyklen in 30 s) → Strommessung nur
  vom Stromgetrennten Gerät möglich; `current_now` liefert die MTK-power_supply gar nicht.
- **Play-Modus, Display aus, 60 s (Resume-Test, drinnen ohne Fix):** App-CPU **0 ms**, geoclue-
  Provider 240 ms, GPS-Chip an (`WMT turn on GPS OK`), nach App-Ende `WMT turn off GPS OK`
  (~15–45 s verzögert, kein Leak). Der Verbrauch im Play-Modus ist also der GPS-Chip, nicht die App.
- Die vom Nutzer gewünschte CPU-Drossel läuft automatisch über den Governor (Idle zwischen den
  Aufweckungen); tieferer Suspend wird während GPS-Betriebs ohnehin von der GPS-Kette verhindert
  (mnld) — OS-Ebene, nicht angefasst.

### Gerätetest 1.3.0 auf Uhr 1 ✅
- Installiert: 1:1.3.0-r3 (r1 → r2 → r3 innerhalb der Session; r2/r3 = defensiver PositionSource-
  Retry, s. u.). IPK in `gpxhike-dist`, `C:\Users\Heino\apps-dist`, `C:\Users\Heino\gpxhike-dist`
  (alte 1.2.0/1.3.0-r1/r2 dort entfernt); `verify.sh` grün dank `watch-provides.txt`.
- Start per `systemd-run --user --unit=gpxhike-check --collect /usr/bin/asteroid-gpxhike` (als
  ceres, mit XDG_RUNTIME_DIR/DBUS_SESSION_BUS_ADDRESS), Stop per `systemctl --user stop`: lädt
  fehlerfrei, keine QML-Fehler, `Nemo.Ngf`-Import ok, sauberer Teardown (diesmal ohne SIGABRT).
  Der Warm-Booster lädt das neue `.so` (Process `asteroid-gpxhike[<pid>]` im Journal).
- Resume-Pfad getestet (Resume-Flag + `lastTrackPath` der letzten Wanderung): `ignoring stale fix,
  age = 10973 s` → **der verworfene Cache-Fix funktioniert auf dem Gerät** (die letzte Position
  war ~3 h alt). GPS-Interval-Log 1000 → 10000 ms beim Display-aus ✓.
- **Korrektur zu `PositionSource error = 4`:** Qt 6 kennt `AccessError 0, ClosedError 1,
  UnknownSourceError 2, NoError 3, UpdateTimeoutError 4` (nicht die Qt-5-Reihenfolge!). 4 =
  UpdateTimeout = „noch kein Fix“ (drinnen normal, Provider meldet leere Positionen) — die Quelle
  lebt (GPS lief). Kein Fehlerbild. Der neue Retry greift nur bei UnknownSourceError (tote Quelle,
  z. B. Client-Erstellung gescheitert): `gpsEnabled`-Toggle nach 1,5 s, max. 3 Versuche, Zähler
  wird pro Fix und beim Start zurückgesetzt. Auf dem Gerät nicht provozierbar, im Host-Smoke-Test
  abgedeckt (26/26).
- **Fallstrick fürs Testen:** Wird die App per `systemctl --user stop` beendet, bleibt das
  Resume-Flag liegen (die App löscht es nur bei Pause/Verlassen) → danach `rm
  $XDG_RUNTIME_DIR/asteroid-gpxhike.resume`, sonst startet der Keeper die App beim nächsten
  Display-on in die Navigation (GPS an).
- **Offen für den Praxistest draußen:** Vibration am Handgelenk (zwei mal mittellang; Alternative
  `notif_strong` = 2×500 ms), Treppenlayout der rechten Spalte, Alarm-Logik am Track
  (`gpxhike: off-track alarm` / `back on track` im Journal), Strommessung ohne USB.


## 🧭🔋 08.12.2026 abend — Richtungs-Pfeil (1.2.0) + Akku-Maßnahmen

### Richtungs-Pfeil auf dem nächsten Trackpunkt ✅
- `gpx.js: nearestOnTrack()` liefert jetzt `next` = der in Track-Reihenfolge **folgende** GPX-Punkt
  (Projektion zwischen zwei Punkten → der vordere Punkt; am Vertex → der nächste; am Segmentende
  extrapolierte Richtung des letzten Legs; Ein-Punkt-Segment → null). Logiktest: 5 neue Checks,
  **28/28 PASS** (Host-Test via SDK-`qml`, Stub-Erzeugung jetzt im Kopf von `tests/gpxtest.qml`).
- `TrackCanvas`: statt des gelben Kreises eine **gelbe Pfeilspitze mit dunkler Kontur** (Spitze 11 px),
  gedreht Richtung `next`; ohne Richtungsinfo Fallback auf den Kreis. Randpfeil (Punkt außerhalb
  des Bildschirms) unverändert. `app.nearestPoint` trägt jetzt `nextLat/nextLon` (Kopie, mutiert
  keine Track-Punkte). Visuelle Prüfung durch den Nutzer (Screenshots s. o. unbrauchbar).

### Akku: was die Kette verbraucht hat und was geändert wurde ✅
- **Größter Software-Verschleiß war das NMEA-Debug-Logging** (Provider-Patch 0004 schrieb den
  kompletten NMEA-Stream mit ~20 Journalzeilen/s → journald-CPU + eMMC-Schreibzyklen). Patch 0004
  jetzt **opt-in** (`GEOCLUE_HYBRIS_DEBUG=1`), Provider **r8** (auf Uhr 1). Journal-Zeilen der
  GPS-Kette: von >1000/min auf **~11/min**.
- App-Logging gedrosselt: Position nur jeden 10. Fix, Satelliten nur bei Zählwechsel.
- **Adaptives GPS-Intervall** via `MceDisplay` (Nemo.Mce, `state`/`valid`): 1 s bei Display an,
  5 s bei Display aus (App resident, Navigation läuft weiter); `SatelliteSource.updateInterval` 5 s.
  Verifiziert im Journal: `GPS interval = 1000 ms` → `5000 ms` beim Display-Off.
- Canvas: der Zoom-`Behavior` animiert `viewRadius` 700 ms lang pro Frame → vorher bis zu 60
  komplette Track-Neuzeichnungen pro Zoom; jetzt auf max. 10/s zusammengefasst (Timer-Coalescing,
  Nachzeichnen des Endwerts). 1.2.0-r2.
- Build-Fallstricks: `QStringLiteral(cond ? "a" : "b")` kompiliert nicht (Makro will ein Literal) —
  Bedingung außen; transiente `systemd-run --user --unit=NAME`-Units bleiben geladen → neuen
  Namen oder `systemctl --user reset-failed NAME` verwenden.
- **Weitere Hebel (nicht umgesetzt, auf Wunsch):**
  1. GPS bei Display-aus **ganz pausieren** und beim Wake fortsetzen (größte Software-Ersparnis:
     der MT6630 zieht beim Tracken ~20–30 mA; die App würde beim Aufwecken die letzte Position
     zeigen und innerhalb ~1 s auffrischen) — am besten als Schalter in der Trackliste.
  2. Raten weiter senken (z. B. 2 s an / 10–15 s aus).
  3. Display-Timeout (MCE-Einstellung) kürzer — das Display ist neben GPS der größte Verbraucher.
  4. Hardware-seitig: GPS-Chip + Display dominieren; Software kann nur den Overhead trimmen
     (jetzt erledigt). Akku-Messung: `cat /sys/class/power_supply/*/current_now` vor/nach.

## 🛰️ 08.12.2026 nachmittags — GPS-Fix bestätigt, App 1.1.3/1.1.4

### GPS-Fix (Logs) ✅ — Korrektur der Runde-4-Fazits
- Journal 15:15:58: `gpxhike: position 50.8741 8.0403` (echter Fix), `$GPGSV,3,1,10,25,72,090,…`
  → **10 GPS-Sats in Sicht** (SNR 72/67/57/37…), `$GLGSV,…,7,74,68,…` → 7 GLONASS; `inView = 10–12`.
- 05./06.12. waren es 0 Sats in Sicht über 9 min draußen — jetzt mit EPO.DAT + `/data/misc/gps`
  (mnld kann ARC.BIN/BEE.BIN/mtkgps.dat ablegen → Almanach bleibt erhalten) Sekunden bis zum Fix.
  **Fazit: kein modellweiter Hardware-Defekt; Uhr 2 wird mit denselben Fixes (gpsperms-Unit + EPO)
  voraussichtlich auch einen Fix bekommen.** Die 0-Sat-Beobachtung war ein Kaltstart-Problem ohne
  EPO/Almanach-Verzeichnis (mnld konnte nichts persistieren).
- Nutzer-Info: das nächste Pike-Nightly bringt funktionierendes **WLAN und Bluetooth** → der
  EPO-Timer (`mtk-gps-epo`) lädt dann automatisch nach (Uhr war heute offline).

### Keep-resident im Alltag ✅ (mit Vorbehalt)
- Nutzer: „bleibt nun zuverlässig oben". Meine Wake-Probleme (CSD-Rahmen + SelectPage + Kill)
  traten nur beim **programmaticchen** Wecken per D-Bus (`req_display_state_on`) auf — realer
  Knopfdruck (MCE-Tastenpfad) verhält sich anders. Vermutung: Fenster wird beim D-Bus-Wake
  während des Display-Übergangs neu konfiguriert (Qt-CSD `createDecoration`), beim echten
  Knopfdruck nicht. Offen bleibt nur der Teardown-SIGABRT beim Schließen (kosmetisch).
- **Screenshots sind in dieser Umgebung nicht verlässlich**: `saveScreenshot` zeigt den
  *ersten* Client-Frame (SelectPage + CSD-Rahmen), nicht den aktuellen Buffer (hwcomposer-Pfad).
  Key-Injection (`/dev/input/event0`, mtk-kpd) weckt MCE nicht (Power-Knopf läuft anders).
  → Layout nur am Handgelenk prüfen.

### App 1.1.3 → 1.1.4 (auf Uhr 1 installiert: 1:1.1.4-r1)
- NavPage: **PageHeader (Track-Name „Polar" = `<name>` der GPX) entfernt**; neue Statuszeile:
  - **Uhrzeit** (HH:mm) oben links neben dem Zurück-Pfeil (`WallClock`, `updateFrequency: Minute`)
  - **Batterie in %** oben rechts (`Dims.l(15)`/`l(16)` Rand, innerhalb des Rundungs-Pixels)
  - **Höhe** darunter: `Math.round(alt) + " m"`, nur bei 3D-Fix (`satsInUse >= 4` und
    `coordinate.altitudeValid`), sonst `--`
  - SAT-Anzeige jetzt darunter (rechte Spalte: Batterie → Höhe → SAT), Rand `Dims.l(16)`.
- Datentypen: `app.position` enthält jetzt `alt`/`altValid`; `app.altitude`,
  `app.altitudeAvailable`, `app.minSatsForAltitude = 4` (Diagnose-Log bei Wechsel).
- **Batterie-Quelle**: `MceBatteryLevel` (Nemo.Mce) ist per D-Bus-Policy für die User-Session
  gesperrt (`get_battery_level` → AccessDenied; `valid` bliebe false bis zum ersten
  `battery_level_ind`). Deshalb `GpxFileList::batteryPercent` (Q_PROPERTY, 60-s-Timer) aus
  `/sys/class/power_supply/*/capacity` (typ= Battery) — für ceres lesbar; `MceBatteryLevel`
  bleibt nur als Sofort-Refresh-Trigger (`onPercentChanged → refreshBattery()`). Rezept:
  RDEPENDS `mce-qt6` (Paket libmce-qt6-1; `libmce-qt6-1` direkt ist dem Build unbekannt).
- Verifiziert per Journal: `gpxhike: battery 100 %`, Resume/Navigation ok, keine QML-Fehler,
  Deprecation-Warnung weg. Höhe kann drinnen nicht verifiziert werden (inUse = 0) → beim
  nächsten Draußen-Test ins Journal schauen (`gpxhike: altitude … available = true`).
- IPKs: `C:\Users\Heino\apps-dist\asteroid-gpxhike_1.1.4-r1_armv7vehf-neon.ipk` (+ Provider
  `geoclue-provider-hybris-hal_…-r7`, jetzt auch auf Uhr 1 installiert → gpsperms-Unit + EPO-
  Script sind paketiert); gpxhike-dist entsprechend aktualisiert (1.1.4 + r7).
- Build-Fallstrick: das Provider-Rezept erbt keine systemd-/binutils-Klassen → in bbappends
  `${systemd_system_unitdir}`/`${bindir}` sind leer → literale `/usr/lib/systemd/system`,
  `/usr/bin` (+ `install -d`) verwenden; `bitbake` mit `bash`, nicht `sh` (oe-init-build-env).

### Erklärung der beiden Werte unten (Frage des Nutzers)
- **Unten rechts (gelb, fett):** Abstand zum nächstgelegenen Punkt auf dem Track (Punkt-auf-Strecke,
  `fmtDist(distanceToTrack)`), also „wie weit bin ich vom Weg ab".
- **Unten links (weiß, halbtransparent):** **Maßstab** — Radius des sichtbaren Kartenausschnitts
  um die Bildschirmmitte (`fmtDist(viewRadius)`), mit Auto-Zoom. **Nicht** die GPS-Genauigkeit;
  die wird (noch) nicht angezeigt (mögliche Erweiterung).

## 📲 08.12.2026 — Installation Uhr 1, GPS-Regression behoben, EPO/AGPS

### Installiert auf Uhr 1 (adb-SN 75675600C31D621E)
- asteroid-gpxhike 1:1.1.2-r1, asteroid-launcher 1:2.1+179+git0+30c4f3b066-r2
  (md5 98a24ab7…, r1-Backup `/home/ceres/asteroid-launcher.r1.bak`), asteroid-skedaddle 1:2.0.1-r2.
  IPKs aus `C:\Users\Heino\apps-dist`, alle drei in **einem** `opkg install`, danach
  `su ceres -c "… systemctl --user restart asteroid-launcher"`. Keeper läuft (active, enabled).

### Keep-resident: Patch wirkt beim Display-off — Wake-Problem offen ❌
Verifiziert über MCE (`req_display_state_off/on`), `ps`, lipstick-Screenshot (`saveScreenshot`), Journal:
- ✅ Display-off nach dem Start: App überlebt lipsticks 5-s-delayTimer (4/4, PID unverändert) —
  der Launcher-Patch (`!topmostWindowRequestsGesturesDisabled`) greift.
- ❌ Nach jedem Wake ist das Fenster verstellt: Qt-CSD-Titelleiste (bradient „GPX Hike — □ ✕",
  Plugin `/usr/lib/plugins/wayland-decoration-client/libbradient.so`) und sichtbar die SelectPage,
  obwohl das Resume-Flag (also `track != null`) erhalten bleibt → Vermutung: das Resize durch die
  Dekoration setzt den LayerStack-Flickable auf Seite 1 zurück, und die Gesture-Flag am Fenster
  geht verloren → 5 s nach dem nächsten Display-off schließt lipstick die App (4/4, davon 1×
  ganz ohne Keeper). Beim Schließen (closeClient) gibt es zusätzlich einen SIGABRT im Teardown
  (schon am 06.12. im Journal sichtbar; Folgefehler).
- Keeper ist entlastet: `invoker --single-instance` ist auf AsteroidOS ein No-Op (der Booster
  findet den flock unter `$XDG_RUNTIME_DIR/single-instance-locks/usr/lib/asteroid-gpxhike.so/`,
  `raiseProcessWindow` läuft ins Leere, weil lipstick `org.nemomobile.lipstick` nur am System-Bus hat).
- CSD-Titelleiste auch mit Launcher r1 (A/B-Test mit dem Backup) → **kein r2-Regressions**.
- Nebeneffekte fürs Testen: `systemctl --user stop/restart asteroid-gpxhike-keeper` reißt die
  laufende App mit (der invoker liegt in der Keeper-Cgroup → mapplauncherd terminiert sie bei
  Socket-Verlust). Keeper-Start und Display-on nicht zu dicht hintereinander (D-Bus-Abo-Race).
- Nächster Ansatz: Qt-Wayland-Client (`qwaylandxdgsurface.cpp`, `createDecoration()`) und das
  hwcomposer-EGL beim Display-off („queue … destroyed while proxies still attached") ansehen;
  ggf. `Qt.FramelessWindowHint` setzen und LayerStack/Flickable-Zustand nach Resize prüfen;
  moWerk-Korpus nach „window state after display on" befragen.

### GPS-Regression nach Reboot — Ursache gefunden + reboot-stabiler Fix ✅
- Symptom: Provider hing bei „Initialising GPS interface" (logcat `mtk_daemon_send … hal2mnld …
  Permission denied`), die D-Bus-Aktivierung lief in den 120-s-Timeout, die App meldete
  `PositionSource error` — nach dem Reboot um 13:23.
- Ursache: AsteroidOS' hybris-`/init.rc` enthält `mkdir /data/ 0770 root root` und
  `mkdir /data/gps_mnl/ 0770 root root` → der Android-init (`android-init.service`) setzt Owner
  und Modus **bei jedem Boot** zurück. Die postinst-Fixes vom 05.12. sind damit NICHT
  reboot-stabil (die damalige Annahme war falsch). **Uhr 2 ist nach jedem Reboot genauso betroffen.**
- Fix auf Uhr 1: `/etc/systemd/system/geoclue-hybris-gpsperms.service` (enabled):
  `After=android-init.service`, wartet auf den Socket `/data/gps_mnl/hal2mnld`, setzt dann
  `chmod o+x /data; chgrp 3003 /data/gps_mnl; chmod 770 /data/gps_mnl`. Ab Provider-Build **r7**
  wird die Unit mitgeliefert (Vorlagen im Workspace-appends-Ordner).
- Ergebnis: „Starting positioning" → „Engine on" → NMEA (`$GPGSV,1,1,0`, `$GLGSV … 67,,,18.3`)
  — Software-Kette wieder wie am 05.12.; das RF-Problem (0 GPS-Sats) bleibt.

### EPO/AGPS für den MT2601 ✅
- Lade-Pfad (mnld-/`gps.pike.so`-Strings + logcat bewiesen): **`/data/misc/gps/EPO.DAT`**, gelesen
  bei jedem GPS-Session-Start (`mtk_gps_epo_file_time_hal`). Test: 1-Byte-Datei → „Get EPO file
  start time error"; gültige Datei → kein Fehler, Datei bleibt unverändert. Der Polar-HAL kopiert
  zusätzlich `/data/data/fi.polar.polarflow/files/EPOHAL.DAT` → EPO.DAT (Polar-Flow-App, unter
  AsteroidOS nicht vorhanden); sein eigener Download von `sproutepo.mediatek.com/EPO_GR_7.DAT`
  ist tot („Update EPOHAL.DAT error", harmlos). Weitere Pfade: `mnl.prop` (Keys `EPO_enabled`,
  `EPO_priority`, `BEE_*`, `SUPL*`), `mtkgps.dat`, `ARC.BIN`, `BEE.BIN` — mnld legt sie jetzt dort
  ab (vorher fehlte das Verzeichnis `/data/misc/gps` komplett).
- Quelle: `https://epodownload.mediatek.com/EPO.DAT` (30 Tage, 276 480 B = 30×4×2304, täglich neu,
  ETag = MD5). Gefunden in AsteroidOS/meta-smartwatch **PR #382** (mooneye/TicWatch E/S, gleicher
  MT2601: Paket `mooneye-gps` mit `mtk-gps-epo`). Die alten URLs `…/EPO;file=EPO.BIN` liefern 403.
- Installiert: `/data/misc/gps` (0755 root:root), `EPO.DAT` 0644 root:root (md5 37e82f54…, Stand
  07.12.), `/usr/bin/mtk-gps-epo` + `mtk-gps-epo.service/.timer` (enabled; lädt nur bei > 3 Tage
  altem Stand; an BusyBox-wget angepasst: kein `-t`). Die Uhr war offline → der Timer holt beim
  nächsten WLAN-Kontakt. Opt-out: `mtk-gps-epo disable`. Das Xtra-Interface des Providers
  initialisiert nur (keine Downloads) — kein Überschreibungsrisiko; `XTRA_DISABLED` kennt unser
  Provider nicht (erst im Upstream-PR).
- Quellcode-Stand: `main.qml` hat jetzt die Qt6-Syntax für `Connections` (keine Deprecation-Warnung
  mehr, Rezept PR r2) — **noch nicht gebaut**; auf Uhr 1 läuft 1.1.2-r1 (Warnung ist harmlos).

## ✅ GPS-Debugging abgeschlossen (05.12.2026)

Der Provider `geoclue-hybris` crashte/hängte ursächlich an **fünf** gestaffelten
Hürden — alle genommen:

1. **setgroups-EPERM → abort** (Backend-Konstruktor): Patch 0001 macht den
   Fehler toleriert (qWarning statt qFatal).
2. **/dev/gps: crw------- root root** — ceres darf nicht lesen. Fix: udev-Regel
   `/etc/udev/rules.d/99-gps.rules`: `KERNEL=="gps", MODE="0660", GROUP="gps"`
   (ceres ist in Gruppe gps ✓).
3. **mnld-Socket `/data/gps_mnl/hal2mnld`: root:3003 0640** — Android-AID 3003
   existierte nicht. Fix: Gruppe `android-inet` mit gid 3003 anlegen + ceres
   hinzufügen (`groupadd -g 3003 android-inet; usermod -aG android-inet ceres`)
   → danach Reboot nötig (Gruppen werden beim Login gesetzt!).
4. **Verzeichnis `/data/gps_mnl`: root:root 0770** — ceres kann den Socket nicht
   erreichen. Fix: `chgrp android-inet /data/gps_mnl && chmod 770 /data/gps_mnl`.
5. **`/data: drwxrwx---`** — ceres kann den Pfad nicht passieren. Fix:
   `chmod o+x /data`.

Zusätzlich im Provider-Paket (bbappend `geoclue-provider-hybris-hal`, PR r5):
- **suid-Variante verworfen**: Qt/libdbus verweigert die Session-Bus-Verbindung
  für per suid gestartete Prozesse (AT_SECURE) — nachgewiesen via
  `uid=1000 euid=1000 connected=0` (mit suid) vs. `connected=1` (ohne).
- Stattdessen läuft der Provider komplett als ceres mit obigen Rechten.
- Patches: 0001 setgroups-Toleranz, 0002 optionaler `seteuid(0)` um die HAL-Init
  (funktioniert auch ohne suid weiter), 0003 früher euid-Drop vor DBus-Connect
  (mit uid/euid/connected-Diagnose-Log).
- Unit ohne Sandbox-Flags (ProtectSystem etc. ⇒ NoNewPrivileges killt suid;
  auf 3.10-Kernen kein userns verfügbar).

**WICHTIG für Neuaufsetzen:** Die Schritte 2–5 sind aktuell manuell auf der Uhr
gesetzt (reboot-stabil, aber nicht paketiert). TODO: als postinst/udev-Regel im
Provider-bbappend einbauen (groupadd/usermod/chmod + Rules-Datei installieren).
**Korrektur 08.12.:** NICHT reboot-stabil — der hybris-init setzt /data und /data/gps_mnl
bei jedem Boot zurück; die Unit `geoclue-hybris-gpsperms.service` (Provider-bbappend r7)
löst das, siehe Abschnitt „GPS-Regression nach Reboot".

**Bekanntes offenes Detail:** gps_mtk loggt `epoll_ctl ... Operation not
permitted` im gps_state_thread (control_fd) — Service läuft trotzdem.

## 🔬 GPS-Debugging Runde 2 (05.12.2026, nach Praxistest ohne Fix)

Befund: Provider startet+initialisiert, **aber das GPS-Chip wird nie
eingeschaltet** (dmesg: nur `GPS_close: WMT turn off GPS`, nie ein „turn on";
mnld-Logcat: `mnl2agps_gps_init`/`-close`, aber kein gps_start). → Das Problem
liegt in der **Start-Kette** (Master→Provider→HAL `gps_start`), nicht mehr bei
den Rechten. Pike-Wiki bestätigt GPS=good; asteroid-rag bestätigt GPS works
auf pike (moWerk).

Nächste Schritte (laufen):
- Patch 0004 (bbappend): Provider-Debug-Logging (`geoclue.provider.*=true`)
  → Journal zeigt AddReference/startPositioningIfNeeded-Aufrufe.
- Isolationstest mit offizieller `asteroid-gps-test`-App (gleiche Kette,
  ohne unsere App) → unterscheidet App-Problem vs. Kette-Problem.
- Verdacht: geoclue-master referenziert den hybris-Provider nicht /
  wählt ihn nicht, oder `AddReference` kommt nie an (vgl. Korpus-Eintrag
  geoclue1_location_stack: Add/RemoveReference waren upstream TODO-no-ops;
  meta-asteroid-Patch 0002-master-fix-provider-reference-leak-and-cold-start
  ist im Geoclue-Build aktiv — prüfen ob er AddReference repariert).

## ✅ Watchface-Problem gelöst: Keeper-Daemon

Ursache: `compositor.qml` schließt die Top-App 5 s nach Display-off
(`delayTimer` → `closeClientForWindowId`); die App wird komplett beendet.

Lösung (App 1.0.1): `/usr/libexec/gpxhike-keeper` (systemd-User-Service,
enabled via Wants-Symlink) lauscht auf MCE `display_status_ind`; wenn die App
das Resume-Flag `$XDG_RUNTIME_DIR/asteroid-gpxhike.resume` hinterlassen hat
(wird bei laufender Navigation gesetzt), startet er die App bei Display-on
neu — die App lädt dann automatisch den letzten Track (QSettings
`lastTrackPath`) und setzt die Navigation fort.

## 🔬 GPS-Debugging Runde 3 (05.12.2026, Draußen-Test)

**Ergebnis des Draußen-Tests (16:46–16:55, ~9 min):**
- App-Kette lief: resume → startNavigation → PositionSource active →
  Master → Provider „Starting positioning“ → **„Engine on“** → NMEA-Stream ✓
- ABER: `$GPGSV,1,1,0` — **0 Satelliten in Sicht**, GGA-Platzhalter
  (8960N/0E, Quality 0) über die gesamte Zeit draußen.
- `test_gps` (direktes HAL-Tool, ohne geoclue/App) zeigt identisch: NMEA
  läuft, 0 Sats → **die gesamte Software-Kette ist entlastet**; der
  Receiver bekommt kein HF-Signal.
- dmesg beim GPS-Turn-on: Chip an (`GPS_open: WMT turn on GPS OK!`),
  Combo-Patch geladen (`patchver(20180201)`), Receiver konfiguriert.
  Kein Firmware-Fehler sichtbar.

**Offene Hypothesen:**
1. Antennen-/LNA-Pfad (HF) — „wmt_plat_ldo_ctrl: LDO is not used“ im
   Turn-off-Pfad auffällig; Vergleich Stock-Android-DT/Kernel nötig.
2. Hardware (Antennenkontakt dieser Uhr) — Hatte sie unter Stock Wear OS
   je GPS-Fix?
3. Tiefer Kernel-/Firmware-Unterschied zu Stock.

**Gegencheck draußen (ohne App/Stack):** `adb shell /usr/bin/test_gps`
(als root; HAL→mnld→Chip direkt) — GSV 0 dort = Empfangsproblem
unabhängig von geoclue/Qt.

## ✅ App 1.1.1: Satellitenanzeige + erweiterte Diagnose

- NavPage zeigt **„SAT <inView>/<inUse>“** (oben rechts, grün sobald
  inUse>0) und im „Warte auf GPS“-Overlay.
- Logs (journalctl, grep "gpxhike:"): resume-/start-Flow, PositionSource
  active/valid/error, Position-Updates, Satelliten-Zählungen.
- Provider-Debug aktiv (Patch 0004): NMEA-Stream inkl. GSV im Journal.
- Qt6-Pitfall: SatelliteSource hat KEIN satellitesUpdated-Signal; sondern
  onSatellitesInViewChanged/onSatellitesInUseChanged.

## 🔬 GPS Runde 4 (06.12.2026): A/B-Test mit zweiter Pike — Ergebnis: Hardware

- Zweite Pike (Neuzugang) mit frischem Nightly (2.2-nightly, 06.12.) geflasht
  per fastboot (boot + userdata/mmcblk0p13, aus pike machine.conf verifiziert;
  system-Partition mit 512 MB zu klein fürs rootfs).
- GPS-Dist installierte **komplett aus den Paketen** (postinst/udev griffen —
  keine manuellen Schritte mehr nötig), 3 GPX-Tracks aufgelegt, App-Resume
  konfiguriert.
- Draußen-Test: **identisches Muster wie Uhr 1** — Engine on, Patch geladen
  (patchver 20180201), mnld ok, NMEA-Platzhalter, **0 Satelliten**.
- Nutzer-Info: **Uhr 2 hatte auch unter Stock-WearOS kein GPS**.
- Kernel-Analyse: Der AsteroidOS-pike-Kernel ist der originale Google/Polar-
  "android-mediatek-pike-3.10-oreo-wear-dr" + BT-Backports — RF-seitig (WMT,
  mnld-Treiber, DTS) identisch zu Stock. Damit kann ein modellweiter
  AsteroidOS-Kernel-Bug ausgeschlossen werden.
- `wmt_detect_dump_pin_conf: LDO(not defined)` ist Teil der Stock-
  Konfiguration (kein Patch des AsteroidOS-Kernels) — seit Werk so;
  unschädlich für GPS, da Stock-GPS am Werk funktionierte.

**Fazit: Beide Uhren haben einen Defekt im RF-Pfad (Antenne/LNA/Kontakt) —
M600-GPS-Ausfälle sind ein bekanntes Alterungsproblem dieser Modellreihe.
Die Software (App + Provider + Rechte) ist vollständig funktionsfähig und
übertragbar auf eine intakte Uhr.**
**Korrektur 08.12. nachmittags:** FALSCH — Uhr 1 sieht mit EPO.DAT + `/data/misc/gps` 10 GPS-Sats
und hat einen Fix (s. o.); es war ein Kaltstart-Problem ohne EPO/Almanach (mnld hatte kein
Persistenz-Verzeichnis).

## 📦 Apps installiert (06.12.2026): health, map, skedaddle

Fuer Uhr 2 (frisches Nightly) gebaut und als IPKs bereitgestellt
(`C:\Users\Heino\apps-dist` + `install-apps.cmd`):
- **asteroid-health** 0.91 (+ **asteroid-sensorlogd** Backend + mlite)
- **asteroid-map** (Qt6; RDEPENDS qtlocation — IPKs heissen libqt6location6/
  -plugins/-qmlplugins mit Provides qtlocation*; qtlocation + qtsensors
  mussten per `bitbake qtlocation qtsensors` nachgebaut werden)
- **asteroid-skedaddle** 2.0.1 (beroset/asteroid-skedaddle, KEIN Rezept im
  Baum — Workspace-Rezept `recipes/asteroid-skedaddle/asteroid-skedaddle_git.bb`
  angelegt: qt6-cmake, DEPENDS espeak, RDEPENDS espeak (espeak-data ist im
  espeak-Paket enthalten, portaudio-v19 wird mitgezogen), FILES um
  /usr/share/translations ergaenzt (de_DE etc. enthalten!))
- Skedaddle = Outdoor-Exercise-Logger (GPS+GPX+HRM+Sprachansagen via espeak,
  Satellitenanzeige) — passt exakt zu unserem GPS-Stack.

### Nachtrag Installation (06.12.2026)
- portaudio-v19: JACK per Workspace-bbappend raus
  (`appends/portaudio-v19_%.bbappend`: PACKAGECONFIG:remove = "jack"), sonst
  zieht libportaudio2 libjack nach, das auf der Uhr nicht existiert.
- mlite/qtsensors waren bereits identisch im Image → opkg verweigert
  gleiche Versionen ("Refusing to load") — einfach aus der Menge lassen.
- Alle drei Apps verifiziert lauffaehig; sensorlogd enabled (basic.target).
- Bekommeine Kleinigkeit unserer App: beim Start von gpxhike melden
  SelectPage-Zeilen 36/37 einmalig `files of null` (gpxFiles beim ersten
  Frame noch null) — harmlos, TODO: `model: gpxFiles ? gpxFiles.files : []`.

### Nachtrag: Apps auch auf Uhr 1 (06.12.2026)
- Gleiche 13-IPK-Menge installiert; Achtung opkg: iteriert man einzeln,
  scheitern die Apps zunaechst an noch fehlenden Deps — einfach zweite Runde.
- **Postinst-Falle geoclue-provider r6 auf Uhr 1**: `set -e` +
  `groupadd android-inet` schlaegt fehl (Status 9), wenn die Gruppe schon
  existiert (Uhr 1: manuell angelegt; Uhr 2: Postinst legte sie neu an).
  Paket blieb "install ok unpacked". Fix: vor Ort postinst um `|| true`
  ergaenzt + `opkg configure`; bbappend ist jetzt ebenfalls robust
  (`groupadd ... || true`).
- Health/Map/Skedaddle starten und laufen auf Uhr 1 (Voice 1.48.03, SAT aktiv).

## 🖥️ Watchface-Kill vermeiden: Launcher-Patch + App-Flags (06.12.2026)

**Analyse skedaddle:** haelt das Display mit `Nemo.KeepAlive`
`DisplayBlanking { preventBlanking: true }` (MCE-Blanking-Pause) wach — das
schuetzt nur vor dem Timeout-Blanking. Jeder explizite Display-off (z. B.
Handflaeche auf dem Screen) laesst lipsticks `delayTimer` (compositor.qml:
5 s nach DisplayOff -> closeClientForWindowId) ALLE Apps schliessen — auch
skedaddle (GPS-Tracking unterbrochen).

**Fix (3 Teile, gebaut, noch zu installieren):**
1. **asteroid-launcher r2** (Workspace-bbappend + Patch
    `0001-compositor-do-not-close-gesture-overriding-apps.patch`): delayTimer
    schliesst das topmost Window nur noch, wenn es NICHT
    `overridesSystemGestures` gesetzt hat. Solche Apps bleiben resident und
    sind beim Wake sofort wieder da (kein Neustart, keine GPS-Luecke).
    Achtung: compositor.qml liegt im qrc der Launcher-Binary -> volle
    Neu-Kompilierung noetig (IPK liegt bereit).
 2. **asteroid-gpxhike 1.1.2**: `syncOverrides()` setzt das Flag, sobald die
    NavPage offen ist (track != null); Re-Sync via Connections auf
    layerStack.layersChanged, weil LayerStack das Flag selbst umschaltet.
    (Unser alter Keeper bleibt alsFallback aktiv.)
 3. **asteroid-skedaddle r2** (Workspace-Rezept + Patch
    `0001-stay-resident-while-running.patch`): Flag waehrend isRunning &&
    layers.length===0 (im Settings-Layer aus, damit swipe-back funktioniert).

Nebenwirkung (gewollt): waehrend Nav/Run ist swipe-right deaktiviert —
zurueck geht es per Pfeil-Button (gpxhike) bzw. Pause (skedaddle).

IPKs: `C:\Users\Heino\apps-dist` (launcher r2, gpxhike 1.1.2, skedaddle r2).
**Installation nur mit adb-Erreichbarkeit** (Launcher-Tausch!): alte
/usr/bin/asteroid-launcher vorher nach /home/ceres sichern, danach
`systemctl --user -M ceres@ restart asteroid-launcher`.

**Verifikation geplant:** gpxhike-Nav oeffnen -> `dbus-send ... req_display_state_off`
-> 7 s warten -> App-Prozess muss noch leben -> `req_display_state_on` -> App
sofort sichtbar (kein closeClient im Journal).

## Wo liegt was

| Was | Ort |
|---|---|
| App-Quellcode | `/home/heino/asteroidos/apps/asteroid-gpxhike` (dieses Repo) |
| Bitbake-Rezept | `~/asteroidos/asteroid-build/build/workspace/recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb` (qt6-cmake + externalsrc, baut direkt aus dem Repo) |
| Fertiges IPK | `~/asteroidos/asteroid-build/build/tmp/deploy/ipk/armv7vehf-neon/asteroid-gpxhike_1.0.0-r1_armv7vehf-neon.ipk` |
| GPS-Runtime-IPKs | `~/asteroidos/gpxhike-dist/` — kuratierte Installationsmenge (10 IPKs + install.sh + verify.sh) |
| Build-Logs | `/tmp/gpxhike-build*.log` (flüchtig) |
| Logik-Tests | `tests/gpxtest.qml` (55 Checks, headless via SDK-`qml`, siehe README) |
| UI-Smoke-Test | `tests/host/run.sh` (echtes QML gegen Stub-Module, 69 Checks, ~45 s) |
| AsteroidOS-Wissenskorpus | `~/asteroidos/asteroid-rag` (Clone von github.com/moWerk/asteroid-rag, s. unten) |
| GPS-Rechte-Unit (reboot-stabil) | Uhr: `/etc/systemd/system/geoclue-hybris-gpsperms.service`; Vorlage: `~/asteroidos/asteroid-build/build/workspace/appends/geoclue-provider-hybris-hal/` (Provider-bbappend r7) |
| EPO (AGPS) | Uhr: `/data/misc/gps/EPO.DAT` + `/usr/bin/mtk-gps-epo` (+ `.service/.timer`); Vorlagen im selben appends-Ordner; Upstream: AsteroidOS/meta-smartwatch PR #382 |
| Uhren-Screenshots | `C:\Users\Heino\gpxhike-shots` (lipstick `saveScreenshot`, 240×240) |

## Aktueller Zustand (verifiziert am 04.12.2026)

1. **Bitbake-Build grün** (MACHINE=pike, 3045 Tasks): C++ kompiliert,
   alle QML/JS per **qmlcachegen vorkompiliert** (keine Warnungen),
   Desktop-File + `asteroid-gpxhike.de.qm` korrekt generiert.
2. **IPK-Inhalt geprüft**: `/usr/bin/asteroid-gpxhike` (invoker-Runscript),
   `/usr/lib/asteroid-gpxhike.so` (PREFIX "" — umgeht den lib*.so-Packing-Bug),
   Desktop-File mit `Name=GPX Hike` + `Name[de]=GPX-Wanderung`, Übersetzung.
3. **IPK-Depends**: qtpositioning, qtpositioning-qmlplugins,
   qtpositioning-geoclue, geoclue, asteroid-icons-ion, asteroid-machine-config,
   qtbase, qtdeclarative, libasteroidapp6.
4. **Logik-Tests: 23/23 PASSED** (Parsing, Punkt-auf-Strecke-Distanz,
   Segment-Clamping, Mehrsegment-Auswahl, Overview, Formatierung, Randfälle).

## Noch offen (nächste Session)

- [x] Installation auf der Uhr (05.12.2026 per adb, siehe oben)
- [x] 1.1.2 + Launcher r2 auf Uhr 1 (08.12.2026) — Praxistest durch Nutzer steht aus
- [ ] **Wake-Problem (Keep-resident):** Fenster nach Display-on verstellt (CSD + erste
      Seite), lipstick killt beim nächsten Display-off — Analyse Qt-Wayland/hwcomposer-EGL,
      bis dahin ist „App bleibt über Wake hinaus" NICHT gegeben (der Keeper-Relaunch startet
      die App danach über das Resume-Flag neu, GPS-Lücke von ein paar Sekunden).
      Stand 1.4.2: der Keeper-Relaunch ist sauber (nur nach lipstick-Kill im Display-aus, +1 s verzögert);
      am Handgelenk prüfen, ob der legitime Relaunch noch den CSD-Rahmen zeigt.
- [x] **1.4.2-r3 auf Uhr 1 installiert** (11.12.; Keeper kein Boot-Dienst mehr, beide Enable-Symlinks weg,
      Gerätetest-Pfade im Journal bestätigt — siehe Abschnitt 1.4.2 oben).
- [ ] **Uhr 2:** GPS-Rechte-Unit + EPO ebenfalls aufspielen (nach Reboot sonst GPS tot):
      `/etc/systemd/system/geoclue-hybris-gpsperms.service` + `/usr/bin/mtk-gps-epo*` +
      `/data/misc/gps/EPO.DAT` (Dateien liegen auf Uhr 1 bzw. im appends-Ordner).
- [ ] Provider-bbappend r7 bauen (`bitbake geoclue-provider-hybris-hal`) und als IPK ausrollen,
      dann ist die Rechte-Frage paketiert; gpxhike 1.1.2-r2 (Connections-Fix) mitbauen.
- [x] Provider r8 + gpxhike 1.2.0-r2 gebaut und auf Uhr 1 installiert (08.12. abend).
- [x] **1.3.0-r3 auf Uhr 1 installiert** (10.12., per adb; Ladelog ohne QML-Fehler, Stale-Fix-
      Verwurf und GPS an/aus im Journal/dmesg bestätigt). Praxistest draußen weiter offen:
      Vibration (zwei mal mittellang), Treppenlayout der rechten Spalte, Alarm-Logik am Track,
      Strommessung ohne USB (bei USB suspendiert die Uhr nicht).
- [x] **1.4.0-r12 auf Uhr 1 installiert** (10.12. spät; Ladelog sauber, `round = false` erkannt).
- [ ] **Praxistest 1.4.0 am Handgelenk (Nutzer):** Wisch vom rechten Rand nach links öffnet die
      Statistikseite (im Journal: `gpxhike: opening the statistics page` / `layers = 2`), zurück per
      Wisch nach rechts; Statusblock in der Ecke lesbar (16 px); Punkt-/Höhenfarben; Zoom-Button unten
      links (Icon ⊖/⊕ verständlich?); Restzeit-Plausibilität draußen. Injektionstest per sendevent
      lieferte kein Log — falls der Wisch nicht greift: `borderGestureWidth` 0.1 (24 px) am rechten
      Rand, lipstick-Kompositor akzeptiert die rechte Kante nicht (Quelle geprüft), also App-Seite.
      Nutzer-Rückmeldung zu 1.3.0: Vibrationsalarm ok, Akku „etwas besser“.
- [ ] Akku-Option „GPS bei Display-aus pausieren" (Schalter in der Trackliste) — nur auf
      Wunsch des Nutzers; bisher: adaptives Intervall 1 s/5 s.
- [ ] GPX-Track pushen + GPS-Praxistest draußen:
      `adb push track.gpx /home/ceres/gpx/` (Windows-adb oder WSL-Interop).
- [ ] Rückmeldung verarbeiten: erster GPS-Fix dauert ggf. Minuten (drinnen
      teils gar nicht — Fehlerfall zeigt „GPS-Quelle nicht verfügbar").
- [ ] Danach ggf.: Kompassrotation der Karte, Genauigkeitsanzeige, Aufzeichnung
      des gelaufenen Wegs („verbleibende Distanz bis Ziel" entlang des Tracks ist seit 1.4.0
      auf der Statistikseite).

## Installations-Menge (Stand 05.12.2026, Schließung per verify.sh gegen die echte Uhren-Liste geprüft)

`~/asteroidos/gpxhike-dist/` enthält genau: asteroid-gpxhike, qtpositioning,
qtpositioning-qmlplugins, qtpositioning-geoclue, qtpositioning-plugins,
libqt6serialport6, geoclue, libglib-2.0-utils (Provides: glib-2.0-utils!),
geoclue-provider-hybris-hal, libqofono-qt6-0, libqofonoext-qt6-1
(dazu install.sh, install-windows.cmd, verify.sh, watch-packages.txt).
Nicht im Nightly-Image und daher zusätzlich nötig: glib-2.0-utils,
libqofono-qt6-0, libqofonoext-qt6-1 (+ libqt6serialport6 für
qtpositioning-plugins).
Neu bauen bei Bedarf:
`bitbake asteroid-gpxhike glib-2.0 libqofono qofonoext qtserialport qtpositioning qtpositioning-geoclue geoclue geoclue-provider-hybris-hal`

## Gelöste Fallstricke (bitte merken)

1. `main.cpp` braucht `#include <QQmlContext>` (sonst incomplete-type-Fehler).
2. `generate-desktop.sh`-Pipeline: `.desktop.template` **muss mit Newline
   enden**; die `.ts` darf **kein `sourcelanguage`-Attribut** haben
   (sonst `Name[de\nen]=…` und `…Color=#031b20Name=…`).
3. `qtpositioning-qmlplugins` ist nur *Recommends* von `qtpositioning`
   → explizit in RDEPENDS (QtPositioning-QML-Import!).
4. externalsrc: `do_compile` hasht den Quellbaum (QML/C++/JS-Änderungen
   greifen automatisch), `do_configure` nur CONFIGURE_FILES
   (CMakeLists.txt) → Änderungen **nur** an `.desktop.template`/`i18n/`
   erfordern vorher `bitbake -c clean asteroid-gpxhike`.
5. Host-Logiktest mit SDK-`qml`: braucht `QT_PLUGIN_PATH`/`QML2_IMPORT_PATH`/
   `QT_QPA_PLATFORM=offscreen` + Stub für das im SDK fehlende `libGLESv2.so.2`
   (liegt in `/tmp/qt-gl`, bei Bedarf neu erzeugen — siehe tests/gpxtest.qml-Kopf).
6. opkg-Installation auf der Uhr: **nie** `-dev`/`-dbg`/`-src`-Pakete mit
   installieren (unlösbare Deps wie qtbase-dev blockieren den Solver komplett)
   und die Runtime-Kette vollständig mitliefern — das Nightly enthält weder
   `glib-2.0-utils` (Paketname auf der Uhr heißt es via `Provides` des
   oe-core-Pakets **libglib-2.0-utils**!) noch `libqofono-qt6-0` noch
   `libqofonoext-qt6-1`. Die geprüfte Menge + Skripte liegen in
   `~/asteroidos/gpxhike-dist/` (install.sh, verify.sh + echte
   Uhren-Paketliste watch-packages.txt).
7. Der opkg-Solver zeigt pro Paket nur **eine** unmet dependency an
   (Zwiebelprinzip!) — nicht iterativ raten, sondern die echte Liste
   `adb shell opkg list-installed` ziehen und offline gegen alle
   control-Depends rechnen (macht verify.sh mit watch-packages.txt).
8. Umgebung hier: Build läuft in **WSL2** (Ubuntu 26.04) → WSL sieht KEINE
   USB-Geräte. Die Uhr wird über das **Windows-adb per Interop** gesteuert:
   `/mnt/c/platform-tools-latest-windows/platform-tools/adb.exe`
   (Ausgaben mit `tr -d '\r'` säubern). Dist liegt zusätzlich unter
   `C:\Users\Heino\gpxhike-dist` (inkl. install-windows.cmd).
9. Journal per adb: `journalctl --user -M ceres@` geht **nicht** (kein machined). Als root:
   `XDG_RUNTIME_DIR=/run/user/1000 journalctl --user --no-pager` oder nach `_PID=`/`_COMM=`
   filtern (die App läuft unter `_COMM=gpxhike-keeper`, weil der Booster den Namen setzt).
   mnld/gps.pike.so-Meldungen („Get EPO file start time error", …) stehen nur im Android-logcat:
   `/system/bin/logcat -d` (logd läuft unter hybris).
10. Per `su ceres -c` gestartete Prozesse werden beim Ende der su-Session von systemd gekillt
   (session-scope) — Apps zum Testen nur per Keeper oder `systemd-run --user --unit=…` starten.
   `systemctl --user` geht per `su ceres -c "export XDG_RUNTIME_DIR=/run/user/1000
   DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus; systemctl --user …"`.
11. BusyBox auf der Uhr: `head -n N` (nicht `-N`), kein `timeout`, `wget` ohne `-t`; Screenshots per
   `dbus-send --system --dest=org.nemomobile.lipstick /org/nemomobile/lipstick/screenshot
   org.nemomobile.lipstick.saveScreenshot string:/tmp/x.png`; `adb.exe pull` nur mit
   Windows-Pfaden (ins Zielverzeichnis cd'n und relative Namen verwenden).
12. `systemctl --user stop/restart asteroid-gpxhike-keeper` beendet auch die laufende App
   (invoker in der Keeper-Cgroup → mapplauncherd terminiert die geboostete App bei Socket-Verlust).
13. App-Teststart ohne UI: `su ceres -c "export XDG_RUNTIME_DIR=/run/user/1000
   DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus; systemd-run --user --unit=gpxhike-check
   --collect /usr/bin/asteroid-gpxhike"` (`--collect` räumt die transiente Unit auf), Stop per
   `systemctl --user stop gpxhike-check.service`. Der Warm-Booster lädt das neue `.so` (kein
   App-Restart nötig). Wird die App so beendet, bleibt ein gesetztes Resume-Flag liegen →
   `rm /run/user/1000/asteroid-gpxhike.resume` (seit 1.4.2 räumt der Keeper das Flag selbst auf, wenn
   die App bei Display-an endet; der Keeper läuft nur noch, nachdem die App ihn gestartet hat).
   Mit Resume-Flag + `lastTrackPath` startet die App direkt in der Navigation
   (guter Testpfad, GPS geht an — drinnen kommt `PositionSource error = 4` = UpdateTimeout).
14. QML-Property-Namen dürfen nicht mit einem Großbuchstaben beginnen (`RESTORE_MAX_AGE_MS` →
    „Property names cannot begin with an upper case letter“); JS-Bibliotheken brauchen exakt
    `.pragma library` (ein Tippfehler `.prag` meldet der QML-Parser als „Syntax error“ an der
   Pragma-Zeile, nicht am Ende).
15. Jede Seite, die per `layerStack.push()` geöffnet wird, muss `property int depth` und
    `property var pop` deklarieren (der echte LayerStack setzt sie als Initial Properties, sonst
    „Setting initial properties failed“; der Host-Stub wirft deshalb). In Tests ist die Karte nicht
    mehr `navPage().children[0]` (der BorderGestureArea liegt davor), sondern per Eigenschaft
    `repaintEnabled` zu finden.
16. `Behavior on viewRadius` animiert auch Zuweisungen aus dem Test (700 ms): Werte erst im
    nächsten Schritt (≥ 1 s) prüfen. Aufeinanderfolgende Test-Fixes brauchen ≥ 800 ms Abstand
    (App-Drossel 1 s − 200 ms Toleranz) und unterschiedliche Koordinaten (identische Fixes werden
    übersprungen). Der Testtrack verläuft nach Norden — ein „neben dem Track“-Offset muss in
    Länge (Ost/West) erfolgen. `font.pixelSize` ist int (15,6 → 16).
17. `tests/host/run.sh` kopiert `src/qml/*` per Glob: neue QML/JS-Dateien müssen zusätzlich in
    `src/CMakeLists.txt` (qml_module) stehen, sonst fehlen sie im IPK.
18. **Die Pike ist eckig:** `DeviceSpecs.hasRoundScreen` = false (machine.conf ohne `Display/ROUND`),
   Framebuffer-Modus 240×240. Rundungs-Zweige im QML laufen auf der Uhr nicht; „der Kreis“ des
    Nutzers ist die dunkle Karten-Scheibe des TrackCanvas. Beim Layout immer beide Zweige denken.
19. **QML-Datei mit `Nemo.Mce`-Typen:** auf der Pike `WallClock is not a type`, wenn die Datei sonst
    nur QML-Datei-Module importiert — mit zusätzlichem `import org.asteroid.utils` (oder anderem
    Plugin-Modul) kompiliert sie (r7+). Ursache nicht geklärt (qmlcachegen `--bare`?). DEPENDS um
    `mce-qt6 libngf-qt` ergänzt (schadet nicht, allein keine Abhilfe).
20. Touch-Injektion `/system/bin/sendevent /dev/input/event1` (MT-B: 3 47 Slot, 3 57 Tracking-Id,
    3 48/3a Major/Pressure, 3 53/36 X/Y 0–240, 1 330 BTN_TOUCH, 0 0 0 SYN): Kernel nimmt an, aber
    kein Effekt in der App beobachtet; Display-Timeout ~5 s nach `req_display_state_on` beachten.
    Kein `pkill`/`timeout` auf der Uhr. `saveScreenshot` zeigt nur den ersten Client-Frame.
21. `systemd-run --unit=gpxhike-check` schlägt fehl, wenn die alte Unit noch läuft („already exists“)
    → vorher `systemctl --user stop`; der Keeper relauncht die App bei Display-on mit Resume-Flag
    auch dann, wenn eine per systemd-run gestartete Instanz läuft (zwei Instanzen possible).
22. **Qt 6 `PositionSource.sourceError`-Enum:** `AccessError 0, ClosedError 1, UnknownSourceError 2,
   NoError 3, UpdateTimeoutError 4` (andere Reihenfolge als Qt 5!). 4 ist „noch kein Fix“, kein
   Fehlerbild. QML-Stub-Typen für Host-Tests können keine Typ-Enums → Konstanten per sed ersetzen
   (tests/host/run.sh).

23. **Keeper ist seit 1.4.2 kein Boot-Dienst mehr** (`systemctl --user is-enabled` = static). Testen nur so:
    App mit Resume-Flag + `lastTrackPath` starten (Pitfall 13) → die App startet den Keeper und verbindet sich
    (Journal `starting asteroid-gpxhike-keeper`, `app connected ( 1 )`, `connected to gpxhike-keeper`).
    `systemctl --user start asteroid-gpxhike-keeper` von Hand beendet sich nach 10 s (Exit 0). Nie wieder
    `systemctl --user enable` — der zweite Symlink in `~/.config/systemd/user/default.target.wants/`
    (05.12.) hat den Boot-Start neben dem Paket-Symlink aufrechterhalten.
24. **MCE per D-Bus für ceres:** `get_display_state` gibt es nicht (UnknownMethod), die Methode heißt
    `get_display_status` („on“/„dim“/„off“) und ist das einzige erlaubte MCE-Request; `display_status_ind`
    (String) kommt an. `req_display_state_on` direkt nach Display-aus wird von MCE oft ignoriert → nach dem
    Wecken immer `get_display_status` abfragen, bevor man auf „Display-an“ testet. `dbus-monitor` in eine
    Datei umgeleitet verliert gepufferte Signale (stdio-Blockpuffer) — kein Beweis für „kein Signal“.
25. **`systemctl --user` aus einem postinst (root):** „Failed to connect to user scope bus … Operation not
    permitted“; `-M ceres@` geht nicht (kein machined). Nur per `su ceres -c "export XDG_RUNTIME_DIR=…
    DBUS_SESSION_BUS_ADDRESS=…; systemctl --user …"` (Rezept postinst, alles `|| true`).
26. **Relaunch-App liegt in der Keeper-Cgroup** (`QProcess::startDetached` des invoker): `systemctl --user stop
    asteroid-gpxhike-keeper` beendet sie mit (wie Pitfall 12). Der Keeper exitet deshalb nur nach dem
    Verbindungsabbruch der App; kein `stop` aus der App heraus. Falls künftig nötig: `systemd-run --user
    --unit=… --collect /usr/bin/asteroid-gpxhike` (Pitfall 13) statt startDetached.

27. **QML `property int` für `Date.now()`**: 1.79e12 passt nicht in 32 Bit → Überlauf, Vergleiche laufen ins Leere
    (der Lückenfilter „funktionierte“ im Smoke-Test dadurch nie). Zeitstempel immer `property real`.
28. **App-Start nah nach einem D-Bus-Wecken** (< ~5 s): Fenster verliert das Gesture-Override-Flag und lipstick
    killt sie beim nächsten Display-aus (Wake-Problem). Für Keep-resident-Tests: Wecken, Status prüfen,
    ≥ 5 s warten, dann starten. Start bei Display-aus: lipstick killt nach ≤ 5 s (delayTimer läuft schon).
29. **Zwei App-Instanzen per systemd-run bei laufender (Relaunch-)Instanz**: lipstick schließt die alte beim
    `onWindowAdded` der neuen → Keeper sieht „app gone“, evtl. mit Display-aus → Relaunch einer dritten Instanz.
    Vor Tests immer `ps | grep asteroid-gpxhike.so` und Keeper-Zustand prüfen.
30. `satellitesInView`/`satellitesInUse` des geoclue-Plugins: **leere Liste ≠ 0 Satelliten** — das Plugin
    emittiert sie bei `requestUpdateTimeout` (kein Update im Intervall) und in den ersten Sekunden nach
    `start()`; nach vielen start/stop-Zyklen `error = 0` (AccessError). Quelle deshalb nie toggeln.

31. **MTK-HAL `used_in_fix_mask` ist unzuverlässig** (0–2 „in use“ bei 11 in view und 1–2 m Genauigkeit):
    „Satelliten in Use“ nie als Fix-/Empfangskriterium verwenden, nur die Genauigkeit des Fixes (`fixReliable`).
    `pkill -f adb.exe` in der WSL-Shell killt die eigene Shell (Kommandozeile enthält das Muster) → adb hängt
    scheinend; adb-Commands immer mit `timeout`.
32. **„Kein Empfang“ heißt: keine Fixes mehr** — der Empfänger liefert drinnen einfach nichts nach, und die
    Sat-Listen („in view“) laufen weiter. Ein letzter Fix bleibt ohne Altersprüfung für immer „reliable“ →
    Anzeige grün. Jede „aktueller Fix“-Aussage braucht ein Ablaufdatum (Timer; `Date.now()` in einem Binding
    allein reicht nicht) — und das Ablaufdatum muss über dem langsamen GPS-Takt liegen (10 s bei Display-aus).
    Edit-Skripte mit `"""`-Strings durch JSON + Heredoc: Anführungszeichen werden doppelt escapet → für
    zitatreiche Änderungen den Editor direkt nehmen.

## GPS-Kette (Wichtig!)

Das offizielle pike-Nightly enthält **keine** GPS-Pakete — die App bringt die
Kette selbst mit (RDEPENDS). App nutzt `PositionSource { name: "geoclue" }`
(beroset-Plugin, Key „geoclue" per plugin.json verifiziert) auf geoclue 0.12.99
+ geoclue-provider-hybris-hal (HAL-GNSS über libhybris).

Hinweis aus dem moWerk-Wissenskorpus: geoclue1 0.12.99 hatte einen
Provider-Referenz-Leak (GNSS blieb an / Cold-Start-Bug). Genau dafür trägt das
distro-Rezept Patch `0002-master-fix-provider-reference-leak-and-cold-start.patch`
— den haben wir mitgebaut. Damit sollte das GNSS beim Pausieren/Schließen der
App tatsächlich abschalten (wichtig für den Akku-Spar-Modus der App).

## Nachschlagewerk

`~/asteroidos/asteroid-rag` — kuratiertes AsteroidOS-Ingenieurswissen als JSON
(von Timo Könnecke/moWerk, AsteroidOS-Maintainer). Relevante Dateien:
`qml_patterns.json` (Qt6-Migration, Komponenten-Muster),
`platform_and_build.json` (Yocto/Flashen/geoclue-Stack),
`recipe_style_guide.json` (Bitbake-Konventionen),
`visual_design_guide.json` (Design-Sprache), `pike_ble_arc.json` (Polar M600)
und `20260414_device_db_final.json` (Gerätedatenbank). Vor größeren Umbauten
zuerst dort nachschlagen.