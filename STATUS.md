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
| GPS-Runtime-IPKs | gleicher Ordner: `qtpositioning_`, `qtpositioning-qmlplugins_`, `qtpositioning-geoclue_`, `geoclue_`, `geoclue-provider-hybris-hal_` |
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

- [ ] Installation + GPS-Praxistest auf der M600 (User) — erste Befehle:
      siehe README.md „Wichtig: GPS-Voraussetzungen" (IPKs installieren, Reboot,
      `adb push track.gpx /home/ceres/gpx/`).
- [ ] Rückmeldung verarbeiten: erster GPS-Fix dauert ggf. Minuten (drinnen
      teils gar nicht — Fehlerfall zeigt „GPS-Quelle nicht verfügbar").
- [ ] Falls opkg die RDEPENDS lokal nicht auflöst: IPKs gemeinsam in einem
      `ipkg install`-Aufruf übergeben oder Kette via IMAGE_INSTALL ins Image.
- [ ] Ideen für später: Kartenrotation per Kompass (Sensorfw), Anzeige der
      GPS-Genauigkeit, Aufzeichnung des gelaufenen Wegs, „verbleibende
      Distanz bis Ziel" entlang des Tracks.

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