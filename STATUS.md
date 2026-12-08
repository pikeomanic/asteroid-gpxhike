# Projektstatus asteroid-gpxhike

> Stand: 08.12.2026 (abend) — **1.2.0 auf Uhr 1: Pfeilspitze am nächsten Trackpunkt zeigt in
> Gehrichtung; Akku-Maßnahmen umgesetzt (NMEA-Debug-Flut aus, adaptives GPS 1 s/5 s, Logging
> gedrosselt, Zoom-Repaints gedrosselt). GPS-Fix bestätigt (s. u.), Provider r8.**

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
| Logik-Tests | `tests/gpxtest.qml` (23 Checks, headless via SDK-`qml`, siehe README) |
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
- [ ] **Uhr 2:** GPS-Rechte-Unit + EPO ebenfalls aufspielen (nach Reboot sonst GPS tot):
      `/etc/systemd/system/geoclue-hybris-gpsperms.service` + `/usr/bin/mtk-gps-epo*` +
      `/data/misc/gps/EPO.DAT` (Dateien liegen auf Uhr 1 bzw. im appends-Ordner).
- [ ] Provider-bbappend r7 bauen (`bitbake geoclue-provider-hybris-hal`) und als IPK ausrollen,
      dann ist die Rechte-Frage paketiert; gpxhike 1.1.2-r2 (Connections-Fix) mitbauen.
- [x] Provider r8 + gpxhike 1.2.0-r2 gebaut und auf Uhr 1 installiert (08.12. abend).
- [ ] Akku-Option „GPS bei Display-aus pausieren" (Schalter in der Trackliste) — nur auf
      Wunsch des Nutzers; bisher: adaptives Intervall 1 s/5 s.
- [ ] GPX-Track pushen + GPS-Praxistest draußen:
      `adb push track.gpx /home/ceres/gpx/` (Windows-adb oder WSL-Interop).
- [ ] Rückmeldung verarbeiten: erster GPS-Fix dauert ggf. Minuten (drinnen
      teils gar nicht — Fehlerfall zeigt „GPS-Quelle nicht verfügbar").
- [ ] Danach ggf.: Kompassrotation der Karte, Genauigkeitsanzeige, Aufzeichnung
      des gelaufenen Wegs, „verbleibende Distanz bis Ziel" entlang des Tracks.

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