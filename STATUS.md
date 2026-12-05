# Projektstatus asteroid-gpxhike

> Stand: 04.12.2026 — **fertig gebaut & verifiziert, wartet auf Praxistest auf der Uhr.**
> Diese Datei ist der Anknüpfungspunkt für spätere Sessions (analog zu
> BUILDSTATUS.md im Hello-World-Projekt).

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

- [ ] Installation + GPS-Praxistest auf der M600 (User) — jetzt über die
      **kuratierte Dist** `~/asteroidos/gpxhike-dist/` (läuft komplett über
      **adb**, kein ssh nötig): `cd ~/asteroidos/gpxhike-dist && ./install.sh`
      auf dem Rechner mit adb ausführen → `adb reboot` →
      `adb push track.gpx /home/ceres/gpx/`.
- [ ] Rückmeldung verarbeiten: erster GPS-Fix dauert ggf. Minuten (drinnen
      teils gar nicht — Fehlerfall zeigt „GPS-Quelle nicht verfügbar").
- [ ] Danach ggf.: Kompassrotation der Karte, Genauigkeitsanzeige, Aufzeichnung
      des gelaufenen Wegs, „verbleibende Distanz bis Ziel" entlang des Tracks.

## Installations-Menge (Stand 05.12.2026, Schließung per verify.sh geprüft)

`~/asteroidos/gpxhike-dist/` enthält genau: asteroid-gpxhike, qtpositioning,
qtpositioning-qmlplugins, qtpositioning-geoclue, qtpositioning-plugins,
libqt6serialport6, geoclue, libglib-2.0-utils (Provides: glib-2.0-utils!),
geoclue-provider-hybris-hal, libqofono-qt6-0.
Nicht im Nightly-Image und daher zusätzlich nötig: glib-2.0-utils,
libqofono-qt6-0 (+ libqt6serialport6 für qtpositioning-plugins).
Auf der Uhr nachweislich vorhanden (laut opkg-Solver + Image): libc6, dbus,
dbus-glib, glib, libxml2, qtbase, qtdeclarative, libhybris,
libconnman-qt6-1, libqofonoext-qt6-1, libffi8, libudev1, …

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
   oe-core-Pakets **libglib-2.0-utils**!) noch `libqofono-qt6-0`. Die geprüfte
   Menge + Skripte liegen in `~/asteroidos/gpxhike-dist/` (install.sh,
   verify.sh — letzteres validiert die Abhängigkeits-Schließung gegen die
   nachweislich vorhandenen Uhr-Pakete).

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