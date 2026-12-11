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
  **die eigene Position steht immer in der Bildschirmmitte** und ist
  gefärbt (seit 1.4.0): **grün** bei Satellitenempfang und on track
  (≤ 10 m), **gelb** bei Empfang und leicht neben dem Track (10–15 m,
  vor dem Alarm), **rot** bei Empfang und off track (> 15 m), **grau** ohne
  Satellitenempfang.
* **Automatische Skalierung**: Der sichtbare Radius (unten links ablesbar:
  Maßstab des Kartenausschnitts, nicht die GPS-Genauigkeit) folgt dem
  aktuellen Abstand zum Track — man entfernt sich, zoomt die Karte
  raus; man läuft auf dem Track, zoomt sie rein (mit Hysterese gegen
  Zappeln, seit 1.4.0 höchstens bis 50 m ran). So bleibt immer mindestens
  ein Teil des Tracks sichtbar.
* **Zoom-Toggle** (seit 1.4.0): Der Button unten links über dem Maßstab schaltet
  zwischen 500 m (herausgezoomt) und 50 m (hineingezoomt) um und schaltet den
  automatischen Zoom ab; die Einstellung gilt für die laufende Navigation,
  bis der Button erneut gedrückt wird. Wird ein Track (erneut) ausgewählt,
  ist zuerst immer der ganze Track zu sehen und der Zoom steht wieder auf
  automatisch (seit 1.4.1).
* **Statistikseite** (seit 1.4.0): Wisch vom rechten Rand nach links (der
  rechte Rand-Indikator zeigt es an) oder der Pfeil rechts neben der Uhrzeit
  (seit 1.4.1) öffnet sie, zurück mit dem üblichen Wisch nach rechts. Sie
  zeigt die aktuelle Uhrzeit, die zuletzt ermittelte Höhe, die seit dem
  ersten „on track“ gemäß nächstliegender Trackposition gegangenen
  Kilometer (eine Nachkommastelle), die noch bis zum Trackende zu gehenden
  Kilometer, die bisherige Dauer (Summe der Play-Zeit seit dem ersten
  „on track“) und die daraus hochgerechnete Restdauer (Reststrecke /
  Durchschnittstempo). Siehe unten.
* Der **Abstand zum nächstgelegenen Punkt auf dem Track** wird unten rechts
  in kleiner Schrift angezeigt (Punkt-auf-Linie-Distanz, nicht nur
  Punkt-zu-Punkt).
* **Statuszeile** (seit 1.1.3): Uhrzeit oben links; oben rechts in der Ecke
  (seit 1.4.0, wie die beiden unteren Beschriftungen) Batterie in Prozent,
  darunter die GPS-Höhe und die Satellitenzahl (in Sicht/in Verwendung),
  Schrift seit 1.4.0 6,5 % der Bildschirmbreite (zuvor 5,5 %). Die Höhe
  ist grün, solange der aktuelle Fix sie liefert (3D-Fix mit mindestens
  4 Satelliten), grau, wenn der letzte Wert stehen gelassen wird, „--“,
  wenn noch nie eine ermittelt wurde.
* **Hintergrund** (seit 1.4.0): das AsteroidOS-Flat-Mesh in dunklem Grau/
  Schwarz (AMOLED-sparend, weiße Schrift bleibt lesbar); auf der
  Kartenseite ist die Mesh-Animation eingefroren (die Facetten bleiben
  sichtbar), auf der Trackliste läuft sie wie in jeder AsteroidOS-App.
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
* **Nur mit Evidenz** (seit 1.4.3): Ein Fix zählt nur, wenn der Empfänger
  eine horizontale Genauigkeit von höchstens **50 m** meldet (ohne Fix meldet
  er keine). Ohne Evidenz bewegt sich zwar der Punkt (grau), aber Alarm,
  Statistik und Zoom bleiben unberührt. Alarm gibt es außerdem erst, wenn
  *Distanz − Genauigkeit* > 15 m bleibt (der Fehlerkreis liegt ganz außerhalb
  der 15-m-Grenze); bei typischen 5–10 m Genauigkeit also ab etwa 20–25 m.
  Die Erinnerung nach zwei Minuten vibriert nur, wenn der letzte verlässliche
  Fix höchstens 60 s alt ist — drinnen ohne Empfang bleibt die Uhr stumm.
* Fixes ohne neuen Zeitstempel (vom Plugin wiederholte Cache-Position) werden
  grundsätzlich verworfen, nicht nur die ersten drei.
* Die Vibration läuft über den ngfd-Daemon (`Nemo.Ngf`); ist Vibration in
  den AsteroidOS-Einstellungen deaktiviert, bleibt sie stumm.
* Der zwischengespeicherte „last known position“-Fix des QtPositioning-
  Plugins (kann von der letzten Wanderung stammen) wird verworfen (> 2 min
  alt), damit er weder angezeigt wird noch den Alarm scharfschaltet.

## Satellitenanzeige und GPS-Takt

* Die Sat-Quelle (`SatelliteSource`) läuft **durchgehend**, solange die
  Navigation läuft — bewusst unabhängig vom Display. Bis 1.4.2 wurde sie mit
  jedem Display-aus/-an ein- und ausgeschaltet; das geoclue-Plugin baut dabei
  jede Satelliten-Session neu auf, liefert in den ersten Sekunden **leere
  Listen** („SAT 0/0“) und starb nach einigen Zyklen mit AccessError (Anzeige
  eingefroren). Leere Listen (Lücken des Plugins) werden bis 15 s lang nicht
  als „0 Satelliten“ angezeigt.
* Die Anzeige zeigt **„SAT in use / in view“** („SAT 2/11“), grün sobald ein
  verlässlicher, aktueller Fix da ist, grau ohne Empfang — auch wenn der
  Empfänger weiter Satelliten meldet (drinnen bleiben „11 in view“ stehen,
  Positions-Updates kommen aber keine mehr; 15 s nach dem letzten Fix ist
  die Anzeige grau). Die Zahl „in Use“ ist auf der Pike unzuverlässig (0–2
  bei 11 in Sicht und 1–2 m Genauigkeit) und wird nur angezeigt, nie als
  Kriterium für Farbe, Punkt oder Höhe verwendet — dafür zählt allein die
  gemeldete Genauigkeit des Fixes.
* Die **Entfernung zum Track** (unten rechts) wird in ganzen Metern und in
  der Farbe des Positionspunkts angezeigt (grau ohne Empfang, grün auf dem
  Track, gelb daneben, rot abseits).
* Das GPS-Intervall fällt erst nach **30 s** Display-aus von 1 s auf 10 s
  zurück, denn jeder Wechsel konfiguriert den GNSS-Chip neu
  (`set_position_mode`), was die Satellitensuche neu startet. Kurzes
  Handgelenk-hoch/-runter bleibt damit ohne Wirkung auf den Empfänger.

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
   eigene Position und skaliert automatisch (mindestens 50 m Radius).
4. Pause (unten) → GPS aus. Play → weiter.
5. Zoom-Button (unten links über dem Maßstab) → schaltet zwischen 500 m und 50 m
   um (bleibt so bis zur erneuten Betätigung; eine neue Trackauswahl zeigt
   wieder den ganzen Track).
6. Pfeil rechts neben der Uhrzeit oder Wisch vom rechten Rand nach links →
   Statistikseite (Uhrzeit, Höhe, gegangen, bis Ziel, Dauer, Restzeit);
   Wisch nach rechts → zurück.
7. Pfeil oben links oder Wischen vom linken Rand → zurück zur Trackliste
   (GPS wird dabei automatisch gestoppt, die Statistik dieser Wanderung
   verworfen).

## Logik-Tests (ohne Uhr)

`tests/gpxtest.qml` testet GPX-Parsing, Track-Geometrie, die
Bounding-Boxes fürs Karten-Culling, die Zustandsmaschine des
Abweichungs-Alarms und die Wanderungs-Statistik (`stats.js`, Track-Längen,
Projektions-Fortschritt) mit dem Host-Qt aus dem SDK (87 Checks, läuft
headless):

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
`StatsPage.qml`, `TrackCanvas.qml`) mit dem SDK-`qml` gegen Stub-Module
(`org.asteroid.controls`, `org.asteroid.utils`, `Nemo.Mce`, `Nemo.Ngf`,
`QtPositioning`) und fährt eine komplette Session durch: Track wählen →
Zoom-Toggle (500 m / 50 m, Auto-Zoom-Untergrenze) → Start (inkl. simuliertem
Quellen-Fehler mit Neuaufbau) → verworfener Cache-Fix → On-track-Fix (Alarm
scharf, Punkt grün, Höhe grün, Statistik startet) → 12 m daneben (gelb) →
kein Empfang (grau, letzter Höhenwert grau) → Off-track (rot) innerhalb von
10 s (gedrosselt) → nach 10 s Doppel-Vibration → Display aus (GPS 10 s,
Satelliten aus, kein Repaint, Batterie-Polling aus, Statistik gespeichert) →
zurück auf dem Track (Punkt grün, Rückweg zählt) → Pause → Wisch nach links
(Statistikseite: Uhrzeit, Höhe, gegangen / bis Ziel / Dauer / Restzeit,
Karte pausiert) → zurück → Trackliste (Statistik gelöscht, Mesh animiert
wieder) → Zoom-Status hält über Trackwechsel → Wiederherstellung einer
unterbrochenen Wanderung. Zusätzlich wird die Geometrie aller Beschriftungen
der Karten- und der Statistikseite gegen die 240-px-Kreisscheibe geprüft.
69 Checks, ~45 s Laufzeit:

```bash
tests/host/run.sh     # erwartet: "SMOKE ALL PASSED"
```

## Design-Hinweise / Grenzen

* **Keep-alive (`gpxhike-keeper`):** lipstick schließt die oberste App 5 s nach
  Display-aus. Mit dem Launcher-Patch (`!topmostWindowRequestsGesturesDisabled`)
  bleibt die App über Display-aus resident (Flag `overridesSystemGestures`,
  gesetzt solange ein Track geladen ist). Schließt lipstick sie trotzdem,
  bringt sie der kleine Helfer `/usr/libexec/gpxhike-keeper` beim nächsten
  Display-an zurück (Resume-Flag + letzter Track → direkt Navigation). Der
  Helfer läuft **nicht** ab Boot, sondern wird von der App bei Play per
  `systemctl --user start asteroid-gpxhike-keeper` gestartet; die App hält
  eine Local-Socket-Verbindung (`$XDG_RUNTIME_DIR/asteroid-gpxhike.keeper`)
  als „ich lebe“-Signal. Verbindungsabbruch bei Display-aus → Relaunch beim
  nächsten Wake (1 s verzögert, gegen den CSD-Fensterrahmen); Abbruch bei
  Display-an (User hat die App geschlossen) → Resume-Flag löschen und
  beenden; keine Verbindung nach 10 s → beenden. Pause/Zurück zur Trackliste
  beendet ihn ebenfalls. Bis 1.4.1 war er ein Boot-Dienst und hat die App
  bei jedem Wake aus einem hängen gebliebenen Resume-Flag neu gestartet
  („App kommt spontan mit Fensterrahmen hoch“).
* **Statistik-Definitionen** (`src/qml/stats.js`): Alles beginnt mit dem
  ersten „on track“-Fix der Wanderung (≤ 10 m zum Track). dessen Startpunkt
  ist die **früheste Trackposition innerhalb des 10-m-Radius** (projiziert
  auf den nächstgelegenen Trackabschnitt) — bei einer Rundtour liegt das
  Ziel genauso nah, dann zählt der Start. Danach wird bei mehreren fast
  gleich nahen Trackpositionen (Serpentinen, Rundtour: Start/Ziel innerhalb
  8 m) diejenige mit dem kleinsten Abstand zur letzten Position genommen
  (kein Zurückspringen am Rundungsschluss). *Bis Ziel* und *Restzeit*
  rechnen nur mit der Strecke ab dem Startpunkt, nie mit dem davor
  liegenden Teil des Tracks. *Gegangen* ist
  ein Odometer über die auf den Track projizierte Position (nächstliegender
  Trackpunkt, Fortschritt entlang des Tracks); GPS-Zappeln unter 20 m wird
  nicht gezählt, Hin- und Rückweg zählen beide. *Bis Ziel* ist die
  Restlänge des Tracks ab der projizierten Position (Segmente werden als
  ein durchgehender Weg behandelt, Lücken zwischen `<trkseg>` zählen als
  Verbindungsstück). *Dauer* ist die Summe der Play-Zeit seit dem ersten
  „on track“ (Pausen zählen nicht). *Restzeit* = Reststrecke /
  Durchschnittstempo, erst ab 50 m gegangen und 60 s Dauer (sonst „--“).
  Die Statistik wird alle 5 Minuten, bei Display-aus und bei Pause in den
  QSettings gesichert und nach einem App-Neustart durch den Keeper
  fortgesetzt (gleicher Track, höchstens 12 h alt); wer die Kartenseite
  verlässt, verwirft sie.
* **Zoom-Toggle** gilt für die laufende Navigation (nicht persistent); die
  erste Betätigung schaltet den automatischen Zoom ab, das Laden eines
  Tracks zeigt wieder den ganzen Track mit automatischem Zoom.
* **Displayform:** Die Pike (Sony Smartwatch 3) hat ein **eckiges** Display —
  `DeviceSpecs.hasRoundScreen` ist auf der Uhr `false` (machine.conf ohne
  `Display/ROUND`, per Start-Log `gpxhike: screen 240x240 round = false`
  verifiziert). Der „Kreis“ auf der Kartenseite ist die abgedunkelte
  Karten-Scheibe des TrackCanvas, keine Lünette. Alle Rundungs-Zweige
  (`DeviceSpecs.hasRoundScreen ? … : …`) sind für runde Uhnen gedacht und
  laufen auf der Pike nicht; dort gelten die eckigen Werte (Maßstab/
  Abstand 5 %/4 % vom Rand, Statusblock gespiegelt dazu in der Ecke).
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