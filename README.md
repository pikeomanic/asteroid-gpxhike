# asteroid-gpxhike

Wander-Navigation entlang eines GPX-Tracks für **AsteroidOS** (Qt6-Nightlies,
getestet für Polar M600 / „pike").

## Funktionsumfang

* Listet alle `.gpx`-Dateien aus `/home/ceres/gpx` (bzw. `$HOME/gpx` und
  `/home/defaultuser/gpx` als Fallback) und zeigt ein Auswahlmenü.
* Nach der Auswahl: Start der Navigation über die Play-Taste — jederzeit
  pausierbar (GPS wird dann komplett abgeschaltet → Akku sparen) und
  fortsetzbar.
* Der Track wird als Linienzug relativ zur eigenen GPS-Position gezeichnet,
  **die eigene Position steht immer in der Bildschirmmitte** (grüner Punkt).
* **Automatische Skalierung**: Der sichtbare Radius (unten links ablesbar:
  Maßstab des Kartenausschnitts, nicht die GPS-Genauigkeit) folgt dem
  aktuellen Abstand zum Track — man entfernt sich, zoomt die Karte
  raus; man läuft auf dem Track, zoomt sie rein (mit Hysterese gegen
  Zappeln). So bleibt immer mindestens ein Teil des Tracks sichtbar.
* Der **Abstand zum nächstgelegenen Punkt auf dem Track** wird unten rechts
  in kleiner Schrift angezeigt (Punkt-auf-Linie-Distanz, nicht nur
  Punkt-zu-Punkt).
* **Statuszeile** (seit 1.1.3): Uhrzeit oben links; oben rechts Batterie in
  Prozent, darunter die GPS-Höhe (`--`, solange kein 3D-Fix mit mindestens
  4 Satelliten vorliegt) und die Satellitenzahl (in Sicht/in Verwendung).
  Seit 1.3.0 etwas größere Schrift, und die rechte Spalte folgt der runden
  Lünette (jede Zeile hat einen eigenen rechten Rand), sodass sie weiter
  oben rechts sitzt, ohne abgeschnitten zu werden.
* **Richtungspfeil** (seit 1.2.0): Auf dem nächstgelegenen Trackpunkt zeigt
  eine gelbe Pfeilspitze in Gehrichtung des Tracks (Richtung des nächsten
  GPX-Punkts), damit man abschätzen kann, wo es weitergeht.
* **Abweichungs-Alarm** (seit 1.3.0): Die Uhr vibriert zweimal mittellang,
  wenn man den Track verlässt — siehe unten.
* **Stromsparen** (seit 1.2.0, verschärft in 1.3.0): GPS mit 1 Hz nur bei
  eingeschaltetem Display, mit ausgeschaltetem Display alle 10 s
  (Navigation und Alarm laufen weiter); Satellitenquelle und
  Batterie-Polling nur bei eingeschaltetem Display; ohne Display wird
  gar nicht neu gezeichnet und die Zoom-Animation ausgelassen; nur neu
  gerechnet, wenn sich die Position wirklich ändert; die Karte zeichnet
  nur die sichtbaren Trackteile. Journal-Ausgaben gedrosselt.
* Vor dem ersten GPS-Fix wird eine Vorschau des gesamten Tracks angezeigt
  („Warte auf GPS“). Liegt der nächstgelegene Trackpunkt außerhalb des
  Bildschirms, zeigt ein gelber Pfeil am Rand in seine Richtung.

## Abweichungs-Alarm (Off-track)

* **On track** = höchstens 10 m zur nächstgelegenen Stelle auf einer
  GPX-Linie. Nach dem Start oder nach einer Pause wird die Überwachung
  erst scharfgeschaltet, sobald man in der laufenden Play-Phase einmal
  on track war.
* Danach gilt: mehr als 15 m zur Tracklinie → **zweimal mittellang
  vibrieren** (ngfd-Ereignis „short“, ~300 ms, mit kurzer Pause; die
  rote Abstandsanzeige unten rechts zeigt den Zustand an).
* Kommt man innerhalb von **zwei Minuten** nicht zurück auf den Track
  (≤ 10 m), folgt eine **weitere Doppel-Vibration**; danach pausiert die
  Überwachung, bis man wieder on track ist (dann wird sie fortgesetzt).
  Zwischen 10 m und 15 m ändert sich nichts (Hysterese gegen GPS-Zappeln).
* Geprüft wird energiesparend **höchstens alle 10 s**, und zwar direkt
  nach einem neuen GPS-Fix (Logik in `src/qml/offtrack.js`, per
  `tests/gpxtest.qml` geprüft).
* Die Vibration läuft über den ngfd-Daemon (`Nemo.Ngf`); ist Vibration in
  den AsteroidOS-Einstellungen deaktiviert, bleibt sie stumm.
* Der zwischengespeicherte „last known position“-Fix des QtPositioning-
  Plugins (kann von der letzten Wanderung stammen) wird verworfen (> 2 min
  alt), damit er weder angezeigt wird noch den Alarm scharfschaltet.

## GPX-Dateien auf die Uhr bringen

Die Tracks liegen einfach im Ordner `gpx` im Home-Verzeichnis des App-Users
(`ceres` auf aktuellen Nightlies):

```bash
adb shell mkdir -p /home/ceres/gpx
adb push meine-wanderung.gpx /home/ceres/gpx/
```

Unterstützt werden `<trkpt>` (in `<trkseg>`-Segmenten), `<rtept>`-Routen und
`<wpt>`-Wegpunkte; mehrere Segmente werden als getrennte Linien gezeichnet.

## Wichtig: GPS-Voraussetzungen

Das offizielle pike-Nightly enthält die GPS-Kette **nicht** im Image
(`geoclue`, `geoclue-provider-hybris-hal`, `qtpositioning`,
`qtpositioning-geoclue` …). Die App zieht sie zwar als RDEPENDS, aber opkg
auf der Uhr kann sie nicht aus dem Nichts auflösen — es braucht eine
**kuratierte IPK-Menge mit geprüfter Abhängigkeits-Schließung**:

```
~/asteroidos/gpxhike-dist/            # 10 IPKs + install.sh + verify.sh
./install.sh                          # läuft ÜBER ADB (kein ssh nötig)
```

Das Skript auf dem Rechner ausführen, auf dem `adb` die Uhr sieht (Uhr per
USB angeschlossen, `adb devices` zeigt sie als `device`). Bei mehreren
adb-Geräten vorher `ANDROID_SERIAL=<serial>` setzen.

Danach die Uhr **neu starten** (`adb reboot` — damit die geoclue-Dienste/
D-Bus-Aktivierung erkannt werden) und die GPX-Tracks pushen:

```bash
adb push meine-wanderung.gpx /home/ceres/gpx/
```

**Achtung:** nur die IPKs aus diesem Ordner installieren — keine
zusätzlich kopierten `-dev`/`-dbg`/`-src`-Pakete aus dem Bitbake-deploy-
Ordner (deren Abhängigkeiten wie `qtbase-dev` existieren auf der Uhr nicht
und blockieren den opkg-Solver komplett).

**Reboot-Falle /data-Rechte (pike):** Der hybris-Android-init setzt bei jedem
Boot `/data` und `/data/gps_mnl` auf `0770 root:root` zurück, wodurch der Provider
(ceres) mnld nicht mehr erreicht („Initialising GPS interface" hängt, App zeigt
„GPS-Quelle nicht verfügbar"). Ab Provider-Build r7 ist dafür die System-Unit
`geoclue-hybris-gpsperms.service` paketiert; zum manuellen Aufspielen liegen die
Dateien in `gps-fixes/` — dort auch `mtk-gps-epo` (EPO/AGPS-Daten für den MT2601
→ `/data/misc/gps/EPO.DAT`, wird von mnld bei jedem GPS-Start geladen).

Bei Bedarf neu bauen und die Dist auffrischen:

```bash
cd ~/asteroidos/asteroid-build
. src/oe-core/oe-init-build-env build
bitbake asteroid-gpxhike glib-2.0 libqofono qofonoext qtserialport \
       qtpositioning qtpositioning-geoclue geoclue geoclue-provider-hybris-hal
# relevante IPKs nach ~/asteroidos/gpxhike-dist/ kopieren, dann:
cd ~/asteroidos/gpxhike-dist && ./verify.sh
```

## Bauen (Bitbake, empfohlen)

Das Rezept liegt im Workspace-Layer und baut direkt aus diesem Quellordner
(devtool-/externalsrc-Stil):

```
build/workspace/recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb
```

```bash
cd ~/asteroidos/asteroid-build
. src/oe-core/oe-init-build-env build
bitbake asteroid-gpxhike
# → build/tmp/deploy/ipk/armv7vehf-neon/asteroid-gpxhike_*.ipk
```

Hinweis zum externalsrc-Build: Änderungen an QML/C++/JS-Dateien werden
automatisch erkannt (Bitbake hasht den Quellbaum für `do_compile`).
Änderungen **nur** an `asteroid-gpxhike.desktop.template` oder in `i18n/`
lösen kein erneutes `do_configure` aus — dann vorher
`bitbake -c clean asteroid-gpxhike` ausführen (die Desktop-Datei und die
Übersetzungen werden erst zur Configure-Zeit erzeugt).

## Bedienung

1. App „GPX Wanderung“ im Launcher starten → Trackliste.
2. Track antippen → Kartenvorschau.
3. Play (unten) → GPS wird aktiv, nach dem Fix zentriert die Karte auf die
   eigene Position und skaliert automatisch.
4. Pause (unten) → GPS aus. Play → weiter.
5. Pfeil oben links oder Wischen vom linken Rand → zurück zur Trackliste
   (GPS wird dabei automatisch gestoppt).

## Logik-Tests (ohne Uhr)

`tests/gpxtest.qml` testet GPX-Parsing, Track-Geometrie, die
Bounding-Boxes fürs Karten-Culling und die Zustandsmaschine des
Abweichungs-Alarms mit dem Host-Qt aus dem SDK (55 Checks, läuft headless):

```bash
SDK=/usr/local/oecore-x86_64/sysroots/x86_64-oesdk-linux
QT_PLUGIN_PATH=$SDK/usr/lib/plugins \
QML2_IMPORT_PATH=$SDK/usr/lib/qml \
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
LD_LIBRARY_PATH=/tmp/qt-gl \
$SDK/usr/bin/qml tests/gpxtest.qml
```

(`/tmp/qt-gl/libGLESv2.so.2` ist ein Stub für die im SDK fehlende GL-Bibliothek;
Erzeugung siehe Kopf von `tests/gpxtest.qml`.)

### UI-Smoke-Test (ebenfalls ohne Uhr)

`tests/host/run.sh` lädt das **echte** QML (`main.qml`, `NavPage.qml`,
`TrackCanvas.qml`) mit dem SDK-`qml` gegen Stub-Module
(`org.asteroid.controls`, `org.asteroid.utils`, `Nemo.Mce`, `Nemo.Ngf`,
`QtPositioning`) und fährt eine komplette Session durch: Track wählen →
Start → verworfener Cache-Fix → On-track-Fix (Alarm scharf) → Off-track
innerhalb von 10 s (gedrosselt) → nach 10 s Doppel-Vibration → Display aus
(GPS 10 s, Satelliten aus, kein Repaint, Batterie-Polling aus) → zurück auf
dem Track → Pause → Neustart. Zusätzlich wird die Geometrie der rechten
Spalte gegen die 240-px-Kreisscheibe geprüft. 26 Checks, ~30 s Laufzeit:

```bash
tests/host/run.sh     # erwartet: "SMOKE ALL PASSED"
```

## Design-Hinweise / Grenzen

* Die Karte ist **nordausgerichtet** (keine Kompassrotation) — bewusst
  einfach gehalten; das GPS-Heading beim Wandern ist zu unzuverlässig.
* Projektion: lokale equirectangular-Näherung um den Kartenmittelpunkt
  (für Wanderdistanzen mehr als genau genug).
* Batterie: GPS mit 1 Hz bei Display an, alle 10 s bei Display aus. Im
  Pause-Modus ist das GPS komplett aus; die App hält dann den letzten
  Kartenstand eingefroren. Der größte Verbraucher im Play-Modus ist der
  GPS-Chip selbst (MT6630 beim Tracking ~20–30 mA), nicht die App —
  Software-seitig lässt sich nur die Zahl der Aufweckungen und die Arbeit
  pro Fix reduzieren (geschehen: Fix-Drossel, kein Neuzeichnen ohne Display,
  Culling, keine Animationen ohne Display).
* Bei sehr langen Tracks (> ~10.000 Punkte) dauert eine Neuberechnung der
  Distanz je GPS-Update ein paar Millisekunden — unkritisch; das Zeichnen
  kostet dank Culling nur noch so viel wie der sichtbare Trackteil.

## Lizenz

GPL-3.0-or-later, siehe `LICENSE`. Basiert auf dem
[asteroid-helloworld](https://github.com/AsteroidOS/asteroid-helloworld)
-Template und den qml-asteroid-Komponenten.