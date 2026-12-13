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
* **Start und Ziel** sind markiert (seit 1.4.6): der erste Trackpunkt mit
  einem offenen Ring mit Punkt, der letzte mit einer kleinen karierten
  Zielflagge. Lange Verbindungen zwischen weit auseinander liegenden
  Punkten (Tracks mit wenigen Wegpunkten — oder jeder Track beim
  Hineinzoomen) laufen bis zum Bildschirmrand: Linien werden am sichtbaren
  Bereich abgeschnitten, nicht weggelassen (bis 1.4.5 endete der Strich,
  sobald der nächste Punkt außerhalb des Bildschirms lag).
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
  darunter die GPS-Höhe und die Satellitenzahl (mit Signal/in Sicht, seit 1.4.8),
  Schrift seit 1.4.0 6,5 % der Bildschirmbreite (zuvor 5,5 %). Die Höhe
  ist **über Meer**: die Pike meldet die ellipsoidische Höhe (Meereshöhe +
  Geoid-Undulation, im Sauerland 47,8 m), die App zieht den Wert
  `geoidSepM` ab — in Mitteleuropa auf wenige Meter richtig, für andere
  Regionen anpassen. Sie ist grün, solange der aktuelle Fix sie liefert
  (jeder 3D-Fix, Draußen innerhalb von Sekunden), grau, wenn der letzte
  Wert stehen gelassen wird, „--“, wenn noch nie eine ermittelt wurde.
  Seit 1.4.6 steht ein kleines Bergsymbol vor der Zahl (in der Farbe des
  Werts, auch auf der Statistikseite).
  Darunter die SAT-Zeile (seit 1.4.8 „mit Signal / in Sicht") und seit 1.4.9
  die **Genauigkeit des Fixes „± N m“**: grün, solange ein aktueller Fix
  mit Evidenz sie liefert; ohne aktuellen Fix (Empfang weg, Fix-Timeout,
  zu wenig Satelliten mit Signal) „--“ in grau — dieselbe Regel wie die
  SAT-Zeile. Die behauptete Genauigkeit eines Schein-Fixes (drinnen) wird
  nicht übernommen.
  **Bis 1.4.3 wurde sie nie angezeigt**, obwohl der Empfänger sie lieferte:
  Die App fragte `coordinate.altitudeValid` ab, und das QML-`coordinate`
  kennt kein `altitudeValid` (liefert still `undefined`); seit 1.4.4 zählt
  `isFinite(coordinate.altitude)`.
* **Hintergrund** (seit 1.4.0): das AsteroidOS-Flat-Mesh in dunklem Grau/
  Schwarz (AMOLED-sparend, weiße Schrift bleibt lesbar); auf der
  Kartenseite ist die Mesh-Animation eingefroren (die Facetten bleiben
  sichtbar), auf der Trackliste läuft sie wie in jeder AsteroidOS-App.
* **Richtungspfeil** (seit 1.2.0): Auf dem nächstgelegenen Trackpunkt zeigt
  eine gelbe Pfeilspitze in Gehrichtung des Tracks (Richtung des nächsten
  GPX-Punkts), damit man abschätzen kann, wo es weitergeht. Würde der Pfeil
  dabei den eigenen Positionspunkt (Bildschirmmitte) auch nur berühren —
  der Normalfall auf dem Track —, rückt er entlang des Tracks in
  Wanderrichtung so weit vor, bis beide Symbole getrennt bleiben (seit
  1.4.5; höchstens 60 px, am Trackende so weit wie möglich).
* **Abweichungs-Alarm** (seit 1.3.0): Die Uhr vibriert zweimal mittellang,
  wenn man den Track verlässt — siehe unten.
* **Stromsparen** (seit 1.2.0, verschärft in 1.3.0): GPS mit 2 Hz nur bei
  eingeschaltetem Display (bis 1.4.4: 1 Hz — der Empfänger liefert aber
  ohnehin 2 Hz, das war nur eine Drossel in der App), mit ausgeschaltetem
  Display alle 10 s
  (Navigation und Alarm laufen weiter); Satellitenquelle und
  Batterie-Polling nur bei eingeschaltetem Display; ohne Display wird
  gar nicht neu gezeichnet und die Zoom-Animation ausgelassen; nur neu
  gerechnet, wenn sich die Position wirklich ändert; die Karte zeichnet
  nur die sichtbaren Trackteile. Journal-Ausgaben gedrosselt.
* Vor dem ersten GPS-Fix wird eine Vorschau des gesamten Tracks angezeigt
  („Warte auf GPS“). Liegt der nächstgelegene Trackpunkt außerhalb des
  Bildschirms, zeigt ein gelber Pfeil am Rand in seine Richtung.
* **Kartenausrichtung in Gehrichtung** (seit 1.4.13, seit 1.4.16 Basis): Ist ein
  Kurs über Grund bekannt — seit 1.4.14 primär der Kurs des Empfängers
  (RMC), sonst aus den GPS-Positionen —, dreht sich die Karte, sodass die
  **Gehrichtung nach oben** zeigt (course-up); der eigene Positionspunkt
  bekommt eine Richtungsspitze (das „N“-Symbol der Versionen 1.4.13–1.4.15
  ist seit 1.4.16 auf Wunsch weg). Vor dem ersten Kurs, nach einer
  neuen Trackwahl und **in der Pause** (seit 1.4.15) bleibt bzw. wird die
  Karte nordausgerichtet. Details und Grenzen
  unten („Kurs über Grund“).
* **Wanderung und Fortsetzen** (seit 1.5.0): Eine Wanderung beginnt mit dem
  ersten **Play** in einem Track und endet **nur ausdrücklich**. Bis dahin
  hält die App den Track und alles darin Gesammelte (Statistik, letzte
  Position; später z. B. Herzfrequenz) — auch über Schließen der App, einen
  Absturz oder Neustart der Uhr (Datensatz in den QSettings, alle 5 min sowie
  bei Pause, Display-aus, Verlassen der Kartenseite und beim Beenden
  gesichert).
  * **Beenden:** Zurück von der Karte zur Trackliste (Wisch/Pfeil) — die
    Wanderung läuft weiter, die Liste ist abgedunkelt und zeigt in der Mitte
    einen **Stop-Button** (rot, mit Tracknamen darunter). Tippen → Nachfrage
    „Wollen Sie die Wanderung nun beenden?“ — **Nein**: zurück zur Karte
    (pausiert). **Ja**: Zusammenfassung „Wanderung beendet“ mit Trackname,
    **Dauer** und **gegangenen Kilometern**, unten **OK** → Trackliste, ein
    neuer Track kann gewählt werden. (Tipp auf den Track der laufenden
    Wanderung in der Liste oder der **Pfeil nach rechts oben** (seit 1.5.1,
    Chevron wie auf der Karte): zurück zur Karte, pausiert. Tipp auf einen
    *anderen* Track: erst die Beenden-Nachfrage.)
  * **Fortsetzen:** Wurde die App geschlossen und wieder geöffnet, prüft sie
    beim Start auf eine nicht beendete Wanderung und fragt „Wollen Sie die
    Wanderung {Name} fortsetzen?“ — **Ja**: Karte mit allen bisherigen Daten
    (gegangene Kilometer, Dauer, letzte Position als grauer Punkt,
    „Pausiert“; Play startet das GPS). **Nein**: die Wanderung wird
    verworfen, ein neuer Track kann gewählt werden. Fehlt die GPX-Datei,
    wird der Datensatz verworfen (Fehlerhinweis). Der Name in der Nachfrage,
    am Stop-Button und in der Zusammenfassung ist der **Dateiname** (ohne
    Endung, wie auf dem Startbildschirm), nicht der `<name>` aus der GPX.
* **Einstellungen** (seit 1.6.0): das **Zahnrad oben rechts auf der
  Statistikseite** öffnet eine Seite „Einstellungen“ (AsteroidOS-Listenstil,
  scrollbar). Oben links ein Pfeil zurück zur Statistikseite. Von oben nach
  unten:
  * **Längeneinheit**: „m / km“ oder „yd / mi“ (Antippen wechselt).
  * **Herzfrequenzmessung / Kalorienverbrauch**: Ein/Aus (Standard: aus).
  * **Messung**: „kontinuierliche Messung“ oder „ein Mal pro Minute“
    (Standard: ein Mal pro Minute; Antippen wechselt).
  * **Geschlecht**: männlich/weiblich (Standard: männlich).
  * **Alter**: 10–100 Jahre (Standard: 40), Schieberegler mit −/+.
  * **Körpergewicht + Ausrüstung**: 20–200 kg (Standard: 75).
  Die letzten vier sind **sichtbar, aber inaktiv und blass**, solange die
  Herzfrequenzmessung aus ist; erst Einschalten aktiviert sie, Ausschalten
  deaktiviert sie wieder.
  Unten ein Button **„Speichern“**: disabled (blass), bis etwas geändert
  wurde; nach dem Speichern wieder disabled. Verlässt man die Seite mit
  ungespeicherten Änderungen (Pfeil oder Wisch), erscheint über der
  Statistikseite die Nachfrage „Änderungen speichern?“ — **Ja** speichert,
  **Nein** verwirft. Die Einstellungen bleiben über App- und Uhr-Neustart
  erhalten (QSettings). Alle Texte sind lokalisiert (9 Sprachen).
  *Hinweis:* Die Einstellungen werden gespeichert, aber wirken sich noch
  nicht aus — die Längeneinheit in den Anzeigen und die Herzfrequenzmessung
  sind die nächsten Schritte (Richtung Version 2).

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
* **Nur mit Evidenz** (seit 1.4.3, verschärft in 1.4.8): Ein Fix zählt nur, wenn
  der Empfänger eine horizontale Genauigkeit von höchstens **50 m** meldet
  (ohne Fix meldet er keine) **und** ein lebendiges Satellitenbild da ist:
  mindestens **vier Satelliten mit Signal ≥ 20** (MTK-Skala; ein 3D-Fix
  braucht vier), die Satelliteninfo nicht älter als der Fix-Timeout und
  innerhalb der letzten **Minute verändert**. Das ist nötig, weil der Motor
  drinnen stundenlang „Fixes“ mit 1–8 m behaupteter Genauigkeit meldet, die
  Position dabei 20–60 m wandert und die Satellitenliste stillsteht
  (12.12.: zwei Stunden 1/12 unverändert, zwölf Fehlalarme) — die Genauigkeit
  ist ein Geometriewert und ignoriert die Signalqualität. Ohne Evidenz
  bewegt sich zwar der Punkt (grau), aber Alarm, Statistik und Zoom bleiben
  unberührt; im Journal steht der Grund („fix without evidence: only 2
  satellites with signal“ …). Alarm gibt es außerdem erst, wenn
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

* **Qt-Plugin gepatcht (seit 1.5.1):** `qtpositioning-geoclue` r2 (Patch
  `0001-satellite-always-broadcast.patch` im Repo unter `yocto/appends/`,
  IPK im Dist) abonniert die Satelliten-Signale immer als **Broadcast** und
  trennt die Subscription sofort bei Stop.
  Das Stock-Plugin (r0) wechselte sobald der geoclue-Master einen gültigen
  Provider meldete (draußen: nach dem ersten Fix) auf eine
  provider-spezifische D-Bus-Verbindung — und genau diese lief nach jedem
  **Stop/Start der Quelle** (Pause → Play, Trackliste → Pfeil → Play) noch
  etwa eine Sekunde, dann Stille: 15 s später „satellite info is stale“,
  SAT grau, Alarm pausiert, obwohl die Positionen weiterkamen (Journal
  13.12. 11:15 + 11:16). Drinnen (kein Fix, Broadcast-Modus) trat es nicht
  auf. Der Patch ist auf der Uhr mit einem Start-Stopp-Start-Testprogramm
  verifiziert (Sat-Updates 2 Hz ohne Unterbrechung; r2: nach Stop sofort
  Stille) und durch den Draußen-Test 13.12. 11:42–11:55 bestätigt (mehrere
  Pause/Play- und Listen-Runden, 0× „stale").
* Die Sat-Quelle (`SatelliteSource`) läuft **durchgehend**, solange die
  Navigation läuft — bewusst unabhängig vom Display. Bis 1.4.2 wurde sie mit
  jedem Display-aus/-an ein- und ausgeschaltet; das geoclue-Plugin baut dabei
  jede Satelliten-Session neu auf, liefert in den ersten Sekunden **leere
  Listen** („SAT 0/0“) und starb nach einigen Zyklen mit AccessError (Anzeige
  eingefroren). Leere Listen (Lücken des Plugins) werden bis 15 s lang nicht
  als „0 Satelliten“ angezeigt.
* Die Anzeige zeigt **„SAT mit Signal / in view“** („SAT 13/18“, seit 1.4.8),
  grün sobald ein verlässlicher, aktueller Fix da ist, grau ohne Empfang —
  auch wenn der Empfänger weiter Satelliten meldet (drinnen bleiben „13 in
  view“ stehen, Positions-Updates kommen aber keine mehr; 15 s nach dem
  letzten Fix ist die Anzeige grau). **„In view“ ist auf der Pike nur die
  Zahl der Satelliten, die der Empfänger aus seinem Almanach für den
  aktuellen Himmel auflistet** — auch ohne jedes Signal (am Schreibtisch 13
  „in view“ bei SNR 0); sie sagt nichts über Empfang. **„Mit Signal“** zählt
  die Satelliten mit mindestens 20 (Signalstärke, MTK-Skala) — genau das, was
  der Fix-Nachweis verlangt (draußen 12–17, drinnen 0–2). Bis 1.4.7 stand an
  dieser Stelle die „in use“-Zahl des Empfängers; die ist unbrauchbar (0–2
  bei 13 in Sicht und 1–2 m Genauigkeit) und wird nur noch geloggt. Die Farbe
  hängt an der Evidenz des Fixes, nicht an den Zahlen.
* Die **Entfernung zum Track** (unten rechts) wird in ganzen Metern und in
  der Farbe des Positionspunkts angezeigt (grau ohne Empfang, grün auf dem
  Track, gelb daneben, rot abseits).
* Das GPS-Intervall fällt erst nach **30 s** Display-aus von 2 Hz auf 10 s
  zurück, denn jeder Wechsel konfiguriert den GNSS-Chip neu
  (`set_position_mode`) — vorsichtshalber, damit Handgelenk-hoch/-runter
  den Empfänger nicht ständig umkonfiguriert (dass die Satellitensuche
  dabei neu ansetzt, hat sich in den Journalen nicht gezeigt; der
  Fix-Strom riss nie ab). Kurzes
  Handgelenk-hoch/-runter bleibt damit ohne Wirkung auf den Empfänger.

## Lokalisierung (Übersetzungen)

Die Texte sind ID-basiert (`qsTrId("id-…")`, AsteroidOS-Konvention). Die
Kataloge liegen in `i18n/asteroid-gpxhike.<sprache>.ts` — 11 Texte: App-Name,
Hinweise („Warte auf GPS", „Tippen für Start", „Pausiert", Fehlermeldungen)
und die vier Statistik-Beschriftungen. Enthalten: **de, en, fr, es, it, nl,
pt, pl, sv** (fr bis sv: erste, noch nicht von Muttersprachlern geprüfte
Übersetzungen — Korrekturen willkommen). Nicht übersetzt bleiben bewusst
„SAT n/m", „± N m" und Zahlen; der Launcher-Name ist nur auf Deutsch anders
(„GPX-Wanderung").

* Die Uhr lädt den Katalog der eingestellten Sprache
  (`/usr/share/translations/asteroid-gpxhike.<lang>.qm`). Fehlt er, greift
  seit 1.4.11 ein **englischer Rückfallkatalog** — vorher zeigte Qt bei
  ID-basierten Texten die rohe ID („id-stat-walked"), also auch auf Uhren mit
  `en_GB` (dort lief das bis 1.4.10 so).
* **Sprache hinzufügen oder korrigieren:** `i18n/asteroid-gpxhike.de.ts`
  kopieren, `language` setzen, die `<translation>`-Felder übersetzen, die IDs
  unverändert lassen. Danach neu bauen — die Liste der `.ts`-Dateien wird zur
  Configure-Zeit gelesen (`bitbake -c clean asteroid-gpxhike`). Fehlende IDs
  fallen auf Englisch zurück. Das Journal meldet beim Start
  `gpxhike: translations: locale <lang> loaded|none - English fallback loaded`.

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
~/asteroidos/gpxhike-dist/            # 10 IPKs + install.sh + verify.sh (App 1.5.2, qtpositioning-geoclue r2)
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
   eigene Position und skaliert automatisch (mindestens 50 m Radius); sobald
   ein Kurs über Grund bekannt ist, dreht sich die Karte in Gehrichtung
   (seit 1.4.13).
4. Pause (unten) → GPS aus, die Karte nordausgerichtet; **Punkt, Höhe und
   Abstand werden grau wie bei Empfangsverlust** (seit 1.5.2 — bis 1.5.1
   blieben sie grün, weil der letzte Fix weiter als „aktuell" zählte), die
   Position selbst bleibt als Kartenmitte. Play → weiter; die alte Position
   bleibt grau, bis der erste neue Fix da ist.
5. Zoom-Button (unten links über dem Maßstab) → schaltet zwischen 500 m und 50 m
   um (bleibt so bis zur erneuten Betätigung; eine neue Trackauswahl zeigt
   wieder den ganzen Track).
6. Pfeil rechts neben der Uhrzeit oder Wisch vom rechten Rand nach links →
   Statistikseite (Uhrzeit, Höhe, gegangen, bis Ziel, Dauer, Restzeit);
   Wisch nach rechts oder der **Pfeil oben links** (seit 1.5.1) → zurück.
   Das **Zahnrad oben rechts** (seit 1.6.0) öffnet die **Einstellungen**
   (Längeneinheit, Herzfrequenz/Kalorien mit Messrate, Geschlecht, Alter,
   Gewicht; „Speichern“ unten, bei ungespeicherten Änderungen beim Verlassen
   die Nachfrage „Änderungen speichern?“) — siehe oben.
7. Pfeil oben links oder Wischen vom linken Rand → zurück zur Trackliste
   (GPS wird gestoppt). War Play gedrückt, **läuft die Wanderung weiter**:
   Die Liste ist abgedunkelt, in der Mitte steht der **Stop-Button**, oben
   rechts ein **Pfeil** zurück zur Karte. Stop-Button tippen → „Wollen Sie
   die Wanderung nun beenden?“ → **Nein**: zurück zur Karte (pausiert);
   **Ja**: Zusammenfassung (Dauer, gegangene Kilometer) → **OK** →
   Trackliste für den nächsten Track. Ohne Play (nur Vorschau angesehen)
   ist alles wie zuvor verworfen.
8. **App geschlossen und wieder geöffnet** (während einer Wanderung):
   „Wollen Sie die Wanderung {Name} fortsetzen?“ → **Ja**: Karte mit allen
   Daten, pausiert (Play startet das GPS); **Nein**: Wanderung verworfen.

## Logik-Tests (ohne Uhr)

`tests/gpxtest.qml` testet GPX-Parsing, Track-Geometrie, die
Bounding-Boxes fürs Karten-Culling, die Zustandsmaschine des
Abweichungs-Alarms, die Wanderungs-Statistik (`stats.js`, Track-Längen,
Projektions-Fortschritt, `pointAhead`, `pointTriangleDist`, `clipSegment`,
`fixevidence.js`), den Kurs über Grund (`heading.js`: Empfängerkurs,
Positions-Fallback) und die Wanderung mit Datensatz (`hike.js`: Beginnen,
Datensatz inkl. laufender Spielzeit, Einlesen/Prüfung mit JSON-typischem
`null` statt `NaN`, Dauer der Zusammenfassung) und die Einstellungen
(`prefs.js`: Defaults, Validieren/Clampen, JSON-Roundtrip, Draft-Vergleich)
mit dem Host-Qt aus dem SDK (233 Checks, läuft headless):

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
unterbrochenen Wanderung. Dazu seit 1.4.12 der Resident-Check (Override-Flag
über Display-aus gehalten, App nach dem Wecken dieselbe Instanz) und seit
1.4.13 die course-up-Abbildung der echten Canvas-Kopie (Drehung, Sichtfenster-
Box des gedrehten Rechtecks, Culling, Richtungspfeil, courseUp-Flag) und seit 1.4.14
der Empfängerkurs auf App-Ebene (pending/bestätigt/Stehen ignoriert, keine
courseChanged-Signale ohne Änderung, Statistikseite öffnet trotz doppeltem
Wisch nur einmal) und seit 1.4.15 (Pause → nordausgerichtet, Fortsetzen
north-up bis zum ersten Kurs); seit 1.5.0 fährt der Test die ganze
Wanderung durch (die Trackliste ist jetzt als erste Seite instanziiert):
Stop-Button über der Liste, Nachfrage mit Ja/Nein, Nein → Karte pausiert,
Ja → Zusammenfassung mit OK, Start mit Datensatz → Fortsetzen-Frage, Nein
→ verworfen, Ja → alle Daten zurück, anderer Track → erst beenden,
fehlende GPX-Datei → Datensatz verworfen; seit 1.5.1 Chevron auf der Liste
(zurück zur Karte) und auf der Statistikseite (zurück zur Karte), Name der
Wanderung = Dateiname; seit 1.5.2 Pause = Punkt/Höhe/Abstand grau und Play
mit grauer Alt-Position bis zum ersten Fix; seit 1.6.0 die Einstellungsseite
komplett (Zahnrad, Defaults, disabled-Reihen, Draft-Meldung bei jeder
Änderung, Speichern, „Speichern?“ beim Verlassen, Nein verwirft, Wieder-
öffnen mit gespeicherten Werten, Neustart-Simulation mit Clamp/Standard;
Stubs für ListRow, OptionCycler, IntSelector, LabeledSwitch, Switch).
Zusätzlich wird die Geometrie aller Beschriftungen
der Karten-, Statistik-, Nachfrage- und Zusammenfassungsseite gegen die
240-px-Kreisscheibe geprüft.
174 Checks, ~75 s Laufzeit (die Stubs spiegeln das echte Qt: das QML-`coordinate`
hat kein `altitudeValid` — der Test prüft das eigens, seit 1.4.4):

```bash
tests/host/run.sh     # erwartet: "SMOKE ALL PASSED"
```

## Design-Hinweise / Grenzen

* **Keep-alive über Display-aus (seit 1.4.12: nur noch der Launcher-Patch):**
  lipstick schließt die oberste App 5 s nach Display-aus
  (`compositor.qml`, `delayTimer`). Mit dem Launcher-Patch
  (`asteroid-launcher` r2: `!topmostWindowRequestsGesturesDisabled`, Patch
  im Repo unter `yocto/appends/asteroid-launcher/`) bleiben Fenster, die
  `overridesSystemGestures` gesetzt haben, stehen: Navigation, GPS und
  Alarm laufen bei Display-aus weiter, die Karte ist beim nächsten Wecken
  sofort wieder da — **ohne Neustart, ohne GPS-Lücke**. Die App setzt das
  Flag, solange ein Track geladen ist (`syncOverrides`, mit Re-Sync bei
  jedem Layer-Wechsel, weil der LayerStack es selbst umschaltet). Das
  Journal meldet den Beweis: `gpxhike: back from display-off with the track
  loaded - app stayed resident`.
  **Voraussetzung:** gepatchter Launcher (auf beiden Uhren installiert, r1
  der Stock-Launcher schließt die App wie jede andere bei Display-aus; die
  laufende Wanderung bleibt dabei als Datensatz erhalten — beim nächsten
  Start fragt die App, ob sie fortgesetzt werden soll, das GPS
  muss neu gestartet werden).
  **Bis 1.4.11 gab es zusätzlich den Helfer `/usr/libexec/gpxhike-keeper`**
  (Resume-Flag, Local-Socket, systemd-User-Unit), der die App nach einem
  lipstick-Kill beim nächsten Display-an neu startete. Er ist in 1.4.12
  **entfallen** — Experiment auf Nutzerwunsch: der Launcher-Patch ist die
  besser funktionierende Methode (kein Neustart, kein CSD-Fensterrahmen,
  keine GPS-Lücke), der Helfer brachte nur das Risiko einer zweiten Instanz
  und klebrige Zustände mit. Das Paket-Upgrade entfernt Binary und Unit und
  stoppt einen noch laufenden Keeper (postinst).
* **Nur eine Instanz** (seit 1.4.7): `invoker --single-instance` wirkt auf
  AsteroidOS nicht — ein Tipp auf das Icon, während die App über
  Display-aus resident bleibt, konnte einen zweiten App-Prozess starten.
  Die laufende Instanz hält eine Dateisperre
  (`$XDG_RUNTIME_DIR/asteroid-gpxhike.instance.lock`) und lauscht auf einem
  lokalen Socket; eine zweite Instanz bittet sie zum Beenden und wartet
  (3 s, dann SIGTERM), bevor ihr eigenes Fenster entsteht. Die alte Instanz
  schließt dabei sauber (GPS-Stopp); die neue startet an der Trackliste.
* **GPS-Dienst braucht r9** (seit App 1.4.7): Der MTK-GPS-Stopp der Pike
  konnte die Hauptschleife des Provider-Prozesses blockieren — nach jedem
  Stopp mit vorherigem Fix blieb er als Zombie, und jeder spätere
  GPS-Start lief ins Leere („draußen kein Empfang", 25-s-Hänger der App
  nach einem Trackwechsel). `geoclue-provider-hybris-hal` r9 stoppt auf
  einem Helfer-Thread, beendet nach dem Stopp den Prozess (der nächste
  Start aktiviert ihn frisch per D-Bus) und hat einen Wachhund für die
  Hauptschleife. Im Dist-Ordner liegen App und Provider passend zusammen.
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
  Die Statistik ist Teil des Wanderungs-Datensatzes (seit 1.5.0, Schlüssel
  `hike` in den QSettings): alle 5 Minuten, bei Display-aus, Pause, beim
  Verlassen der Kartenseite und beim Beenden der App gesichert; beim
  Fortsetzen einer nicht beendeten Wanderung kommt alles zurück. Verworfen
  wird sie erst, wenn die Wanderung beendet wird (Stop-Button → Ja →
  Zusammenfassung) oder beim Start „Nein" zur Fortsetzen-Frage gesagt wird.
  *Dauer* in der Zusammenfassung = die Spielzeit der Statistik (wie auf der
  Statistikseite), falls noch kein on-track-Fix vorlag die Zeit seit dem
  ersten Play. Bis 1.4.16 galten stattdessen ein 12-h-Limit und „Verlassen
  der Kartenseite verwirft".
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
* **Kurs über Grund / course-up** (seit 1.4.13, Basis seit 1.4.16, `src/qml/heading.js`):
  **Primäre Quelle ist der Kurs des Empfängers** (RMC, `position.directionValid`/
  `direction` — der Provider liefert ihn über sein Velocity-Interface, das
  Qt-Plugin abonniert es direkt beim Provider). Er wird **ohne Tempo-Sperre**
  benutzt: das Tempo des Empfängers ist auf der Pike unbrauchbar als Tor — es
  liest sich Minuten lang 0,0 m/s, während man langsam geht, und der Kurs war
  dabei jedes Mal richtig (Journal 13.12.; mit der 0,5-m/s-Sperre von 1.4.14
  stand die Karte 2,5 min falsch). Steh-Rauschen fängt stattdessen die
  Kurven-Bestätigung ab: Abweichungen über **50°** zählen erst, wenn der
  **nächste** Fix innerhalb ±50° ebenso zeigt — ein einzelner Ausreißer dreht
  die Karte nie; eine bestätigte Kurve wird direkt übernommen (bei ~180° wäre
  ein Blending mehrdeutig). Kleine Abweichungen werden mit jedem Fix zu
  **30 %** eingerechnet (Zeitkonstante ~1 s bei 2 Hz).
  *Korrektur zu 1.4.13:* dort stand, der Empfängerkurs erreiche
  die App nie (der geoclue-Master habe kein Velocity) — das Journal des
  Draußen-Tests zeigte `receiver course = 100 deg` auf fast jeder Positionszeile;
  der Master ist für die Daten gar nicht im Weg.
  **Fallback ohne Empfängerkurs** (andere Provider): zurückgelegte Wegstrecke —
  ein Kursschritt braucht mindestens **8 m** Weg vom Ankerpunkt (mit der
  Genauigkeit wachsend bis 30 m: 2,5 × Genauigkeit), unter 0,5 m/s (aus den
  Positionen gerechnet) gilt man als stehend. 1.4.13 hatte nur diesen Fallback
  mit 10 m — der erste Draußen-Test (~10 m über die Terrasse, vor und zurück)
  blieb knapp darunter, die Karte drehte nie.
  Fixes ohne Evidenz setzen nur den Anker. Der angezeigte Kurs ändert sich nur
  in Schritten von mindestens **1°** (kein Neuzeichnen für Grad-Rauschen); die
  Journalzeile kommt nur bei echter Änderung und höchstens alle 3 s (1.4.13
  loggte mit jedem Fix, weil NaN → NaN für QML eine Änderung ist).
  Verhalten: Beim Losgehen dreht die Karte mit dem ersten Fix, der einen Kurs
  trägt; nach einer scharfen Kurve nach zwei Fixes (~1 s bei Display-an).
  **Pause → Karte nordausgerichtet** (Nutzerwunsch; Journal `course none ->
  map north-up (paused)`), beim Fortsetzen nordausgerichtet, bis der erste
  Kurs kommt. Das Journal meldet `gpxhike: course N deg from receiver |
  receiver M deg | speed X m/s` und in der Positionszeile `receiver course =
  N deg at X m/s`. **Kein Umschalter** (immer Gehrichtung, sobald ein Kurs
  da ist); 1.4.12 (nordausgerichtet, ohne Keeper) liegt für den Vergleich in
  `gpxhike-dist/experimental/`.
  Bis 1.4.12 war die Karte **nordausgerichtet** (bewusst einfach; „das
  GPS-Heading beim Wandern ist zu unzuverlässig“) — die Draußen-Tests vom
  13.12. haben das widerlegt (seit 1.4.14 der Kurs des Empfängers).
* Projektion: lokale equirectangular-Näherung um den Kartenmittelpunkt
  (für Wanderdistanzen mehr als genau genug).
* Batterie: GPS mit 2 Hz bei Display an, alle 10 s bei Display aus. Im
  Pause-Modus ist das GPS komplett aus; die App hält dann den letzten
  Kartenstand eingefroren. Der größte Verbraucher im Play-Modus ist der
  GPS-Chip selbst (MT6630 beim Tracking ~20–30 mA), nicht die App —
  Software-seitig lässt sich nur die Zahl der Aufweckungen und die Arbeit
  pro Fix reduzieren (geschehen: Fix-Drossel, kein Neuzeichnen ohne Display,
  Culling, keine Animationen ohne Display).
* Bei sehr langen Tracks (> ~10.000 Punkte) dauert eine Neuberechnung der
  Distanz je GPS-Update ein paar Millisekunden — unkritisch; das Zeichnen
  kostet dank Culling nur noch so viel wie der sichtbare Trackteil;
  Abschnitte, die über den Rand hinausreichen, werden je Abschnitt
  abgeschnitten (Liang-Barsky) statt weggelassen.

## Lizenz

GPL-3.0-or-later, siehe `LICENSE`. Basiert auf dem
[asteroid-helloworld](https://github.com/AsteroidOS/asteroid-helloworld)
-Template und den qml-asteroid-Komponenten.