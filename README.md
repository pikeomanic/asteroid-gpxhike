# asteroid-gpxhike

Wander-Navigation entlang eines GPX-Tracks für **AsteroidOS** (Qt6-Nightlies,
getestet für Polar M600 / „pike").

*English:* GPX track navigation for AsteroidOS smartwatches (Qt 6 nightlies,
tested on the Polar M600 / “pike”): follow a preloaded GPX track with
automatic scaling, off-track alarm, turn alerts, track recording, heart rate
and statistics — offline, nothing is uploaded. This README is in German; the
English change log is in `CHANGELOG.md`, the Yocto build files and the patches
for the GPS stack in `yocto/`. License: GPL-3.0-or-later, see “Lizenz” at the
end of this file.

Concept, curation and test by human, coding and documentation 99,9% LLM.
Hiking 100% by human ;) Get outside and have fun!

## Funktionsumfang

* **Titelleiste, Detailseite, Aufzeichnen** (Titelleiste/Aufzeichnen seit
  2.0.0, Detailseite seit 2.1.0): Die Trackliste trägt oben eine
  Titelleiste mit dem Launcher-Symbol und **„GPXHike"**, darunter
  **„Trackauswahl"**, dann die Zeilen der GPX-Dateien und als letzte Zeile
  **„Track aufzeichnen"** (Aufzeichnungsmodus, eigene Seite, s. u.).
  Ein **Tippen auf einen Track startet ihn nicht mehr**, sondern öffnet
  seine **Detailseite** eine Ebene weiter rechts (`TrackDetailPage.qml`):
  oben links der Pfeil zurück (oder Wisch vom rechten Rand), oben rechts
  der **Papierkorb**, darunter der **Dateiname** (zwei Zeilen), die
  **Gesamtstrecke** (ganzer Track, wie „Bis Ziel" formatiert; die Datei
  wird erst nach dem Einschieben geparst, ein langer Track stört das
  Wischen nicht), der Schalter **„reverse"** und unten **„Tour starten"**.
  **reverse** gehört jetzt zu genau dieser Tour (pro Track für die
  Sitzung gemerkt, Standard aus): Der Track wird in umgekehrter Richtung
  gegangen — Start und Ziel tauschen, Längen, Höhenprofil und
  Abzweig-Warnung folgen von selbst (Kopie der Segmente/Punkte in `gpx.js
  reverseTrack`, die Datei bleibt unverändert). Die Richtung gehört ab
  Play zur Wanderung (Datensatz-Feld `reverse`), Fortsetzen erhält sie;
  läuft eine Wanderung auf diesem Track, zeigt der Schalter ihre Richtung
  und ist gesperrt. **Löschen**: „Track %1 von der Uhr löschen?" → Ja
  löscht die Datei (`GpxFileList::deleteTrack` entfernt nur `.gpx`-Dateien
  direkt in den Track-Ordnern) und kehrt zur Liste zurück, Nein bleibt auf
  der Seite; der Track der **laufenden** Wanderung wird nicht gelöscht
  (Hinweis: erst die Wanderung beenden). **„Tour starten"** lädt den Track
  und zeigt die Karte — die Detailseite weicht, die Karte liegt wie zuvor
  direkt auf der Liste, der Wisch zurück führt also weiterhin zur Liste
  mit dem Stop-Button.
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
  zwischen 500 m (herausgezoomt) und 50 m (hineingezoomt) um — in der
  imperialen Längeneinheit (seit 1.9.0) 1500 ft / 150 ft, gerundete Werte,
  die den metrischen ungefähr entsprechen — und schaltet den
  automatischen Zoom ab; die Einstellung gilt für die laufende Navigation,
  bis der Button erneut gedrückt wird. Wird ein Track (erneut) ausgewählt,
  ist zuerst immer der ganze Track zu sehen und der Zoom steht wieder auf
  automatisch (seit 1.4.1).
* **Statistikseite** (seit 1.4.0): Wisch vom rechten Rand nach links (der
  rechte Rand-Indikator zeigt es an) oder der Pfeil rechts neben der Uhrzeit
  (seit 1.4.1) öffnet sie, zurück mit dem üblichen Wisch nach rechts. Sie
  zeigt die aktuelle Uhrzeit, die zuletzt ermittelte Höhe, die bisherige
  Dauer (Summe der Play-Zeit seit dem ersten „on track“; seit 1.8.0-r2
  zuerst, wie auf der Abschlussseite), die **tatsächlich gegangene Strecke**
  (eine Nachkommastelle; seit 1.9.0 ein Kilometerzähler über die
  GPS-Positionen mit Evidenz — Umwege neben dem Track und der Rückweg
  zählen, Steh-Drift und GPS-Sprünge nicht; bis 1.8.0 die Strecke entlang
  der Trackprojektion), die noch bis zum Trackende zu gehenden Kilometer
  (vor dem Start die
  **Gesamtstrecke**, seit 1.8.0-r2), seit 1.8.0 die **noch zu absolvierenden
  Höhenmeter „+ Hm ↑“ / „+ Hm ↓“**, seit 1.8.0 die
  **Durchschnittsgeschwindigkeit „Ø Tempo“** (gegangene Strecke / Dauer)
  und die daraus hochgerechnete Restdauer (Reststrecke /
  Durchschnittstempo). Siehe unten. Seit 1.8.0 liegen die
  Zeilen in einer scrollbaren Liste: auf der eckigen Pike (240 px) ist
  alles auf einmal sichtbar, auf runden Uhren wird gescrollt. Das Zahnrad
  oben rechts ist seit 1.8.0 etwas kleiner (38 statt 48 px) und sitzt seit
  r2 auf einer Mittellinie mit dem Pfeil oben links. Die Buttons liegen
  ausdrücklich über der Liste (`z: 1`) — in r1 lag die Liste über ihnen
  und schluckte jede Berührung (r2-Fix). Seit 1.9.0 folgen alle Werte der
  **Längeneinheit** der Einstellungen (m / km oder Fuß / Meilen, unten).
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
  nicht übernommen. Seit 2.2.0 folgt darunter — nur on track mit aktuellem
  Fix, gleiche Schrift und Größe — die **Anzeige des nächsten Abzweigs**
  (Symbol + Entfernung; seit 2.3.0 ohne weiteren Abzweig die **Zielflagge**
  mit der Entfernung bis zum Ziel, eigener Punkt im Funktionsumfang).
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
* **Track aufzeichnen** (seit 2.0.0, Aufzeichnungsmodus ohne geladenen
  Track): Die Zeile „Track aufzeichnen" (letzte Zeile der Liste; ohne
  Tracks steht der Button unten allein) startet die Aufzeichnung sofort
  und öffnet die **Aufzeichnungsseite** (`RecordPage.qml`): **Uhrzeit**,
  **gegangene Strecke** (Kilometerzähler von `stats.js`, ganze Meter unter
  einem Kilometer), **vergangene Zeit** (Spielzeit ohne Pausen, `m:ss` /
  `h:mm:ss`) und **aktuelle Höhe** (GPS, MSL, Berg wie auf der Karte:
  grün mit aktuellem 3D-Fix, sonst grau) **groß** in der Mitte; rechts
  oben klein **SAT n/m** und darunter der **Puls** (wie auf der
  Kartenseite); oben links der Zurück-Pfeil; unten **klein** Play/Pause
  und Stop; zwischen Zahlen und Buttons „Warte auf GPS" (Aufzeichnung
  ohne verlässlichen Fix — es wird dann nichts aufgezeichnet) bzw.
  „Pausiert". Der Stop-Button fragt **auf dieser Seite**:
  „Wollen Sie die Aufzeichnung nun beenden?" — Nein schließt nur die
  Nachfrage.
  * **Punkte:** Nur Fixes mit Evidenz; ein Punkt je 4 m Bewegung oder —
    stehen bleibend — einmal pro Minute (eine Pause zeigt sich in den
    Zeitstempeln, ohne die Datei zu fluten); schneller als 7 m/s ist ein
    GPS-Sprung (Punkt verworfen, der Weg startet neu); nach jeder Pause,
    Empfangslücke und jedem Sprung ein neues `<trkseg>`
    (`record.js`). Die **Strecke** ist der Kilometerzähler über die Fixes
    wie bei der Wanderung (seit 1.9.0), sofort gestartet; der **Puls**
    geht in einen eigenen Verlauf (`recordHr`) — der der Wanderung bleibt
    unberührt. Mit Display aus fragt GPS während der Aufzeichnung alle
    2 s statt 10 s an (die Strecke ist hier die Aufzeichnung).
  * **Beenden → Ja:** Der Weg wird als **`<jjjj-MM-tt_hhmmss>.gpx`**
    (lokale Startzeit, sortierbar) in den Track-Ordner geschrieben
    (`GpxFileList::recordDir`: der erste vorhandene Suchordner, sonst
    `$HOME/gpx` — angelegt, wenn nötig; atomar via `QSaveFile`), erscheint
    in der Liste und kann später wie jeder Track gegangen werden (der
    eigene Parser liest ihn). Danach die **Zusammenfassung**
    („Aufzeichnung beendet": Dauer, Kilometer, „+ Hm" immer „--" — eine
    Aufzeichnung hat kein Track-Profil, und die GPS-Höhe rauscht zu sehr
    für das Schwellenverfahren —, Ø Tempo, Ø/Max Puls, Kalorien). Ohne
    einen einzigen Punkt wird nichts gespeichert.
  * **Wie eine Wanderung:** Verlassen der Seite pausiert (Stop-Button und
    Pfeil auf der Liste, der Name darunter); Datensatz alle 5 Minuten
    sowie bei Pause/Display-aus/Verlassen/Ende in den QSettings; beim
    Start „Wollen Sie die Aufzeichnung %1 fortsetzen?". **Eine Sitzung
    zur Zeit:** Während einer Aufzeichnung fragt die Trackwahl erst, ob
    die Aufzeichnung beendet werden soll (und umgekehrt); beide dürfen
    gleichzeitig **pausiert** sein — die offene Seite entscheidet, wohin
    Fixes und Pulsmessungen gehören, die Nachfragen beim Start kommen
    nacheinander.
* **asteroid-fitbase** (seit 2.0.0; `fitbasebridge.{h,cpp}`, Context-
  Property `fitbase`, nach dem Muster von asteroid-workout): Ist fitbase
  installiert (Desktopeintrag oder App-Bibliothek), kommen **Geschlecht,
  Alter und Körpergewicht von dort** — beim Start und bei jedem Display-an
  neu gelesen; die Einstellungsseite zeigt die drei Zeilen **nur lesend**
  (Hinweis „Persönliche Daten von asteroid-fitbase") und behält, was
  dieser App gehört: Längeneinheit, Herzfrequenzmessung an/aus und Messrate
  sowie neu das **„Rucksackgewicht / Ausrüstung"** (0–40 kg, Standard 10;
  wird zum Körpergewicht addiert, `prefs.js totalWeight`). Ohne fitbase
  bleibt alles wie zuvor („Körpergewicht + Ausrüstung" enthält die
  Ausrüstung schon). Beendete **Wanderungen und Aufzeichnungen** landen
  zusätzlich im **vereinheitlichten Workout-Speicher**
  (`~/.asteroid-workouts/<jjjj-MM-tt>-<hhmmss>-hike.json`, Format
  „asteroid-workout" v1, Typ `hike`: Strecke, Spielzeit, Kalorien, TRIMP —
  Banister wie fitbase ihn rechnet (`hr.js trimp`, Ruhepuls aus fitbases
  Tabelle, Standard 60), Ø/Max Puls, Pulsverlauf. Unbekannte Werte sind
  `null`.
* **Wanderung und Fortsetzen** (seit 1.5.0): Eine Wanderung beginnt mit dem
  ersten **Play** in einem Track und endet **nur ausdrücklich**. Bis dahin
  hält die App den Track und alles darin Gesammelte (Statistik, letzte
  Position, seit 1.7.0 auch den Herzfrequenz-Verlauf) — auch über Schließen der App, einen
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
    Seit 1.8.0 zeigt die Zusammenfassung **sechs Zeilen**: Dauer, Gegangen
    (seit 1.9.0 die **tatsächlich gegangene Strecke**),
    „+ Hm ↑ | + Hm ↓“ (seit 1.9.0 die **tatsächlich absolvierten
    Höhenmeter**: Schwellenverfahren 10 m über die Höhenwerte des Tracks an
    der projizierten Position jedes Fixes — der Rückweg zählt, ein Track
    ohne `<ele>` zeigt „--“; bis 1.8.0 die Höhenmeter des zurückgelegten
    Abschnitts auf dem Track, Min/Max von Start- und Endposition),
    „Ø Tempo“ (Durchschnittsgeschwindigkeit),
    „Ø Puls | Max Puls“ (gewichteter Mittelwert und Maximum des
    Herzfrequenz-Verlaufs) und „Kalorien“ (Keytel, siehe unten). Fehlende
    Daten stehen als „--“ (Track ohne `<ele>`, keine Herzfrequenzmessung,
    Statistik nie gestartet). Die beiden Höhenmeter- und die beiden
    Puls-Werte teilen sich je eine Zeile (zwei Beschriftung/Wert-Paare
    nebeneinander), damit alles auf 240 px passt.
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
  * **Längeneinheit**: „m / km“ oder „ft / mi“ (Antippen wechselt; seit
    1.9.0 **Fuß und Meilen**, die gängigen Maße des englischsprachigen
    Raums — bis 1.8.0 stand hier „yd / mi“, ohne dass eine Anzeige es
    verwendete).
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
  *Hinweis:* Die Einstellungen werden gespeichert und wirken für die
  **Herzfrequenzmessung** (seit 1.7.0: Ein/Aus, Messrate, Alter → HFmax),
  seit 1.8.0 für die **Kalorienberechnung** der Zusammenfassung
  (Geschlecht, Alter, Gewicht) und seit 1.9.0 für die **Längeneinheit
  aller Anzeigen** (unten).
* **Längeneinheiten Fuß / Meilen** (seit 1.9.0): Mit „ft / mi“ in den
  Einstellungen zeigen **alle** Längen- und Tempoangaben der Karte, der
  Statistikseite und der Zusammenfassung imperiale Maße (`units.js`, reine
  Formatierung — gerechnet wird unverändert in Metern, kein Einfluss auf
  den Akku): Abstand zum Track in ganzen Fuß, Maßstab in Fuß (10-ft-Raster)
  bis eine Meile, darüber Meilen mit einer Nachkommastelle; Höhe, ± Genauigkeit
  und Höhenmeter in ganzen Fuß; gegangene Strecke / Bis Ziel in Fuß unter
  1000 ft, darüber Meilen mit zwei Nachkommastellen (ab 10 mi ganze);
  Ø Tempo in **mph**. Die Standard-Zoomstufen sind **150 ft** (nah) und
  **1500 ft** (fern) — runde Werte, die den metrischen 50 m / 500 m grob
  entsprechen (45,7 m / 457 m).
* **Abzweig-Warnung** (seit 1.9.0): Kurz vor einer **markanten Änderung der
  Hauptrichtung** des Tracks — mutmaßlich eine Abzweigung — vibriert die
  Uhr **einmal kurz** (derselbe kurze ngfd-Impuls wie beim Abweichungs-Alarm,
  aber nur einmal). Die Abzweigungen werden **einmal pro Track beim Laden**
  bestimmt (`turnalert.js`): Richtung **vor** und **nach** jedem Stützpunkt
  als Peilung über je 30 m Track (eine Sehne, nicht zwischen Nachbarpunkten)
  — ein schmaler, gewundener Naturpfad ändert zwar ständig die Richtung,
  seine **Hauptrichtung** (die Sehne) bleibt aber ungefähr gleich, die
  Windungen heben sich auf; eine Abzweigung dreht die Sehnen davor und
  danach um mehr als **45°** gegeneinander, das ist eine Richtungsänderung
  mit Nachhaltigkeit. Benachbarte Punkte einer Abzweigung ergeben einen
  Abzweigpunkt (der mit dem größten Winkel), Abzweigungen unter 25 m am
  Stück eine Entscheidung; Abzweigungen in den ersten/letzten 30 m des
  Tracks werden nicht gemeldet. **Regel pro Fix:** nur „on track“ (≤ 10 m);
  ein Abzweigpunkt warnt, wenn er höchstens **12 m voraus** liegt (seit
  2.2.0, zuvor 5 m — Wunsch des Nutzers: 10–15 m vorher) oder
  zwischen zwei Fixes passiert wurde (bei Display-aus kommt nur alle 10 s
  ein Fix = alle ~12–15 m — dann erwischt das 12-m-Fenster die Abzweigung
  meist schon mit dem Fix davor, die Vibration kommt zwischen 12 m davor und
  im ungünstigsten Fall knapp danach; der GPS-Takt wird dafür bewusst nicht
  erhöht, Akku). Jeder Punkt
  warnt **einmal**; erst mehr als 40 m entfernt (ohne ihn zu queren) ist er
  wieder scharf — auf dem Rückweg ist die Abzweigung wieder eine
  Entscheidung. Sprünge der Projektion (Serpentinen, > 60 m zwischen zwei
  Fixes), Phasen ohne Evidenz und Pausen überbrücken nichts. Kein Sensor,
  kein höherer GPS-Takt: pro Fix ein paar Vergleiche. Journal:
  `gpxhike: track turns (…): N …` beim Laden, `gpxhike: turn alert: 162 deg
  right at 111 m along, 11 m ahead` beim Warnen. Parameter oben in
  `turnalert.js` (45°, 30 m, 12 m, 40 m).
* **Anzeige des nächsten Abzweigs** (seit 2.2.0, Wunsch des Nutzers): Auf
  der Kartenseite steht **klein unter der Genauigkeitsanzeige** („± N m“),
  in gleicher Schrift und Größe und wie der Statusblock rechtsbündig, ein
  **Symbol mit der Entfernung bis zum nächsten Abzweigpunkt** in
  Gehrichtung: „56 m“ in ganzen Metern bis 100 m, darüber in 10-m-Schritten
  („350 m“, ruhiges Bild bei 2 Hz), ab 1 km „1.2 km“ (eine Nachkommastelle
  wie „Bis Ziel“); imperial „182 ft“ / „0.93 mi“ (`units.js fmtAhead`). Das
  Symbol (`TurnIcon.qml`) besteht aus einer **vertikalen Linie — die
  Gehrichtung — und einer zweiten Linie, die ungefähr in die Abbiegerichtung
  abzweigt**: schräg nach oben (leicht, ~45°), gerade zur Seite (90°) oder
  schräg nach unten (scharf, deutlich mehr als 90°), jeweils links oder
  rechts — **sechs Symbole**, gewählt nach dem Winkel des Abzweigpunkts
  (`turnalert.js kindOf`: leicht unter 67,5°, normal unter 135°, scharf ab
  135°). Die Seite ist relativ zur Gehrichtung (auf dem Rückweg zeigt ein
  Abzweigpunkt nach links, der hin rechts lag). Farbe grün wie die
  Genauigkeit, schwarze Kontur wie die Statuszeilen. **Die Anzeige erscheint
  nur „on track“ mit aktuellem Fix**: neben dem Track (> 10 m), ohne
  Empfang (Fix-Timeout, keine Evidenz) und in Pause ist nichts zu sehen.
  Ein Abzweigpunkt zählt bis 5 m dahinter noch als der nächste („0 m“),
  damit GPS-Zittern an der Abzweigung die Anzeige nicht zwischen „0 m“ und
  dem übernächsten Abzweig flackern lässt; ob der Vibrationshinweis dafür
  noch aussteht, spielt keine Rolle.
  * **Zielflagge** (seit 2.3.0, Wunsch des Nutzers): Liegt kein Abzweigpunkt
    mehr vor uns (hinter dem letzten Abzweig, oder ein Track ganz ohne
    Abzweigungen), zeigt dieselbe Zeile die **kleine Zielflagge** (Mast mit
    dreieckiger Fahne, `TurnIcon` „finish“) **mit der Entfernung bis zum
    Ziel** — in gleicher Weise formatiert wie die Abzweig-Entfernung (ganze
    Meter bis 100 m, 10-m-Schritte, „1.2 km“) und bis „0 m“ am Ziel. Die
    Zeile ist damit während der ganzen Navigation on track sichtbar.
  * **Reverse-Modus** (seit 2.0.0, Schalter auf der Detailseite): Der Track
    wird beim Laden physisch umgedreht (`gpx.js reverseTrack`), d. h.
    Abzweigpunkte, deren Seite, Entfernungen und das Ziel gehören von
    vornherein zur Richtung, in der wir laufen — die Abzweig-Warnung, die
    Anzeige des nächsten Abzweigs und die Zielflagge funktionieren dort
    unverändert (die frühere Links-Abzweigung kommt vom Start des
    umgedrehten Tracks aus als Rechts-Abzweigung; die Flagge zählt zum
    alten Start hinunter). Geprüft im Logiktest (umgedrehter Track) und im
    Smoke-Test (Wanderung auf dem umgedrehten Testtrack).
* **Herzfrequenzmessung** (seit 1.7.0): misst über den Puls-Sensor der Uhr
  (PPG), und **nur**, wenn zwei Dinge zusammenkommen: die Wanderung läuft
  (**Play**) *und* die Messung ist in den Einstellungen eingeschaltet.
  Ausschalten — auch während der Wanderung — stoppt sie sofort, wieder
  Einschalten startet sie; **Pause** stoppt sie wie das GPS.
  * **Maximale Herzfrequenz:** HFmax = 208 − 0,7 × Alter, aus dem Alter der
    Einstellungen — neu berechnet bei jedem Speichern der Einstellungen und
    bei jedem App-Start (40 Jahre → 180).
  * **Messrate:** *kontinuierliche Messung* = der Sensor läuft im
    Play-Modus dauerhaft und liefert in seinem eigenen Takt; jeder Wert
    wird sofort angezeigt. *Ein Mal pro Minute* = der Sensor wird nur zum
    Beginn jeder Minute für ein Zeitfenster (30 s) eingeschaltet und der
    erste gültige Wert übernommen (PPG dazwischen aus, Strom sparen). Am
    Gerät gemessen: Ein kalt gestarteter Sensor meldet zuerst Werte ohne
    Messung (bpm 0) und braucht **13–16 s bis zum ersten brauchbaren Wert**
    (warm: unter 1 s) — daher 30 s Fenster statt der ursprünglich 15 s.
    Werte ohne Messwert (Uhr nicht getragen) zählen nie.
  * **Anzeige** auf der Kartenseite rechts, etwas über der
    Distanzangabe: kleines **Herz**, rechts daneben die **Schläge pro
    Minute** ohne Einheit. Das Herz ist **rot, solange gerade gemessen
    wird** (kontinuierlich: die ganze Play-Zeit; einmal pro Minute: nur
    während der Messfenster), sonst **grau** — so auch in der Pause.
    Schrift **grau** als Standard — auch unterhalb aller Zonen und ohne
    aktuellen Messwert (dann der letzte Wert) — und farbig nach dem Anteil
    an HFmax: **blau** 58–68 %, **grün** 69–78 %, **gelb** 79–88 %, **rot**
    ab 89 %. Vor dem ersten Wert einer Play-Phase steht „--“. Die Anzeige
    bleibt sichtbar, solange die Messung eingeschaltet ist: In der Pause
    steht der letzte Wert in grau da (wie die Höhe); beim Verlassen der
    Kartenseite wird er zurückgesetzt. (Seit r3: Herz und Schrift eine
    Stufe größer; seit 1.8.0 auf Wunsch nochmals: Herz `l(7,5)`, Wert
    `l(7)`.)
  * **Verlauf:** pro Minute ein Wert (kontinuierlich: der Durchschnitt der
    gerade vergangenen Minute; ein Mal pro Minute: die Messung) wird mit
    der Wanderung gespeichert — im Wanderungs-Datensatz, d. h. er überlebt
    App- und Uhr-Neustart und geht beim Fortsetzen weiter (für spätere
    Auswertungen). Minuten ohne Messwert entfallen.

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
  grundsätzlich verworfen, nicht nur die ersten drei — genauer: älter als
  2 min („old“), mit älterem Zeitstempel als der zuletzt angenommene Fix
  („older“) oder wörtliche Wiederholung (gleiche Sekunde, gleiche
  Position, „repeat“); reine Vergleichslogik in `fixstamp.js` (seit 2.3.0).
* **Zeitstempel aus der HAL-Uhr** (seit 2.3.0): Der GPS-HAL stempelt Fixes
  mit `mktime()` über die UTC-Felder der NMEA-Sätze in der Zone des
  Provider-Prozesses — auf der M600 lag **jeder Fix einer Sitzung 1 h (im
  Sommer 2 h) vor der Systemuhr** (Journal `age = -3608 s`), westlich von
  UTC läge er Stunden dahinter. Frische Fixes dürfen deshalb nicht an
  ihrem Zeitstempel scheitern: Die App nimmt einen Fix, der nach Systemuhr
  frisch ist, auch wenn sein Zeitstempel „älter“ als der des letzten ist
  (die Stempel haben die Uhr gewechselt — bis 2.2.0 wären dann alle Fixes
  bis zu einer Stunde lang verworfen worden); Journal einmalig `fix
  timestamps ahead of the system clock by N s (HAL clock) -- accepted`.
  Dazu der Provider-Patch `0006` (`geoclue-provider-hybris-hal` r10): Ein
  Zeitstempel, der mehr als 60 s von der Systemuhr abweicht, wird durch
  die Systemuhr ersetzt (plausible bleiben = echter Messzeitpunkt) — damit
  stimmen die Stempel für alle Konsumenten mit `Date.now()` überein.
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
Kataloge liegen in `i18n/asteroid-gpxhike.<sprache>.ts` — 52 Texte: App-Name,
Titelleiste („GPXHike“, „Trackauswahl“), die Detailseite (seit 2.1.0: „Tour
starten“, „Gesamtstrecke“), „reverse“, „Track aufzeichnen“,
Hinweise („Warte auf GPS", „Tippen für Start", „Pausiert", Fehlermeldungen),
die Statistik- und Zusammenfassungs-Beschriftungen (seit 1.8.0 auch „+ Hm ↑“,
„+ Hm ↓“, „Ø Tempo“, „Ø Puls“, „Max Puls“, „Kalorien“), die Nachfragen (Wanderung/Aufzeichnung beenden bzw. fortsetzen, Track
löschen) und die Einstellungen (seit 2.0.0 mit „Rucksackgewicht /
Ausrüstung“, „Körpergewicht“ und dem fitbase-Hinweis). Enthalten: **de, en, fr, es, it, nl,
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

Todo: Derzeit bekomme ich weder BT noch WLAN auf der Pike aktiviert. Es soll in einem der nächsten nightlys aber möglich werden.
Dann Überlegungen anstellen, wie ggf. über eine Brücke zum Smartphone oder einen einfachen FTP oder E-Mail Client der
Upload von GPX-Dateien benutzerfreundlicher gestaltet werden kann.

## Wichtig: GPS-Voraussetzungen

Das offizielle pike-Nightly enthält die GPS-Kette **nicht** im Image
(`geoclue`, `geoclue-provider-hybris-hal`, `qtpositioning`,
`qtpositioning-geoclue` …). Die App zieht sie zwar als RDEPENDS, aber opkg
auf der Uhr kann sie nicht aus dem Nichts auflösen — es braucht eine
**kuratierte IPK-Menge mit geprüfter Abhängigkeits-Schließung**:

```bash
# Komplettpaket aus dem GitHub-Release laden (12 IPKs + install.sh + verify.sh,
# App 2.3.0-r1, Provider r10, qtpositioning-geoclue r2):
# https://github.com/pikeomanic/asteroid-gpxhike/releases/tag/v2.3.0
unzip asteroid-gpxhike-2.3.0-dist.zip && cd asteroid-gpxhike-2.3.0
sha256sum -c SHA256SUMS               # Pakete prüfen (Windows: z. B. certutil -hashfile <ipk> SHA256)
./install.sh                          # läuft ÜBER ADB (kein ssh nötig); Windows: install-windows.cmd
```

Wer selbst baut, findet die gleiche Menge im lokalen Build-Baum
(`~/asteroidos/gpxhike-dist/`, unten „Bei Bedarf neu bauen").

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

1. App „GPX Wanderung“ im Launcher starten → Trackliste unter der
   Titelleiste (Logo, „GPXHike“, „Trackauswahl“, seit 2.0.0) mit den
   Zeilen der GPX-Dateien; letzte Zeile **„Track aufzeichnen“** →
   Aufzeichnungsmodus (Schritt 9). Läuft eine Wanderung oder Aufzeichnung,
   liegt der Stop-Button über der gedimmten Liste (Schritt 8), rechts oben
   der Pfeil zurück zur laufenden Sitzung.
2. Track antippen → **Detailseite** (seit 2.1.0): Dateiname (zwei Zeilen),
   **Gesamtstrecke**, Schalter **„reverse“** (Standard aus; gehört zu
   genau dieser Tour und bleibt für die Sitzung gemerkt: der Track wird in
   umgekehrter Richtung gegangen, Start und Ziel getauscht, die Datei
   bleibt; ab Play gehört die Richtung zur Wanderung), oben rechts der
   **Papierkorb** („Track %1 von der Uhr löschen?“ → Ja löscht die Datei
   und kehrt zur Liste zurück, Nein bleibt auf der Seite; der Track einer
   laufenden Wanderung wird nicht gelöscht — Hinweistext, erst die
   Wanderung beenden), oben links der **Pfeil zurück** zur Liste (ebenso
   Wisch vom rechten Rand). Unten **„Tour starten“** → Kartenvorschau
   (die Detailseite weicht; Wisch zurück von der Karte führt zur Liste).
3. Play (unten) → GPS wird aktiv, nach dem Fix zentriert die Karte auf die
   eigene Position und skaliert automatisch (mindestens 50 m Radius); sobald
   ein Kurs über Grund bekannt ist, dreht sich die Karte in Gehrichtung
   (seit 1.4.13). Ist die **Herzfrequenzmessung** eingeschaltet (seit
   1.7.0), läuft sie ab jetzt: Herz mit Schlägen pro Minute rechts
   über der Distanzangabe („--“, bis der erste Wert da ist; das Herz ist
   rot, solange der Sensor gerade misst, sonst grau).
4. Pause (unten) → GPS aus **und Herzfrequenzmessung aus** (die Herz-Anzeige
   bleibt mit dem letzten Wert in grau stehen), die Karte nordausgerichtet; **Punkt, Höhe und
   Abstand werden grau wie bei Empfangsverlust** (seit 1.5.2 — bis 1.5.1
   blieben sie grün, weil der letzte Fix weiter als „aktuell" zählte), die
   Position selbst bleibt als Kartenmitte. Play → weiter; die alte Position
   bleibt grau, bis der erste neue Fix da ist.
5. Zoom-Button (unten links über dem Maßstab) → schaltet zwischen 500 m und 50 m
   um (bleibt so bis zur erneuten Betätigung; eine neue Trackauswahl zeigt
   wieder den ganzen Track).
6. Pfeil rechts neben der Uhrzeit oder Wisch vom rechten Rand nach links →
   Statistikseite (Uhrzeit, Höhe, Dauer, gegangen, bis Ziel — vor dem
   Start die Gesamtstrecke —, + Hm ↑/↓, Ø Tempo, Restzeit);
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
   **Ja**: Zusammenfassung (Dauer, gegangene Kilometer, + Hm ↑/↓ des
   zurückgelegten Abschnitts, Ø Tempo, Ø Puls, Max Puls, Kalorien) → **OK** →
   Trackliste für den nächsten Track. Ohne Play (nur Vorschau angesehen)
   ist alles wie zuvor verworfen.
8. **App geschlossen und wieder geöffnet** (während einer Wanderung):
   „Wollen Sie die Wanderung {Name} fortsetzen?“ → **Ja**: Karte mit allen
   Daten, pausiert (Play startet das GPS); **Nein**: Wanderung verworfen.
9. **Track aufzeichnen** (seit 2.0.0): Die Zeile startet die Aufzeichnung
   sofort und öffnet die Aufzeichnungsseite — groß Uhrzeit, gegangene
   Strecke, vergangene Zeit (ohne Pausen) und Höhe, rechts oben klein SAT
   und Puls, unten klein **Play/Pause** und **Stop**. Der Zurück-Pfeil
   pausiert und führt zur Liste (Stop-Button und Pfeil zurück, der Name
   der Aufzeichnung darunter). **Stop** → „Wollen Sie die Aufzeichnung nun
   beenden?“ → **Nein**: bleibt auf der Seite; **Ja**: der Weg wird als
   `<jjjj-MM-tt_hhmmss>.gpx` in den Track-Ordner geschrieben, die
   Zusammenfassung „Aufzeichnung beendet“ erscheint → **OK** → Liste (der
   neue Track steht darin). Beim nächsten Start mit unbeendeter
   Aufzeichnung: „Wollen Sie die Aufzeichnung {Name} fortsetzen?“.
   Während einer Aufzeichnung muss sie erst beendet werden, bevor ein
   Track geladen wird (und umgekehrt).
10. **Einstellungen mit asteroid-fitbase** (seit 2.0.0): Ist fitbase
    installiert, zeigt die Einstellungsseite Geschlecht, Alter und
    Körpergewicht **nur lesend** aus fitbase (Pflege dort, einmal für alle
    Sport-Apps) und bietet zusätzlich das **„Rucksackgewicht /
    Ausrüstung“** (Standard 10 kg) an, das intern zum Körpergewicht
    addiert wird. Beendete Wanderungen und Aufzeichnungen landen
    zusätzlich als Workout (`hike`) in `~/.asteroid-workouts/`.

## Logik-Tests (ohne Uhr)

`tests/gpxtest.qml` testet GPX-Parsing, Track-Geometrie, die
Bounding-Boxes fürs Karten-Culling, die Zustandsmaschine des
Abweichungs-Alarms, die Wanderungs-Statistik (`stats.js`, Track-Längen,
Projektions-Fortschritt, `pointAhead`, `pointTriangleDist`, `clipSegment`,
`fixevidence.js`), den Kurs über Grund (`heading.js`: Empfängerkurs,
Positions-Fallback) und die Wanderung mit Datensatz (`hike.js`: Beginnen,
Datensatz inkl. laufender Spielzeit, Einlesen/Prüfung mit JSON-typischem
`null` statt `NaN`, Dauer der Zusammenfassung), die Einstellungen
(`prefs.js`: Defaults, Validieren/Clampen, JSON-Roundtrip, Draft-Vergleich;
seit 1.7.0 HFmax = 208 − 0,7 × Alter und die Zonen an den Prozentgrenzen
für zwei Alter) und den Herzfrequenz-Verlauf (`hr.js`: kontinuierlich =
Mittelwert der Minute, einmal pro Minute = Direktmessung, Werte ohne
Messwert und Artefakte zählen nie, Flush bei Pause/Speichern mit
gewichteter Zusammenführung, wenn in derselben Minute weitergemessen wird,
Minuten ohne Wert entfallen, Umschalten der Messrate, JSON-Restaurierung
mit Prüfung/Sortierung, Aktualität; Verlauf im Wanderungs-Datensatz inkl.
alter Datensätze ohne Verlauf; seit 1.8.0 gewichteter Mittelwert und
Kalorien nach Keytel ohne VO2max — Koeffizienten, Vorzeichen, Grenzen),
seit 1.8.0 außerdem die `<ele>`-Werte der GPX-Punkte (`gpx.js`:
Parsing inkl. selbstschließender Punkte und `<rtept>`, Müll → NaN),
Höhenprofil, interpolierte Höhe und Höhenmeter (`elevationFrom`:
Schwellenverfahren 10 m, Rauschen auf flachem Boden, Lücken zwischen
Segmenten, clampen, Abschnitte ohne Daten, Nettodifferenz am Ende) sowie
Ø Tempo, Bis-Ziel-vor-Start (`remainingOrTotal`) und die neuen
Formatierungen (`stats.js`), seit 1.9.0 den **Kilometerzähler über die GPS-Positionen**
(`stats.js`: Anker-Schritt 8 m bzw. 2,5 × Genauigkeit bis 30 m, Steh-Drift
unter 0,3 m/s und Sprünge über 7 m/s zählen nicht, Neustart nach Pause und
ohne Evidenz), die **absolvierten Höhenmeter** (`stats.js`: Schwellenverfahren
10 m über die Höhenwerte an der projizierten Position, Rest am Ende, Sprung-
und NaN-Behandlung, Datensatz inkl. Alt-Datensätze ohne Hm), die **Einheiten**
(`units.js`: metrische Strings unverändert, Fuß/Meilen in allen Varianten, Zoom-
stufen) und die **Abzweig-Erkennung** (`turnalert.js`: L-Form, Zickzack-Pfad,
sanfte Kurve, 60°-Knick, Spitzkehre, zwei Abzweigungen 60 m bzw. Ecken 15 m
auseinander, Randzonen, sparsamer Track; Warnregel: 12-m-Fenster (seit 2.2.0,
5 m zuvor), einmal pro
Abzweigung, Scharfstellen nach 40 m, Rückweg, Sprung, off track, Creepen,
Display-aus-Takt; seit 2.2.0 die **Anzeige des nächsten Abzweigs**:
`nextTurn`/`distanceAhead` vorwärts und rückwärts, 0 m bis 5 m hinter einem
Abzweigpunkt, nichts hinter dem letzten / ohne Abzweige, `kindOf` an den
Klassengrenzen (67,5°/135°), `fmtAhead` metrisch und imperial; seit 2.3.0 die
**Zielflagge** `FINISH`/`goalAhead` (vorwärts, rückwärts, am Ziel und darüber
hinaus, NaN), ein **umgedrehter Track** (`reverseTrack`: Abzweigpunkte bei
Länge − 120 m / Länge − 60 m, Seite gespiegelt, nächster Abzweig und Ziel aus
der Gegenrichtung) und die **Stale-Regel** `fixstamp.js`: fremder Zeitstempel
(> 2 min vor der Systemuhr), erster Fix auch 1 h voraus angenommen, „old“,
„older“ am selben Takt, „repeat“ in derselben Sekunde, neue Position in
derselben Sekunde, der Uhrwechsel in beide Richtungen)
mit dem Host-Qt aus dem SDK (426 Checks, läuft headless; seit 2.0.0 auch
`reverseTrack`, das reverse-Flag der Wanderung, Rucksackgewicht/totalWeight,
TRIMP/hrCourse und `record.js`: Dateiname, Punktregeln, GPX-Schreiber inkl.
Escaping und erneutes Parsen, Datensatz-Roundtrip, Validierung):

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
`QtPositioning`, seit 1.7.0 `QtSensors` — dort nur noch als Stub für den
Stand-in der Kontext-Property `gpxHrSensor`) und fährt eine komplette Session durch: Track wählen →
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
Stubs für ListRow, OptionCycler, IntSelector, LabeledSwitch, Switch); seit
1.7.0 die Herzfrequenzmessung (Stand-in für die C++-Kontext-Property
`gpxHrSensor` = Stub `HrmSensor`, der wie der echte Sensor nur bei
laufendem Sensor Werte liefert; Minutenraster und Fenster für den
Test auf 6 s / 5 s verkürzt): HF aus → kein Herz, Sensor bleibt bei Play
aus → HF während der Navigation eingeschaltet → Fenster sofort offen,
Sensor an, „--“ grau, Layout (Herz links vom Wert, Zeile über der
Distanz, rechtsbündig mit ihr) → Messwert 100 = 56 % grau, Fenster zu,
Sensor aus, Werte kommen nicht mehr an → nächstes Fenster vom
Minutenraster von selbst → Wert ohne Messwert wird ignoriert, Fenster
schließt nach der Zeit (Minute entfällt) → kontinuierlich: jeder Wert
sofort, blau/grün/gelb/rot/grau an den Zonengrenzen, Zonen folgen dem
Alter (HFmax 159) → 15 s ohne Wert: letzter Wert grau → Pause speichert
die angefangene Minute (identisch zu einem mit denselben Werten gefütterten
Referenz-Record) → Play: „--“, neuer Wert → Verlauf im
Wanderungs-Datensatz → Liste → Chevron: Verlauf zurück → ausgeschaltet:
sofort aus, Verlauf bleibt → wieder an → Wanderung beendet: Verlauf weg.
Seit r3 (+3): Herz rot genau während der Sensor misst (zwischen den
einmal-pro-Minute-Fenstern grau, Wert behält seine Zonenfarbe), Herz und
Wert in l(6.5), Pause = Zeile bleibt mit letztem Wert in grau und grauem
Herz, Fortsetzen einer pausierten Wanderung zeigt „--“ mit grauem Herz.
Seit 1.8.0 (+19): der Testtrack trägt `<ele>` (600/630/700 // 650/620 →
ganzer Track 100/80 m, ab dem ersten on-track-Punkt 70/80 m) — Profil
geparst, `trackAlong` folgt den Fixes, Statistikseite mit sieben Zeilen in
der richtigen Reihenfolge und den richtigen Werten, die 2-km-Regel (ganzer
Track, wenn weit weg), Track ohne `<ele>` und kein Profil → „--“, Zahnrad
38,4 px, Zeilen im Flickable zentriert und auf 240 px komplett sichtbar;
Abschlussseite mit sechs Zeilen (Höhenmeter des zurückgelegten Abschnitts
aus erneut gelesener GPX, Tempo aus dem Datensatz, „--“ ohne
Herzfrequenz, Paar-Zeilen ohne Überlappung), für die zweite Wanderung
Puls-Mittelwert/-Maximum und Kalorien gegen aus dem Datensatz gerechnete
Werte; Herz 18 px, Wert 16,8 px.
Seit 1.8.0-r2 (+9): Statistikseite auch einmal **vor Play** (Bis Ziel =
Gesamtstrecke „0.3 km“, + Hm = ganzer Track, Dauer/Gegangen/Ø Tempo/Restzeit
„--“), die neue Zeilenreihenfolge, Zahnrad und Pfeil auf einer Mittellinie
und symmetrisch zu den Rändern, und ein **z-aware Check „kein Button
abgedeckt“** auf Karten-, Statistik-, Einstellungs- und Abschlussseite (ein
interaktives Element über einem Vorfahren des Buttons, das seine Mitte
überdeckt → FAIL; in r1 lag die Zeilenliste über Pfeil und Zahnrad und
schluckte jede Berührung — die Gegenprobe ohne `z: 1` meldet beide Buttons
„under statsList z=0“).
Seit 1.9.0 (+22): die Erwartungen „Gegangen“ folgen dem Kilometerzähler (die Sprünge des Tests
sind keine gegangene Strecke), die Höhenmeter der Zusammenfassung kommen aus dem
Datensatz (hin und zurück gezählt); eine zweite Wanderung geht in plausiblen Schritten
(3 m, dann 6 m pro Fix, 3 m Genauigkeit) den Track entlang: 9/18/30/42/51 m gezählt,
die Abzweigung des Testtracks (111 m) warnt bei 7,6 m davor genau einmal (Buzz-Zähler
+1, Punkt entscharft, kein zweiter Buzz beim Creepen; bis 1.9.0 warnte sie bei 4,6 m —
seit 2.2.0 gilt das 12-m-Fenster, 13,6 m davor noch nichts), und die imperialen Einheiten:
beim Umschalten während der Navigation stehen Höhe „1969 ft“, „± 10 ft“, Abstand „0 ft“ und
der Maßstab in Fuß auf der Karte, Zoom 1500 ft, die Statistikseite in ft/mph
(„167 ft“ gegangen), zurück auf metrisch wieder Meter.
Zusätzlich wird die Geometrie aller Beschriftungen
der Karten-, Statistik-, Nachfrage- und Zusammenfassungsseite gegen die
240-px-Kreisscheibe geprüft (die untere Hälfte der Statistikseite seit
1.8.0 nur noch protokolliert — dort wird auf runden Uhren gescrollt).
Seit 2.2.0 (+44): die **Anzeige des nächsten Abzweigs** — die sechs Symbole
isoliert (Abzweiglinie −45/−90/−135° links, 45/90/135° rechts, 20 × 16 px
bei 16 px Schrift), die Zeile auf der Kartenseite versteckt vor dem Start,
ohne Fix, 12 m neben dem Track, ohne Evidenz, 1 km daneben, nach Fix-Timeout,
in Pause und hinter dem letzten Abzweig; on track gezeigt mit Layout (unter
der Genauigkeit, gleicher rechter Rand, Symbol links vom Text auf
derselben Mittellinie, gleiche Schriftgröße, innerhalb der Kreisscheibe),
zählt 56/14/8/5/3 m herunter, „15 ft“/„9 ft“ imperial, „0 m“ an der
Abzweigung, die Seite zeigt alle sechs Arten + 10-m-Raster und „1.2 km“;
der Buzz kommt jetzt bei 7,6 m und bei 11,2 m vor der Abzweigung, kein
zweiter beim Creepen; die Wanderung dafür wird sauber beendet.
Seit 2.3.0 (+20): die **Zielflagge** als Symbol (`isFlag`, Abzweig 0°, 20 × 16 px),
die Seiten-Abbildung „finish“ + „2.5 km“, hinter dem letzten Abzweig des Testtracks
die Flagge mit der Entfernung bis zum Ziel (Länge − Position); die **Reverse-
Wanderung**: Testtrack mit dem Schalter auf der Detailseite umgedreht, auf dem
umgedrehten Segment 2 zeigt die Zeile die Abzweigung als **Rechts**-Abzweigung
(21/16/12 m), hinter dem letzten Abzweig die Flagge mit 22 m bis zum alten Start,
am Ziel „0 m“; die **Zeitstempel aus der HAL-Uhr**: ein Fix 1 h vor der Systemuhr
wird angenommen (als fremd markiert, Journal einmalig), danach ein Fix auf der
Systemuhr wieder angenommen (neu verankert, bis 2.2.0 wäre er als „older“
gefallen), eine wörtliche Wiederholung und ein älterer Zeitstempel weiterhin
verworfen. Der Stub liefert jetzt Sekunden-Zeitstempel wie das echte Plugin.
421 Checks, ~5½ min Laufzeit (seit 2.0.0 auch Titelleiste, reverse, Löschen,
der ganze Aufzeichnungsablauf, Fortsetzen-Frage, fitbase-Modus der
Einstellungen, Workout-Export; seit 2.1.0 die Detailseite: Inhalt, Layout
ohne Überlappung auf 240 px, reverse pro Track, Löschen von dort, Pfeil
zurück, gesperrter Schalter bei laufender Wanderung, Fortsetzen von der
Seite; die Stubs spiegeln das echte Qt: das QML-`coordinate`
hat kein `altitudeValid` — der Test prüft das eigens, seit 1.4.4):

```bash
tests/host/run.sh     # erwartet: "SMOKE ALL PASSED"
```

## Design-Hinweise / Grenzen

* **Herzfrequenzmessung (seit 1.7.0):** Sensor ist QtSensors' `QHrmSensor`
  — dieselbe Sensorart wie in **asteroid-health** und
  **asteroid-skedaddle** (dort: `import QtSensors` + `HrmSensor {
  onReadingChanged: reading.bpm }`). **Bei uns wird der Sensor aber in C++
  erzeugt** (`main.cpp`: `new QHrmSensor`, als Kontext-Property
  `gpxHrSensor` an QML gegeben) und **absichtlich nie zerstört**; QML
  schaltet ihn nur (`Binding` auf `active`, `Connections` für die Signale).
  Grund (am Gerät gemessen, `tests/watch/hrmcheck.cpp`): Das **Zerstören
  eines einmal gestarteten `QHrmSensor` stürzt ab** — der Destruktor läuft
  durch, dann SIGSEGV am Ende von `QObject::~QObject` (ob aktiv, gestoppt
  oder längst gestoppt; nie gestartet = harmlos, nie zerstört = sauberer
  Exit 0). Ein in QML deklarierter Sensor würde beim Engine-Teardown bei
  *jedem* App-Ende nach einer Messung zerstört — Signal 11 statt Exit 0,
  und zwar bevor das `onDestruction` der Wurzel (`persistHike`) liefe.
  Seit r2 kein `import QtSensors` mehr in QML. Auf der Uhr läuft die
  Kette: Qt-Bibliothek `libQt6Sensors` (`qtsensors`) → Qt-Backend
  `libqtsensors_sensorfw.so` (`qtsensors-plugins`) → `sensorfwd`
  (`sensorfw`) → hybris-hrm (`sensorfw-hybris-hal-plugins`). Alle Pakete
  sind laut `watch-packages.txt` bereits im Image; das Rezept nennt sie
  trotzdem als `RDEPENDS`, `DEPENDS += qtsensors` +
  `find_package(Qt6 Sensors)` sorgen für die Build-Abhängigkeit. Kein
  ANT+/BLE.
  * **Steuerung** (`main.qml`): `hrWanted` = Play **und** in den
    Einstellungen eingeschaltet — die eigentliche Bedingung. `hrSampling`
    ist das, was der Sensor bekommt (`active: app.hrSampling`): bei
    kontinuierlicher Messung während der ganzen Play-Phase, bei „ein Mal pro
    Minute“ nur während des offenen Fensters `hrWindow`. Alle Zustände
    werden von `applyHrMeasurement()` aus den Startbedingungen neu
    abgeleitet (Play/Pause, gespeicherte Einstellungen, Fenster zu/auf) —
    jede Änderung einer Bedingung muss dort hindurch.
  * **Ein Mal pro Minute:** das Fenster öffnet sich zum Anfang jeder
    Wanduhrminute (dieselbe Minute-Rasterung wie der Verlauf in `hr.js`),
    die Verzögerung wird bei jedem Trigger neu zum nächsten Minutenanfang
    berechnet (kein Driften); nach 30 s ohne gültigen Wert schließt es
    wieder, die Minute entfällt. (r1 hatte 15 s — zu kurz, gemessen am
    Gerät: 13,4–16,3 s bis zum ersten Wert.)
  * **Anzeige-Regeln** (r3, nach dem ersten Handgelenk-Test): Die Zeile ist
    sichtbar, solange die Messung in den Einstellungen eingeschaltet ist —
    auch in der Pause. Das Herz ist **rot nur, solange der Sensor gerade
    misst** (`hrSampling`: kontinuierlich die ganze Play-Phase, einmal pro
    Minute nur während der Fenster), sonst grau. Der Wert: „--“ bis zum
    ersten Wert einer Play-Phase (bei Play und beim Einschalten während der
    Navigation zurückgesetzt), sonst der letzte Wert — farbig nach Zone,
    solange er aktuell ist (15 s / 150 s) **und** navigiert wird; in der
    Pause grau wie die Höhe. Beim Verlassen der Kartenseite wird der Wert
    zurückgesetzt. Herz und Schrift seit r3 in `l(6.5)` (vorher 5.5 / 6).
  * **Logik** in `hr.js` (rein, getestet): ein Wert pro Minute,
    kontinuierlich der gerundete Mittelwert; bei Pause/Speichern wird die
    angefangene Minute festgehalten, weitere Messungen derselben Minute
    werden **gewichtigt zusammengeführt** (sonst ginge bei einer Pause von
    wenigen Sekunden der erste Teil der Minute verloren). Werte ohne
    Messwert und über 250 bpm zählen nie.
  * **Grenzen / noch zu prüfen:** Am Gerät bestätigt (13.12., Harness
    `tests/watch/hrmcheck.cpp`): `sensorfw.hrmsensor` wird gefunden,
    startet fehlerfrei und liefert am Handgelenk 95–100 bpm (Genauigkeit
    Low → Medium → High). Offen ist der Praxistest der App selbst (Journal:
    `heart rate sensor on`, `heart rate minute N bpm`). HFmax folgt der
    Tanaka-Formel (208 − 0,7 × Alter), die Zonen sind in ganzen Prozenten
    mit Rundung ausgewertet (58–68 % blau usw., lückenlos). Der Verlauf
    wird seit 1.8.0 auf der Abschlussseite ausgewertet: gewichteter
    Mittelwert (Minuten nach Zahl der Messungen gewichtet, `HR.avgWeighted`),
    Maximum und **Kalorien nach Keytel** (`hr.js kcalPerMinute`, Keytel et
    al. 2005, J Sports Sci 23(3), die Varianten **ohne VO2max**: Männer
    EE (kJ/min) = −55,0969 + 0,6309·HF + 0,1988·kg + 0,2017·Alter, Frauen
    EE = −20,4022 + 0,4472·HF − 0,1263·kg + 0,07471·Alter; kcal = kJ/4,184).
    **Jede gespeicherte Minute des Verlaufs zählt als eine Minute mit ihrem
    Wert** (kontinuierlich: der Minutenmittelwert; einmal pro Minute: die
    Messung); Minuten ohne Messwert kosten nichts; eine durch Pause
    abgebrochene Minute zählt als ganze (höchstens eine pro Pause).
    Geschlecht, Alter und Gewicht (+ Ausrüstung, wie eingetragen) kommen aus
    den Einstellungen beim Beenden der Wanderung. Nie negativ (die
    Männerformel wird unterhalb von etwa 80 bpm bei leichtem Körper
    negativ), Werte ohne Messwert und Artefakte zählen nie. Beispiel
    (Logiktest): männlich, 75 kg, 40 Jahre, 120 bpm → 43,59 kJ/min =
    10,42 kcal/min. War die Messung nur zeitweise an, erfasst der Wert nur
    diesen Zeitraum.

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
* **GPS-Dienst braucht r10** (seit App 2.3.0; r9 genügte seit App 1.4.7): Der MTK-GPS-Stopp der Pike
  konnte die Hauptschleife des Provider-Prozesses blockieren — nach jedem
  Stopp mit vorherigem Fix blieb er als Zombie, und jeder spätere
  GPS-Start lief ins Leere („draußen kein Empfang", 25-s-Hänger der App
  nach einem Trackwechsel). `geoclue-provider-hybris-hal` r9 stoppt auf
  einem Helfer-Thread, beendet nach dem Stopp den Prozess (der nächste
  Start aktiviert ihn frisch per D-Bus) und hat einen Wachhund für die
  Hauptschleife. r10 ersetzt außerdem unwahrscheinliche Zeitstempel der HAL
(mehr als 60 s von der Systemuhr entfernt — auf der M600 1 h voraus)
durch die Systemuhr (Patch `0006`, siehe „Zeitstempel aus der HAL-Uhr“).
Im Dist-Ordner liegen App und Provider passend zusammen.
* **Statistik-Definitionen** (`src/qml/stats.js`): Alles beginnt mit dem
  ersten „on track“-Fix der Wanderung (≤ 10 m zum Track). dessen Startpunkt
  ist die **früheste Trackposition innerhalb des 10-m-Radius** (projiziert
  auf den nächstgelegenen Trackabschnitt) — bei einer Rundtour liegt das
  Ziel genauso nah, dann zählt der Start. Danach wird bei mehreren fast
  gleich nahen Trackpositionen (Serpentinen, Rundtour: Start/Ziel innerhalb
  8 m) diejenige mit dem kleinsten Abstand zur letzten Position genommen
  (kein Zurückspringen am Rundungsschluss). *Bis Ziel* und *Restzeit*
  rechnen nur mit der Strecke ab dem Startpunkt, nie mit dem davor
  liegenden Teil des Tracks. Vor dem ersten „on track“-Fix (oder ohne
  Position) zeigt *Bis Ziel* seit 1.8.0-r2 die **Gesamtstrecke** des
  Tracks (`Stats.remainingOrTotal`) — die Tour liegt dann komplett vor
  einem; „--“ nur ohne Track. *Gegangen* ist
  ein Odometer über die auf den Track projizierte Position (nächstliegender
  Trackpunkt, Fortschritt entlang des Tracks); GPS-Zappeln unter 20 m wird
  nicht gezählt, Hin- und Rückweg zählen beide. *Bis Ziel* ist die
  Restlänge des Tracks ab der projizierten Position (Segmente werden als
  ein durchgehender Weg behandelt, Lücken zwischen `<trkseg>` zählen als
  Verbindungsstück). *Dauer* ist die Summe der Play-Zeit seit dem ersten
  „on track“ (Pausen zählen nicht). *Restzeit* = Reststrecke /
  Durchschnittstempo, erst ab 50 m gegangen und 60 s Dauer (sonst „--“).
  *Ø Tempo* (seit 1.8.0) = gegangene Meter × 3600 / Spielzeit in ms
  (`Stats.speedKmh`, Pausen ausgeschlossen), „x,x km/h“, „--“ vor dem
  Statistikstart. *„+ Hm ↑/↓“* (seit 1.8.0) = die **noch zu
  absolvierenden Höhenmeter** ab der projizierten Trackposition bis zum
  Ziel, aus den `<ele>`-Werten der GPX-Punkte (`gpx.js elevationProfile/
  elevationAt/elevationFrom`): Änderungen zwischen Trackpunkten zählen erst,
  wenn sie die **Schwelle von 10 m** (`GPXJS.ELE_THRESHOLD_M`, Wunsch des
  Nutzers) vom letzten gezählten Niveau überschreiten — das wird dann das
  neue Bezugsniveau (GPS-Aufzeichnungen wackeln pro Punkt um einige Meter,
  eine einfache Summe bläht die Zahl um ein Vielfaches auf; Logiktest: ±3 m
  Rauschen auf flachem Boden → 0 m mit, 12 m ohne Schwelle). Der Rest am
  Ende (unter der Schwelle) wird ebenfalls angerechnet, damit **↑ − ↓ immer
  die Nettodifferenz** des Abschnitts ist (Starthöhe + ↑ − ↓ = Zielhöhe).
  Lücken zwischen `<trkseg>`-Segmenten zählen wie bei `trackLengths` als
  Verbindungsstück. **Basis ist die nächstliegende Tangente auf dem Track**
  wie bei den anderen Werten (`main.qml trackAlong`: die Trackposition
  jedes Fixes mit Evidenz, auch vor dem Statistikstart, beim Fortsetzen aus
  dem Datensatz); ist der Track **mehr als 2 km entfernt** (oder gibt es
  keine Position), wird der **ganze Track (Start – Ziel)** gerechnet
  (Regel des Nutzers). **Aktualisiert wird nur beim Öffnen der
  Statistikseite** (`refreshElevation` in `onStatsRequested`), nicht mit
  jedem Fix. Ein Track ohne `<ele>`-Werte zeigt „--“. Die **Abschlussseite**
  rechnet denselben Weg für den **zurückgelegten Abschnitt** (von der
  Startposition der Wanderung bis zur Endposition auf dem Track;
  Nutzerentscheidung), die GPX wird dafür erneut gelesen, wenn der Track
  nicht mehr geladen ist (Beenden von der Trackliste).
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

**GPL-3.0-or-later** — dieselbe Lizenz wie
[asteroid-skedaddle](https://github.com/beroset/asteroid-skedaddle). Der
vollständige Lizenztext steht in `LICENSE`; die Quelltexte tragen den Header
„entweder Version 3 der GPL oder jede spätere Version”.
Copyright (C) 2026 Heino Schneider.

Die App basiert auf dem
[asteroid-helloworld](https://github.com/AsteroidOS/asteroid-helloworld)
-Template (Copyright (C) 2019 Florent Revest, GPL-3.0-or-later) und benutzt
zur Laufzeit die Komponenten von
[qml-asteroid](https://github.com/AsteroidOS/qml-asteroid) (LGPL-2.1).

**Patches:** Die Änderungen an Fremdprojekten unter `yocto/appends/` (und
ihre Duplikate in `gps-fixes/`) stehen unter der Lizenz des jeweiligen
Zielprojekts — eine Änderung kann nicht freier sein als der Code, den sie
ändert. Copyright der Änderungen: (C) 2026 Heino Schneider.

| Dateien unter `yocto/appends/` | Zielprojekt | Lizenz |
|---|---|---|
| `asteroid-launcher/0001-compositor-do-not-close-gesture-overriding-apps.patch` | [asteroid-launcher](https://github.com/AsteroidOS/asteroid-launcher) — `src/qml/compositor/compositor.qml`, Copyright (C) 2015 Florent Revest | BSD-3-Clause |
| `geoclue-provider-hybris-hal/0001 … 0006*.patch`, `geoclue-providers-hybris.service`, `geoclue-hybris-gpsperms.service`, `99-geoclue-gps.rules` | [geoclue-providers-hybris](https://github.com/mer-hybris/geoclue-providers-hybris) | LGPL-2.1-or-later |
| `geoclue-provider-hybris-hal/mtk-gps-epo`, `mtk-gps-epo.service`, `mtk-gps-epo.timer` | angelehnt an `mooneye-gps` aus [AsteroidOS/meta-smartwatch, PR #382](https://github.com/AsteroidOS/meta-smartwatch/pull/382) (ScanuNicco) | MIT |
| `qtpositioning-geoclue/0001-satellite-always-broadcast.patch` | [qtpositioning-geoclue](https://github.com/beroset/qtpositioning-geoclue) — Copyright (C) 2016 Jolla Ltd, Aaron McCarthy | LGPL-3.0-only |
| `recipes/asteroid-gpxhike/asteroid-gpxhike_git.bb`, `*.bbappend` | dieses Projekt | GPL-3.0-or-later |
