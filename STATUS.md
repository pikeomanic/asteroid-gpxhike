# Projektstatus asteroid-gpxhike

> ⚠️ **Draußen-Tests: Ich bin dabei NICHT live dabei** (Nutzer, 13.12.: das USB-Kabel ist zu kurz für die
> ADB-Verbindung). Draußen-Test → danach Uhr ran, **Journal von der Uhr ziehen** (`journalctl … | grep gpxhike`,
> ohne `--user`, Pitfall 33) und auswerten; nichts per adb streamen. Das gilt für jeden Praxistest.
>
> Stand: 13.12.2026, 13:45 — **1.5.2 eingefroren (Tag `v1.5.2`, Release-Ordner `~/asteroidos/releases/
> asteroid-gpxhike-1.5.2/` + Windows-Kopie: Dist, Launcher-IPK, Quellarchiv, SHA256SUMS, BINARIES.md5 mit vier
> Binärdateien, restore.sh). Darauf 1.6.0 (auf Uhr 1 installiert, Headless-Ladetest sauber): Einstellungsseite
> hinter dem Zahnrad oben rechts auf der Statistikseite — Längeneinheit m/km | yd/mi; Herzfrequenzmessung /
> Kalorienverbrauch ein/aus (Standard aus); Messrate kontinuierlich | einmal pro Minute (Standard einmal pro
> Minute), Geschlecht, Alter (10–100, Standard 40), Körpergewicht + Ausrüstung (20–200 kg, Standard 75) — die
> letzten vier sichtbar, aber inaktiv und blass, solange die Messung aus ist; „Speichern“ unten disabled bis
> zur Änderung; Verlassen mit ungespeicherten Änderungen → „Änderungen speichern?“ (ja/nein) über der
> Statistikseite; QSettings-Schlüssel `settings` (JSON). AsteroidOS-Controls OptionCycler/LabeledSwitch/
> IntSelector/ListRow (auf der Uhr im Plugin vorhanden, qmldir geprüft). 14 neue Texte × 9 Kataloge. Tests:
> Logik 233/233, Smoke 174/174 — der Smoke-Test fand zwei echte Bugs (Draft nur beim Sauber→Geändert-Übergang
> gemeldet; Property-Initialwerte feuern die Änderungs-Handler schon beim Erzeugen). Die Einstellungen
> **wirken noch nicht** (Längeneinheit in den Anzeigen, Herzfrequenz = nächste Schritte Richtung 2.0).**
> Zuvor 12:15 — **Draußen-Test mit dem gepatchten Plugin bestanden (11:42–11:55: mehrere
> Pause/Play- und Listen-Runden, 313 Satellitenzeilen, 0× „stale"). Zwei Kleinigkeiten behoben: (a) App
> **1.5.2**: Pause = kein aktueller Fix → Punkt, Höhe, Abstand grau wie bei Empfangsverlust (bis 1.5.1
> blieben sie grün); Play hält die Alt-Position grau bis zum ersten neuen Fix. (b) Plugin
> **`qtpositioning-geoclue` r2**: Broadcast-Subscription wird sofort bei Stop getrennt (r1: bis zu 30 s
> weitere Signale nach Pause, da der Timer von jedem Update neu gestartet wurde). Beides auf Uhr 1
> installiert (App-IPK ersetzt 1.5.1 im Haupt-Dist, Plugin r2 ersetzt r1; verify.sh ok; Nutzer-Instanz
> pausiert weiter gelaufen → 1.5.2 greift nach dem nächsten Start). Tests Logik 219/219, Smoke 152/152.
> Nutzerfrage nach Klick-Verzögerung: unten (Abschnitt 1.5.2) eingeordnet.**
> Zuvor 11:40 — **Fehler nach dem Draußen-Test von 1.5.1 an der Wurzel behoben: Nach jedem
> Stop/Start der Satellitenquelle (Pause → Play, Trackliste → Pfeil → Play) lieferte sie ~1 s und verstummte
> → 15 s später „satellite info is stale“, SAT grau, Alarm pausiert (Positionen kamen weiter). Ursache im
> Stock-Qt-Plugin `qtpositioning-geoclue` r0: ohne Fix abonniert es den Satelliten-Broadcast (zuverlässig),
> mit gültigem Provider eine provider-spezifische Verbindung — und die stirbt nach einem Neustart. Drinnen
> (kein Fix) deshalb nie reproduzierbar. Fix: bbappend + Patch (immer Broadcast; Stop trennt die Verbindung),
> `qtpositioning-geoclue` r1 gebaut, im Haupt-Dist (ersetzt r0, verify.sh ok), **auf Uhr 1 installiert**;
> mit einem cross-kompilierten Testprogramm auf der Uhr verifiziert (Start-Stopp-Start: Sat 2 Hz ohne
> Unterbrechung). App unverändert 1.5.1. Nutzer-Instanz (im Grau-Zustand) von mir beendet → Datensatz
> bleibt, Fortsetzen-Frage beim nächsten Start. Draußen-Beweis: nächster Pause/Play-Test.**
> Zuvor 11:15 — **1.5.1-r1 auf Uhr 1 installiert (Headless-Ladetest sauber, kein
> Wanderungs-Datensatz auf der Uhr → keine Fortsetzen-Frage). Erster Handgelenk-Test von 1.5.0:
> „Funktioniert super!“ Drei kleine Wünsche umgesetzt: Chevron nach rechts oben auf der abgedunkelten
> Trackliste (direkt zurück zur Karte, pausiert), Chevron nach links oben auf der Statistikseite (zurück
> ohne Wisch), Name der Wanderung = Dateiname wie auf dem Startbildschirm (nicht der `<name>` aus der
> GPX; `nameOf` leitet ihn immer aus dem Pfad ab, auch bei alten Datensätzen). Tests Logik 219/219,
> Smoke 150/150; Haupt-Dist jetzt 1.5.1 (verify.sh ok). Nutzer-Instanz lief nicht → kein Neustart nötig.**
> Zuvor 10:45 — **1.5.0-r1 auf Uhr 1 installiert; seit 1.4.16 keine Experimente mehr
> (Basis), das „N“-Symbol ist weg. Neue Funktion „Fortsetzen“: Eine Wanderung beginnt mit dem ersten
> Play und endet nur ausdrücklich — Trackliste mit laufender Wanderung abgedunkelt + Stop-Button →
> „Wollen Sie die Wanderung nun beenden?“ (Ja/Nein, modal) → Ja: Zusammenfassung (Dauer, km) mit OK;
> Datensatz (Track, Statistik inkl. laufender Spielzeit, letzte Position, Höhe) in QSettings `hike`
> (alle 5 min, Pause, Display-aus, Verlassen der Seite, Component.onDestruction) → App-Start mit
> Datensatz: „Wollen Sie die Wanderung {Name} fortsetzen?“ → Ja: Karte pausiert mit allen Daten,
> Nein: verworfen. Neu: hike.js, TextButton, StopButton, QuestionOverlay, SummaryPage, 6 IDs × 9
> Kataloge. Tests: Logik 218/218, Smoke 147/147 (Stub-LayerStack instanziiert jetzt die erste Seite).
> App-IPK im Haupt-Dist jetzt 1.5.0 (verify.sh ok). Nutzer-Instanz (1.4.15) unangetastet → App neu
> starten; Praxistest 1.5.0 am Handgelenk offen.**
> Zuvor 09:45 — **1.4.15-r1 auf Uhr 1 installiert. Zweiter Draußen-Test (1.4.14): „jetzt
> funktioniert es" — gebremst hat das TEMPO des Empfängers (liest bei langsamem Gehen 0,0 m/s, der Kurs war
> dabei jedes Mal richtig; die 0,5-m/s-Sperre ließ die Karte 2,5 min falsch stehen). 1.4.15: keine
> Tempo-Sperre für den Empfängerkurs, Glättung 0,3 je Fix, Kurve ab 50° (±50°), 1°-Schritte, Kurs-Log alle
> 3 s; **Pause → Karte nordausgerichtet**, Resume nordausgerichtet bis zum ersten Kurs. Tests Logik 202/202,
> Smoke 133/133. Nutzer-Instanz (1.4.14) unangetastet → App neu starten. Praxistest 1.4.15 offen.**
> Zuvor 09:00 — **1.4.14-r2 auf Uhr 1 installiert. Draußen-Test von 1.4.13 (Nutzer, 08:34–08:39):
> Karte drehte auf ~10 m Terrassenlauf nie; Keep-alive über den Launcher-Patch hat am Handgelenk
> funktioniert (`back from display-off … app stayed resident`). Journal-Analyse: (a) der Empfängerkurs
> KOMMT in der App an (`receiver course = 100 deg`, 16 von 17 Positionszeilen) — meine 1.4.13-These
> „geoclue-Master ohne Velocity → nie wahr" war falsch (das Qt-Plugin abonniert Position/Velocity direkt
> beim Provider); er ist jetzt die primäre Kursquelle (≥ 0,5 m/s, Glättung 0,2 je Fix, Kurve nach
> Bestätigung durch den nächsten Fix), Positionen nur noch Fallback (Schwelle 10 → 8 m; der Testlauf blieb
> darunter). (b) `course none -> map north-up` kam mit jedem Fix (NaN → NaN gilt als Änderung, 329 Zeilen
> in 4 min) → NaN-bewusste Zuweisung, Kurs-Zeile nur bei echter Änderung/≤ alle 5 s. (c) Ein Wisch öffnete
> die Statistikseite dreimal (`layers = 2/3/4` in 150 ms) → Guard. Tests: Logik 200/200, Smoke 131/131.
> Nutzer-Praxistest mit 1.4.14 offen (App dafür einmal schließen und neu starten).** Zuvor 08:25 — **1.4.13 auf Uhr 1 installiert (Headless-Ladetest sauber, keine QML-Fehler;
> Nutzer-Praxistest am Handgelenk offen). Zwei Experimente auf Nutzerwunsch: 1.4.12 = Keep-alive nur
> noch über den Launcher-Patch, der gpxhike-keeper ist entfernt (Binary, Unit, Resume-Flag, Socket,
> MCE-DBus in der App, Qt6::DBus-Link); Launcher-Patch + bbappend liegen jetzt als Yocto-Snapshot im
> Repo (`yocto/appends/asteroid-launcher/`). 1.4.13 = Karte in Gehrichtung (course-up): der Kurs kommt
> aus den GPS-Positionen (neues `heading.js`), weil der geoclue-Master kein Velocity weiterreicht
> (`position.directionValid` wird nie wahr — im Quelltext belegt); `TrackCanvas.metrics()` dreht die
> Abbildung, ein „N“ kreist um den eigenen Punkt. Kein Umschalter (Experiment); 1.4.12 liegt für den
> A/B-Vergleich neben 1.4.13 in `~/asteroidos/gpxhike-dist/experimental/` (Linux + Windows). Tests:
> Logik 188/188, Smoke 124/124.** Zuvor 12.12.2026, 17:00 — 🔒 Release 1.4.10 eingefroren (Tag `v1.4.10`). **Danach 1.4.11 (nicht auf der Uhr, IPK im
> Dist): Lokalisierung — bis 1.4.10 zeigte jede Uhr ohne deutschen Katalog (en_GB eingeschlossen, also Uhr 1) rohe IDs
> wie „id-stat-walked" statt Text; jetzt englischer Rückfallkatalog + Locale-Katalog in richtiger Reihenfolge, 9
> Sprachen (de en fr es it nl pt pl sv); Host-Test gegen die echten .qm bestätigt.** Details zum Release:
> Tag `v1.4.10` (Commit mit allem seit 1.4.3-r4:
> Höhe, 2 Hz, Pfeil, Clipping/Symbole, Einzelninstanz, Fix-Nachweis v2, Genauigkeit), Yocto-Snapshot im Repo,
> Release-Ordner `~/asteroidos/releases/asteroid-gpxhike-1.4.10/` (IPKs + SHA256 + Quellarchiv +
> restore.sh). Logik 161/161, Smoke 108/108; auf Uhr 1 installiert und vom Nutzer als releasefähig
> bestätigt.** Zweiter Eintrag: 1.4.10-r1 — Genauigkeitsanzeige folgt jetzt dem
> Fix-Timeout wie SAT (ohne Empfang „--" grau statt letztem grünen Wert; Smoke 108/108). Die laufende App
> des Nutzers lief noch mit 1.4.9 — 1.4.10 greift nach dem nächsten Start.** Zuvor 1.4.9-r1 (16:07): Genauigkeit „± N m" unter der SAT-Anzeige
> (grün mit Evidenz, grau als letzter Wert, „--" ohne). Smoke 106/106, Logik 161/161. 1.4.8 im Praxistest
> bestätigt (drinnen 0–3 Satelliten mit Signal → grau, kein Alarm). Die laufende App des Nutzers lief noch
> mit 1.4.8 — 1.4.9 greift nach dem nächsten Start.** Zuvor 1.4.8-r1 (15:43): Schein-Fixes drinnen erkannt (MTK-Motor meldet
> stundenlang 1–8 m „genaue" Fixes bei wandernder Position; SAT-Liste 2 h eingefroren = „SAT hängt"). Ein Fix
> zählt jetzt nur mit ≥ 4 Satelliten mit Signal ≥ 20, frischem und innerhalb 60 s verändertem Satellitenbild
> (fixevidence.js); SAT zeigt „mit Signal / in Sicht". Logiktests 161/161, Smoke 100/100. Uhr aufgeräumt;
> Praxistest drinnen/draußen offen.** Zuvor 1.4.7-r1 + Provider r9 (12:55): Ursache von
> „draußen kein Empfang / Hänger nach Trackwechsel" war der GPS-Dienst: nach jedem Stopp mit vorherigem Fix
> blieb er als Zombie (HAL-Stop blockiert die Hauptschleife), jeder spätere Start lief ins Leere. r9: Stop im
> Helfer-Thread, Prozess-Exit nach dem Stopp, Wachhund; auf der Uhr verifiziert (gps_close → frische
> Aktivierung → gps_init). App: Einzelninstanz-Schutz (flock + Socket; die neue Instanz bittet die alte zum
> Beenden), Keeper relauncht nicht bei laufender Instanz — beide Richtungen auf der Uhr getestet. Uhr
> aufgeräumt; Praxistest draußen offen.** Zuvor 1.4.6-r1 (12:06): **Trackabschnitte werden am Bildschirmrand
> abgeschnitten statt weggelassen (lange Linien wie bei „Testtour-Estia" bleiben sichtbar), Start (offener Ring
> mit Punkt) und Ziel (karierte Flagge) sind markiert, vor der Höhe steht ein Bergsymbol. Logiktests 139/139,
> Smoke 94/94. Uhr aufgeräumt (keine App, kein Keeper, kein Flag, Provider gestoppt) — der Nutzer startet die
> App selbst.** Zuvor 1.4.5-r1 (11:30): **2 Hz bei Display-an (1 Hz war nur die
> App-Drossel; das Plugin klemmt die Property auf 1000 ms, liefert aber 2 Hz) und der Richtungspfeil rückt
> entlang des Tracks vor, wenn er den eigenen Punkt berühren würde. Logiktests 126/126, Smoke 87/87. Uhr
> aufgeräumt (keine App, kein Keeper, kein Flag, Provider gestoppt) — der Nutzer startet die App selbst.**
> Zuvor 1.4.4-r1 (11:02): **Höhe wird angezeigt. Ursache war ein App-Bug
> (`coordinate.altitudeValid` existiert im QML-Typ nicht → immer „no altitude", obwohl die Höhe bis ins
> Qt-Positionsobjekt kam — per Provider-Log, dbus-Mitschnitt und Plugin-Dump bewiesen). Anzeige über Meer
> (abzüglich 47,8 m Geoid). Smoke 84/84, Logik 108/108. Diagnose-Schalter entfernt; Nutzer startet die App zum
> Praxistest selbst.** Zuvor 12.12. morgens — Hypothese „Intervallwechsel setzt Höhenberechnung zurück" durch das
> Journal vom 11.12. widerlegt; „in view" ist nur die GSV-Liste; HAL-Analyse (setzt HAS_ALTITUDE aus dem GGA).
> Davor 11.12.2026 — **1.4.3-r4 AUF UHR 1 INSTALLIERT (Sat-Quelle läuft durchgehend, GPS-Takt erst nach 30 s
> Display-aus langsamer, Alarm nur mit Evidenz, Fix gilt nur 15 s/25 s als aktuell → SAT/Punkt/Entfernung grau ohne
> Empfang, SAT „in use/in view“, Entfernung in Punktfarbe und in Metern; Logiktests 109/109, Smoke 82/82). Davor 1.4.3-r3 (Keeper nur noch auf Verlangen der App, auf der Uhr
> durchgetestet: Start bei Play, Socket-Verbindung, Self-Exit bei User-Beenden, Relaunch nach lipstick-Kill im
> Display-aus, Self-Exit ohne App). Vorher 1.4.1-r1 (Feedback-Runde: Track komplett sichtbar, Pfeil zur
> Statistik, Statistik-Start/Stetigkeit). Logiktests 97/97, UI-Smoke-Test 71/71.**

## 🔒 13.12.2026 — Release 1.5.2 eingefroren (`v1.5.2`) + 1.6.0: Einstellungsseite

### Nutzer
- „Prima, es funktioniert jetzt hervorragend! Ich bin sehr zufrieden. Bitte friere diese Version ein, so dass
  wir jederzeit auf sie zurückkommen können." → Release 1.5.2. Dann: „die nächste Version bekommt ein weiteres
  Feature, so dass wir Version 2 ausrufen können" — zuerst ein Konfigurationsmenü (Zahnrad auf der Statistikseite
  → Seite rechts daneben, AsteroidOS-Stil; Längeneinheit, Herzfrequenz/Kalorien ein/aus, Messrate kontinuierlich /
  einmal pro Minute (inaktiv/blass bis HF an), Geschlecht, Alter, Gewicht (ebenfalls abhängig von HF), „Speichern"
  disabled bis Änderung, beim Verlassen mit Änderungen „Speichern? (ja/nein)", persistent, lokalisiert).

### Release 1.5.2 ✅
- Git: annotierter Tag **`v1.5.2`** auf Commit `85f8e9a` (Author `gpxhike <gpxhike@localhost>` wie bisher).
  Das Repo enthält damit alle Build-Eingaben: `yocto/recipes/…` (PV 1.5.2), `yocto/appends/asteroid-launcher`
  (r2 + Patch), `yocto/appends/geoclue-provider-hybris-hal` (r9 + Patches), `yocto/appends/qtpositioning-geoclue`
  (r2 + Patch).
- Ordner **`~/asteroidos/releases/asteroid-gpxhike-1.5.2/`** (+ Kopie `C:\Users\Heino\gpxhike-release-1.5.2\`,
  Prüfsummen dort verifiziert): `dist/` (Haupt-Dist-Stand 13.12.: App 1.5.2-r1, Provider r9, Plugin r2, Kette,
  install.sh/install-windows.cmd/verify.sh/watch-Listen), `launcher/` (asteroid-launcher r2 — Keep-alive-
  Voraussetzung, bewusst nicht Teil von restore.sh: Compositor-Tausch, Anleitung in RESTORE.md), `source/
  asteroid-gpxhike-1.5.2.tar.gz` (git archive des Tags), `BINARIES.md5` (App `.so` d35e858a…, Provider
  c136ab57…, Plugin f32c1517…, Launcher 98a24ab7…), `SHA256SUMS` über alles, `restore.sh` (prüft SHA256,
  kopiert, stoppt nur den GPS-Dienst — kein Keeper mehr —, installiert mit `--force-downgrade`, vergleicht
  BINARIES.md5), `RESTORE.md` (Inhalt, Restore, Rebuild, Launcher-Hinweis).
- **Zurückkehren:** `cd ~/asteroidos/releases/asteroid-gpxhike-1.5.2 && ./restore.sh` (App auf der Uhr vorher
  schließen); Quellen: `git checkout v1.5.2` (+ `yocto/`-Dateien zurückkopieren, alle vier Zeilen in
  yocto/README.md). Der Haupt-Dist führt jetzt 1.6.0; die 1.5.2-IPKs liegen nur noch im Release-Ordner.

### 1.6.0 — Einstellungsseite
- **Design-Entscheidungen** (wo die Vorgabe Freiraum ließ):
  - *Eintritt:* `IconButton ios-settings` oben rechts auf der Statistikseite (`StatsPage.settingsRequested` →
    `app.openSettings()` → `layerStack.push(settingsLayer)`), also eine Seite weiter rechts; zurück mit dem
    Pfeil oben links **oder** dem üblichen Zurück-Wisch.
  - *„Speichern?" beim Verlassen:* der LayerStack poppt nach dem Wisch **selbst** (Animation →
    `pop(currentLayer)`), eine Seite kann das nicht abfangen → die Nachfrage lebt auf **App-Ebene**
    (`QuestionOverlay` über dem LayerStack); `onCurrentLayerChanged` merkt das Verschwinden der Seite und
    fragt bei `settingsDirty`. Gilt für Pfeil und Wisch gleich. „Ja" speichert, „Nein" verwirft den Draft.
  - *Controls:* echte AsteroidOS-Listenelemente (`OptionCycler` für Einheit/Geschlecht, `LabeledSwitch` für
    HF, `IntSelector` für Alter/Gewicht (Schieberegler mit −/+), `ListRow` für die Messrate — deren Werte
    „kontinuierliche Messung"/„ein Mal pro Minute" passen nicht in den Wert-Slot eines OptionCyclers, daher
    als zweite Zeile mit ‹ › und Antippen zum Wechseln). Auf der Uhr im Plugin `libasteroidcontrolsplugin.so`
    vorhanden (qmldir geprüft: IntSelector, LabeledSwitch, ListRow, OptionCycler, Switch). Liste scrollbar
    (Flickable), „Speichern" fest unten (`TextButton`, disabled + opacity 0,4). Inaktive Reihen: `enabled: false`
    + `opacity: 0.4` (ListRow hat ein opacity-Behavior).
  - *Modell:* Seite bearbeitet einen **Draft** (eigene Properties → Bindings benachrichtigen); `prefs.js`
    (neu, rein): defaults (metric, hr aus, perMinute, male, 40, 75), `sanitize` (Clamp Alter 10–100, Gewicht
    20–200, Enum-Fallbacks), `parse/serialize` (JSON im QSettings-Schlüssel `settings`), `differs`, `applyTo`.
    `main.qml`: `settings` (gespeichert), `settingsDraft`, `settingsDirty`, `settingsItem`, `settingsQuestion`,
    `loadSettings()` im `Component.onCompleted`, `openSettings/saveSettings/discardSettings`.
- **Zwei echte Bugs, vom Smoke-Test gefunden** (Pitfall 39/40):
  1. Draft wurde nur beim Übergang sauber→geändert gemeldet → `app.settingsDraft` blieb beim **ersten**
     geänderten Stand stehen; „Speichern" hätte die späteren Änderungen verloren. Jetzt `touch()` bei jeder
     Draft-Änderung (direkt `Prefs.differs(saved, current())` — das `dirty`-Binding ist beim Handler-Lauf
     evtl. noch nicht neu bewertet).
  2. Property-**Initialwerte feuern die Änderungs-Handler schon beim Erzeugen** der Seite: `touch()` meldete
     die Defaults → `settingsDraft` wurde überschrieben → die Seite lud die Defaults statt des Drafts
     (Wieder-Öffnen zeigte immer die Defaults). Fix: `ready`-Flag (erst nach `applyTo` in
     `Component.onCompleted`).
- **Übersetzungen:** 14 neue IDs × 9 Kataloge (id-settings-title/unit/hr/hr-mode/hr-continuous/hr-minute/sex/
  male/female/age/years/weight/save/save-question); Einheiten „m / km", „yd / mi", „kg" bewusst nicht
  übersetzt. 31 Texte je Katalog.
- **Tests:** Logik **233/233** (+14 prefs.js: Defaults, copy, sanitize/garbage/Clamp, JSON-Roundtrip, parse
  leer/garbage/Array → null, applyTo, differs je Feld, Konstanten). Smoke **174/174** (+22: Zahnrad → Seite
  (3 Layer), Pfeil/Titel/„Speichern" disabled + blass, Defaults in allen Controls, HF aus → vier Reihen
  `enabled === false` + blass, Einheit gewechselt → dirty/Save an/App-Settings unverändert, HF an → Reihen
  aktiv, Messrate/Geschlecht/Alter/Gewicht geändert und an die App gemeldet, HF aus → wieder inaktiv,
  Verlassen mit Änderungen → Seite weg + „Speichern?" über der Statistikseite, Nein → verworfen/nichts
  persistiert, Wieder-Öffnen → Defaults, Ändern → Save → übernommen + persistiert + Save wieder disabled,
  Verlassen ohne Änderung → keine Nachfrage, Wieder-Öffnen → gespeicherte Werte, Neustart-Simulation
  (`loadSettings()` mit Record → Clamp, Garbage → Defaults, leer → Defaults)). Neue Stubs: ListRow (Label
  mit rowMargin wie echt), OptionCycler (zykelt), IntSelector (`increment()/decrement()`), LabeledSwitch
  (toggelt), Switch; qmldir erweitert. Test-Konvention: `clicked()` (ohne Argument) für ListRow-Stubs,
  `clicked(null)` für IconButton-Stubs (MouseArea).
- Build ohne Warnungen (`grep -c 'warning:'` = 0 — Achtung: `grep -i warning` matcht die `-Wformat…`-Flags
  der Kommandozeilen). IPK `asteroid-gpxhike_1.6.0-r1_armv7vehf-neon.ipk` (253 740 B, md5 3d6bb473…) im
  Haupt-Dist (1.5.2-App dort ersetzt; 1.5.2 weiter im Release-Ordner), verify.sh ok. **Installiert 13:38**
  (`1:1.6.0-r1`, `.so` 8828cd67… = Build). Headless-Ladetest: keine QML-Fehler (alle vier Controls aufgelöst),
  `settings loaded: unit metric | hr false perMinute | sex male | age 40 | weight 75`; Instanz gestoppt.
- **Am Handgelenk zu prüfen:** Zahnrad oben rechts auf der Statistikseite trifft nichts (die Uhrzeit der
  Spalte sitzt tiefer); Liste lässt sich scrollen (6 Reihen + 2 IntSelector), IntSelector-Bedienung mit −/+
  und Schieberegler auf dem Touchscreen; disabled/blass-Reihen; „Speichern" wird bei Änderung sichtbar aktiv;
  Verlassen per Wisch mit Änderungen → Nachfrage; nach App-Neustart Werte wieder da.
- **Offen (Richtung 2.0):** Einstellungen wirken noch nicht — Längeneinheit in allen Distanzangaben (Karte-
  Maßstab, Abstand, Statistik, Zusammenfassung; yd/mi mit sinnvoller Rundung), Herzfrequenzmessung +
  Kalorienverbrauch (Datenquelle? Sensor/ANT+/BLE — Klärung mit Nutzer), Messrate.

### STATUS-16-C

## ✅ 13.12.2026 — Draußen-Test mit Plugin-Patch bestanden; 1.5.2 (Pause = grau) + Plugin r2

### Workflow-Hinweis (Nutzer, bitte dauerhaft merken)
- **Ich kann bei Draußen-Tests nicht live dabei sein** (USB-Kabel zu kurz für adb). Ablauf: Nutzer testet
  ungekabelt → Uhr danach anstecken → ich ziehe das Journal (`journalctl --no-pager --since … | grep gpxhike`,
  ohne `--user`, Pitfall 33) und werte aus. Kein Streaming, kein Live-Eingriff. (Stand 11.12. schon als
  Nebennotiz; jetzt als feste Regel.)

### Draußen-Test 1.5.1 + Plugin r1 (PID 5935, 11:42–11:55)
- 11:42:27 Start → Fortsetzen-Frage („unfinished hike found") → 11:42:32 „hike continued: elapsed = 685 s"
  → Play 11:42:35 → Fix/Evidenz → **Satellitenzeilen durchgehend** (313 in der Session), Pause 11:43:25 →
  Play 11:43:31 → Liste 11:44:30 → Pfeil → Play 11:44:36 → … → Pause 11:52:31: **0× „satellite info is
  stale"**, Evidenz nur bei echtem „only 3 satellites with signal" (schwaches Signal, korrekt).
  `app stayed resident` bei jedem Display-aus. → **Plugin-Fix draußen bestätigt.**
- Nutzer: „Super, jetzt läuft es!"

### 1.5.2 — Pause = kein aktueller Fix (Commit folgt)
- Nutzer: „Bei Pause draußen wird SAT grau, aber Punkt, Höhe und Abstand nicht; drinnen (kein Empfang)
  werden alle grau — so soll es auch bei Pause sein."
- Ursache: `fixReliable = hasFix && !fixTimedOut && position.reliable` — unabhängig von `navigating`;
  bei Pause stoppt die Quelle ohne Timeout → der letzte Fix blieb „aktuell" (grün). SAT/Genauigkeit sind
  bei Pause ohnehin **ausgeblendet** (`visible: navigating`) — das war das „grau".
- Fix: `fixReliable` verlangt `navigating` → Pause: Punkt grau, Höhe grau mit letztem Wert, Abstand in
  Punktfarbe grau (Position bleibt Kartenmitte) — identisch zum Empfangsverlust. **Play:** `fixTimedOut =
  hasFix` → die Alt-Position bleibt grau, bis der erste neue Fix der Play-Phase kommt (sonst wäre eine
  Stunde alter Fix sofort wieder grün); „fix back after N s" nur mit bekannter `lastFixMs`.
- Tests: Logik 219/219, Smoke **152/152** (+2: Pause → Punkt/Höhe/Abstand grau, Statistikseite Höhe grau
  im Pause-Zustand; Play → Alt-Position grau bis zum ersten Fix). Build ohne Warnungen; IPK md5 544c7495…
  im Haupt-Dist (1.5.1 ersetzt). **Installiert 12:05** (`1:1.5.2-r1`, `.so` d35e858a… = Build); die
  pausierte Nutzer-Instanz (5935) blieb unberührt → greift nach dem nächsten Start.

### Plugin `qtpositioning-geoclue` r2 — Subscription-Ende sofort bei Stop
- Journal-Befund: nach Pause 11:52:31 kamen noch bis 11:53:01 Satelliten-Signale an. Ursache: der Patch r1
  trennte die Broadcast-Match erst im verzögerten `cleanupSatelliteSource()` — der Request-Timer wird aber
  von jedem eingehenden Update neu gestartet, feuert also solange nicht, wie der Provider noch liefert
  (r9: bis zu 30 s nach dem Stopp, der Chip sendet beim Abschalten weiter). Harmlos (SAT-Label bei Pause
  unsichtbar), aber unnötige App-Wake-ups.
- r2: `stopUpdates()` trennt die Match sofort (patch-Datei neu generiert, 3 Hunks; `PR = "r2"`). Build,
  IPK md5 d5ac14e1… im Haupt-Dist (r1 ersetzt, verify.sh ok), **Installiert 12:09** (`.so` f32c1517… =
  Build). Harness `/tmp/sattest` erneut: **nach Stop sofort sat +0**, nach Start wieder 2 Hz (80 Updates).
  Uhr aufgeräumt (Harness + Logs gelöscht).

### Nutzerfrage: Verzögerung beim Klicken (Chevrons, Play/Pause) — „systembedingt?"
- Einordnung: **größtenteils ja, teils unser App-Main-Thread.**
  1. **Eingabepfad der Uhr:** Touch → MCE/lipstick → Wayland → Qt-Eingabe; auf der Pike (Quad A7 1,2 GHz,
     Governor `ondemand`, 92 % der aktiven Zeit im untersten Takt — Messung 10.12.) läuft die CPU im
     Leerlauf oft mit 598 MHz und braucht einige zehn ms zum Hochtakten. Ein Tipp, der aus dem Idle kommt,
     trifft eine langsame CPU → spürbare 100–300 ms, bevor QML überhaupt reagiert.
  2. **LayerStack-Animationen:** Seiten-Push/Pop animieren ~200–300 ms (`pushAnimX`, `swipeAnimation`) —
     die Aktion „erscheint" erst nach der Animation, auch wenn der Handler sofort läuft.
  3. **App-Main-Thread bei 2 Hz:** jeder Fix löst `nearestOnTrack` über den ganzen Track + Canvas-Repaint
     (Software-Raster) aus; bei langen Tracks einige ms bis einige zehn ms. Ein Tipp, der genau in so eine
     Arbeit fällt, wartet darauf. Bei 2 Hz ist die Chance klein, aber „oft etwas Delay" passt zu
     1 + 2.
- Was man tun könnte (nicht gemacht): Ticks/Handler mit Zeitstempeln loggen (`Date.now()` im onClicked vs.
  Journal-Eintrag), CPU-Governor (`performance`/`interactive` testweise), Canvas-Repaint auf einen
  Thread-Anteil reduzieren (Schwerpunkt bleibt die Kernel-/Compositor-Seite). Messbar nur am Handgelenk
  mit Zeitstempeln — auf Wunsch.

## ✅ 13.12.2026 — Draußen-Test 1.5.1: „30 s Funktion, dann SAT grau" → Qt-Plugin `qtpositioning-geoclue` r1

### Nutzerbericht
- „Zunächst alles in Ordnung, GPS läuft. Dann nach links gegangen, Stop-Symbol. Über den Pfeil wieder
  auf die Trackansicht, Pause-Mode (OK). Play gedrückt: ca. 30 Sekunden volle Funktion, dann SAT grau
  und keine Funktion mehr."

### Journal (PID 5757, 1.5.1, 11:14–11:21, draußen)
- 11:14:13 erster Play → Sat-Updates alle 0,5 s, Evidenz, alles gut (bis 11:14:55).
- 11:14:55 zurück zur Liste (SatelliteSource/PositionSource aus). 11:15:02 Pfeil → Karte (pausiert).
- 11:15:30 Play → 11:15:37 wieder Play (Pause dazwischen): „fix with evidence again", 11:15:42
  „empty satellite update (gap)", **danach keine Sat-Zeile mehr** → 11:15:50 „fix without evidence:
  **satellite info is stale**" → grau; Positionen laufen weiter (2 m).
- 11:16:26 Liste, 11:16:29 Pfeil, 11:16:35 Play (+ Pause), 11:16:41 Play: Sat-Updates 41.2–40.5
  (Reste), 11:16:46 gap, 11:16:55 stale → grau bis zum Ende der Session (drinnen ab 11:19:11 dann
  ohnehin kein Fix). Muster: **der erste Play einer App-Sitzung funktioniert, jeder Play nach einem
  Stop nicht.** (≈ 15 s Evidenz-Timeout + die letzten Updates = die „30 Sekunden".)

### Ursache (Plugin-Quelltext `qgeosatelliteinfosource_geocluemaster.cpp`)
- `startUpdates()` → `createMasterClient(Detailed, Gps)` → der Master ruft `positionProviderChanged`:
  - **service/path leer** (Master hat noch keinen gültigen Provider = kein Fix): Plugin verbindet eine
    **generische D-Bus-Match** (kein Sender, Interface `org.freedesktop.Geoclue.Satellite`, Signal
    `SatelliteChanged`) → Broadcast jedes Providers, überlebt auch Provider-Neustarts. Zuverlässig.
  - **service/path gesetzt** (Fix vorhanden): Plugin **trennt die Match** und abonniert die
    provider-spezifische Schnittstelle (`m_provider->AddReference()`, `m_sat` verbunden). Beim allersten
    Start (Fix kommt später) funktioniert das weitere 36 s — aber ein **Neustart der Quelle in diesen
    Modus** (Stop/Start bei laufendem GPS) liefert ~1 s und verstummt (kein Fehler-Signal; der
    Request-Timer feuert einmal → leere Liste → dann nichts mehr).
- `stopUpdates()` trennt nur `m_sat`, nie die generische Match (Leak → deshalb kamen nach dem Pause
  11:15:34/11:16:39 noch Updates). Drinnen kein Fix → immer Broadcast-Modus → **nicht reproduzierbar**
  (mein Testprogramm drinnen mit r0: 90 Updates in 45 s, einwandfrei).
- Das ist Pitfall 30 / der 1.4.3-Fund („Quelle nie toggeln"), den die Wanderungs-Logik (Liste ↔ Karte,
  Pause/Play) jetzt bei jeder Fortsetzung auslöst.

### Fix: bbappend `qtpositioning-geoclue` (Workspace-Layer, PR r1) + Patch
- `appends/qtpositioning-geoclue.bbappend` (FILESEXTRAPATHS, SRC_URI += Patch, `PR = "r1"`) und
  `appends/qtpositioning-geoclue/0001-satellite-always-broadcast.patch` (im Repo gesnapshotted
  `yocto/appends/…`, `yocto/README.md` erweitert): `positionProviderChanged()` benutzt **immer** die
  Broadcast-Match (Q_UNUSED service/path; ein GNSS-Provider, nichts zu filtern), und
  `cleanupSatelliteSource()` trennt sie bei einem echten Stop (kein Leak mehr; `positionProviderChanged`
  verbindet sie beim nächsten Start neu). Der provider-spezifische Modus existiert nicht mehr.
- Build: `bitbake qtpositioning-geoclue` → `qtpositioning-geoclue_1.0-r1_armv7vehf-neon.ipk` (72 666 B,
  md5 67102ba4…; Plugin `.so` md5 ab818004… = Build). Haupt-Dist: r0 ersetzt, `verify.sh` ok;
  Windows-Dist ebenso. **Installiert 11:31** (`1.0-r1`).

### Verifikation auf der Uhr (cross-kompiliertes Testprogramm `/tmp/sattest`)
- C++ (Qt Core/Positioning/DBus, kein QML): Position- + Satellitenquelle „geoclue", Start → 10 s →
  Stop → 5 s → Start → 45 s, Zähler alle 5 s. Build mit dem SDK-Compiler gegen das **Target-Sysroot des
  SDK** (`$SDKT/usr/include/QtCore|QtPositioning|QtDBus`, libs `-lQt6Positioning -lQt6Core -lQt6DBus`;
  Pitfall 37) — nicht gegen das recipe-sysroot (dort fehlen die libstdc++-Header/crt-Dateien für den
  SDK-gcc 15.2).
- **Mit r1 (draußen nicht nötig, drinnen):** Sat-Updates durchgehend 10 je 5 s (2 Hz) über den
  Stop/Start hinweg, 83 gesamt, Reconnect nach dem Stop sauber. ✅ Kein Regress.
- **Mit r0 drinnen:** identisch sauber (Broadcast-Modus) → der Draußen-Fall ist über die Code-Änderung
  abgedeckt (kein spezifischer Modus mehr); **Beweis am Handgelenk = nächster Pause/Play-Test draußen.**
- Aufräumen: Testprogramm + Logs auf der Uhr gelöscht, Units reset-failed, keine Instanzen.

### App-Seite: unverändert
- 1.5.1 bleibt; die defensive Neuerstellung der Sat-Quelle (AccessError/UnknownSourceError) und der
  15-s-Lückenfilter bleiben. Mit dem Patch ist Stop/Start der Quelle unkritisch (Pitfall 30 damit
  gegenstandslos für r1).

### Am Handgelenk zu prüfen
- Draußen: Play → Pause → Play, Play → Liste → Pfeil → Play: SAT muss grün bleiben (Journal: keine
  „satellite info is stale"-Zeile nach Play, Sat-Zeilen laufen weiter). Beim nächsten Start kommt die
  Fortsetzen-Frage (ich habe die hängende Instanz beendet; Datensatz „meine-wanderung" ist da).

## ✅ 13.12.2026 — 1.5.1: Chevrons auf Liste und Statistikseite, Wanderungsname = Dateiname

### Nutzerfeedback (nach dem ersten Handgelenk-Test von 1.5.0)
- „Funktioniert super!“ — (a) auf dem Stop-Overlay oben einen Pfeil nach rechts, im Stil des
  Hauptbildschirms (Chevron), direkt zurück zur Trackdarstellung; (b) auf der Statistikseite einen Pfeil
  nach links, zurück ohne Wischgeste; (c) den Namen der Tour beim Stop/Fortsetzen nicht aus der Datei
  (GPX-`<name>`), sondern den Dateinamen wie auf dem Startbildschirm.

### Umsetzung (PV 1.5.1, PR r1)
- `SelectPage.qml`: `IconButton "ios-arrow-forward"` (`objectName: openButton`) oben rechts, Ränder wie
  die Top-Row der NavPage (`cornerMargin`: rund `Dims.l(8)`, eckig `Dims.iconButtonMargin`), sichtbar
  wie der Stop-Button, über der Abdunkelung und unter der Nachfrage; Signal `openRequested` →
  `main.reopenHike()` (neu, auch von „Nein" der Beenden-Nachfrage benutzt: `selectTrack` mit Datensatz).
- `StatsPage.qml`: `IconButton "ios-arrow-back"` (`objectName: backButton`) oben links → `pop()`. Die
  Uhrzeit der Inhaltsspalte beginnt tiefer und zentriert — keine Überlappung (Smoke-Geometrie grün).
- `hike.js`: `begin()` nimmt `track.fileName` (Listenname = `completeBaseName`), Fallback `track.name`;
  `nameOf()` leitet den Namen **immer** aus dem Pfad ab (Basisname ohne `.gpx/.GPX`) — der gespeicherte
  `trackName` dient nur noch dem Journal, dadurch zeigen auch Datensätze aus 1.5.0-r1 (mit GPX-`<name>`)
  den Dateinamen.
- Tests: Logik **219/219** (begin mit fileName/Fallback, nameOf ignoriert trackName), Smoke **150/150**
  (+3: Chevron auf der Liste sichtbar und führt zur pausierten Karte mit intakter Statistik; Chevron auf
  der Statistikseite vorhanden und führt zurück; Fortsetzen-Name = „test" aus `/tmp/test.gpx` statt
  „Test Track"). Fallstrick: der IconButton-Stub ist eine MouseArea → `clicked(null)` (bekannt, wieder
  getroffen).
- Build ohne Warnungen; IPK `asteroid-gpxhike_1.5.1-r1_armv7vehf-neon.ipk` (225 590 B, md5 **146aff93…**)
  → Haupt-Dist (1.5.0 dort ersetzt, `verify.sh` ok) + Windows-Dists; **Installiert 11:07**
  (`1:1.5.1-r1`, `.so` md5 6ac242cd… = Build). Headless-Ladetest (keine Nutzer-Instanz lief): Trackliste,
  keine QML-Fehler, `hike=` leer → keine Fortsetzen-Frage; Instanz danach gestoppt, Uhr sauber.

### Am Handgelenk zu prüfen (1.5.1)
- Chevron oben rechts auf der abgedunkelten Liste → Karte pausiert; Chevron oben links auf der
  Statistikseite → Karte; Dateiname in Fortsetzen-Frage, unter dem Stop-Button und in der Zusammenfassung.

## ✅ 13.12.2026 — Dritter Draußen-Test (1.4.15): „Sehr gut" → 1.4.16 (N weg, Basis) + 1.5.0 (Fortsetzen)

### Nutzerfeedback
- „Test draußen durchgeführt und ich muss sagen: Sehr gut! Nur das Symbol N stört etwas … kann wieder
  weg. Wir nehmen dann diese Version aus dem experimentellen Status heraus, das ist unsere neue Basis."
- Neue Funktion „Fortsetzen": Wanderung hält ab dem ersten Play den Track und alle Daten, bis sie
  wirklich beendet wurde. Beenden: von der Trackdarstellung zurück zur Trackliste → dort zentral ein
  Stop-Button → Nachfrage „Wollen Sie die Wanderung nun beenden?" (Ja/Nein); Nein → Hauptfenster;
  Ja → Zusammenfassung (Dauer, gegangene Kilometer) mit OK → Trackliste. App geschlossen/geöffnet:
  Prüfung auf nicht beendete Wanderung → „Wollen Sie die Wanderung {Name} fortsetzen?"; Ja → Trackdarstellung
  mit allen Daten, Nein → neuer Track.

### 1.4.16 — das „N" ist weg (Commit 8e6b47d, Basis)
- `TrackCanvas`: `northMarker()`/`northOrbitPx` und das Zeichnen entfernt; die Richtungsspitze am
  Positionspunkt bleibt; `readonly property bool courseUp`. Smoke: N-Checks → courseUp-Checks
  (133/133), Logik 202/202. IPK md5 36f8e3c4… in `experimental/` (Linux + Windows).

### 1.5.0 — Fortsetzen (PV 1.5.0, PR r1): Zustandsmodell und Datensatz
- **Zustandsmodell** (`main.qml`, `hike.js` neu/rein/getestet): `hike = {ongoing, path, name, startedMs}`
  als `property var`, immer **neu zugewiesen** (Objekt = Änderungssignal für die SelectPage-Bindings).
  `beginHike()` beim ersten Play (`startNavigation`, wenn `!hike.ongoing`), `endHike()` nur bei
  „Beenden → Ja" oder „Fortsetzen → Nein". **Datensatz** QSettings-Schlüssel `hike` (JSON): Pfad, Name,
  Startzeit, `Stats.snapshot()` (Serialisierung **inkl. der laufenden Spielzeit**, sonst ginge bei
  App-Schließen bis zu 5 min Dauer verloren), letzte Position, Höhe (MSL). Gesichert: alle 5 min
  (Timer, nur navigierend), Pause, Display-aus, Verlassen der Kartenseite, `Component.onDestruction`
  (graceful Teardown durch lipstick). Ersetzt die 12-h-Statistik-Wiederherstellung (Key `hikeStats`,
  `restoreStats/persistStats/clearStats`, `restoreMaxAgeMs` — alles entfernt).
- **`leaveNavPage`** ist mit laufender Wanderung **nicht mehr das Ende**: Datensatz sichern,
  Laufzeitzustand (`clearRuntimeState`) leeren, `stats` neu (die Werte liegen im Datensatz).
- **JSON-Falle:** `JSON.stringify(NaN)` → `null`, und `isFinite(null)` ist **true** → `Hike.num()`
  bzw. `Stats._num()` normalisieren (typeof number + isFinite); `Stats.restore` null-sicher.

### 1.5.0 — UI: Trackliste, Nachfrage, Zusammenfassung, Start
- **Trackliste** (`SelectPage.qml`): `hikeOngoing`, `hikeName`, `question` + Signale `stopRequested/yes/no`.
  Abgedunkelte Liste (Rectangle ohne MouseArea → Liste bleibt bedienbar), `StopButton` zentriert
  (rot, weißes Quadrat; selbst gezeichnet, das Icon-Theme hat nur `ios-stopwatch`), Trackname darunter,
  `QuestionOverlay` (modal: Vollfläche-Rectangle + MouseArea schluckt jeden Touch, Panel 80 % × 46 %
  mit Text (Wrap/Elide) und `TextButton` „Ja"/„Nein"). Listentipp: eigener Track → Karte pausiert
  (Fortsetzen aus dem Datensatz); fremder Track → erst die Beenden-Nachfrage (`questionEndForOther`,
  Nein = bleiben).
- **Beenden** (`askEndHike`/`answerYes`/`answerNo`/`finishHike`): Ja → `finishHike()` liest die Werte aus
  dem **Datensatz** (die Karte ist dann nicht geladen: Statistik sonst 0 — im Smoke-Test aufgefallen),
  baut `summary`, `endHike()`, `layerStack.push(summaryLayer)` → `SummaryPage.qml` (Titel „Wanderung
  beendet", Trackname, `StatsRow` Dauer + Gegangen, `TextButton` „OK" klein unten → `pop()`); Zurück-
  Wisch geht ebenfalls (Wanderung ist da schon beendet). *Dauer* = Spielzeit der Statistik, wenn
  gestartet, sonst Wandzeit seit dem ersten Play (`Hike.durationMs`).
- **Fortsetzen beim Start** (`checkHikeAtStart` in `Component.onCompleted`): Datensatz da → Frage mit
  `qsTrId("id-resume-hike-question").arg(name)` (im Host-Test ohne Katalog bleibt `%1` ersetztlos —
  Qt meldet `QString::arg: Argument missing`; auf der Uhr kommt der Katalog). Ja → `hike =
  Hike.fromRecord`, `selectTrack(file, record)`: Statistik + letzte Position (grauer Punkt, „Pausiert")
  + Höhe, pausiert, nordausgerichtet; Play startet GPS. Nein → `endHike()` (verworfen). GPX-Datei
  fehlt → Fehlerhinweis + Datensatz verworfen.
- **Bausteine neu:** `TextButton.qml` (abgerundeter Text-Knopf, `small`-Variante), `StopButton.qml`,
  `QuestionOverlay.qml`, `SummaryPage.qml` — alle in `src/CMakeLists.txt` (qml_module) eingetragen.
  Keine `Nemo.Mce`-Typen darin (Pitfall 19).
- **Übersetzungen:** 6 neue IDs in allen 9 Katalogen (`de`: exakt die Nutzerformulierungen
  „Wollen Sie die Wanderung nun beenden?", „Wollen Sie die Wanderung %1 fortsetzen?", Ja, Nein, OK,
  „Wanderung beendet"; fr–sv erste ungeprüfte Übersetzungen). `lconvert` des gebauten `de.qm` zeigt alle.

### 1.5.0 — Tests, Build, Ablage
- Logik **218/218** (+16: begin/fromRecord/record/parse-Roundtrip inkl. null→NaN, ungültige
  Datensätze, nameOf, durationMs, snapshot, restore null-sicher). Smoke **147/147** (+14): der Stub-
  LayerStack **instanziiert jetzt die erste Seite** (wie der echte) → Stop-Button, Nachfrage (Geometrie
  in der Kreisscheibe), Nein → Karte pausiert mit Statistiken, Ja → Zusammenfassung (Dauer/km aus dem
  Datensatz), OK → Liste, Start mit Datensatz → Frage (Nein: verworfen; Ja: 2345 m/1800 s/letzte
  Position/Höhe/Pausiert), fremder Track → erst beenden, fehlende Datei → verworfen. Fallstricke beim
  Testen: `case` ohne `break` fällt durch (lies Fall 44 zweimal laufen: erst mit, dann ohne Seite —
  `walkedBefore` wurde mit den schon geleerten Statistiken überschrieben); `topLayer() !== navPage()`
  ist falsch, wenn die Zusammenfassung `layers[0]` ist.
- Build ohne Warnungen (`qmllint` unverändert: nur die bekannten unqualified-Zugriffe). IPK
  `asteroid-gpxhike_1.5.0-r1_armv7vehf-neon.ipk` (222 558 B, md5 **a71197a0…**) → **Haupt-Dist**
  `~/asteroidos/gpxhike-dist/` (1.4.11 dort entfernt; `verify.sh`: Abhängigkeits-Schließung ok) +
  `C:\Users\Heino\gpxhike-dist\` + `apps-dist` + Archiv in `experimental/`. **Installiert 10:40**
  (`1:1.5.0-r1`, `.so` md5 e99993a1… = Build, 9 `.qm`). Die Nutzer-Instanz (PID 3110, 1.4.15, seit
  09:45) blieb unangetastet → **App schließen + neu starten**.

### Am Handgelenk zu prüfen (1.5.0)
1. Track → Play → zurück zur Liste: abgedunkelt, roter Stop-Button, Trackname; Liste darunter
   bedienbar. Stop → Nachfrage lesbar (Text passt in die Kreisscheibe?); Nein → Karte pausiert; Ja →
   Zusammenfassung (Dauer, km), OK → Liste ohne Stop-Button.
2. Wanderung laufen lassen, App schließen, neu öffnen → „Wollen Sie die Wanderung <Name> fortsetzen?";
   Ja → km/Dauer/letzte Position (grau) da; Play → weiter.
3. Journal: `gpxhike: hike started`, `hike continued: elapsed = … walked = …`, `hike finished:`,
   `hike ended`, `unfinished hike found:`.

### Offen / Hinweis
- [ ] **Praxistest 1.5.0 am Handgelenk (Nutzer).**
- [ ] „Nein" auf die Fortsetzen-Frage verwirft die Wanderung **ohne** Zusammenfassung (so spezifiziert:
      „Bei Nein kann man einen neuen Track auswählen") — falls gewünscht, Zusammenfassung auch dort.
- [ ] App-Schließ-Wisch (lipstick) bei offener Nachfrage: das Overlay schluckt jeden Touch — Verhalten
      am Handgelenk prüfen.
- [ ] Später: Herzfrequenz o. ä. einfach als weitere Felder in `Hike.record()`/`parse()` aufnehmen.

## 🧭 13.12.2026 — Zweiter Draußen-Test (1.4.14): „funktioniert" → 1.4.15 feinjustiert + Pause nordausgerichtet

### Nutzerfeedback
- „Prima, jetzt funktioniert es! Es dürfte allerdings noch ein bisschen empfindlicher sein … Außerdem
  möchte ich, dass der Track im Pausemodus wieder nordausgerichtet dargestellt wird."

### Journal (PID 2002, 09:23:25–09:31, 1.4.14-r2)
- Ablauf: 09:23:25 Start, 09:23:40 Play, 09:24:19 erster Fix ohne Evidenz (3 Satelliten), 09:24:21 wieder;
  09:24:26 erster Kurs 205° (receiver, 0,5 m/s), 09:24:36 Kurve auf 327° (bestätigt), 09:24:57 137°,
  09:25:24 299°, 09:26:32 300°, 09:27:50 289° „from positions", 09:27:55 307°, 09:28:16 120°, 09:28:22 125°;
  zwei Display-aus-Phasen mit `app stayed resident` (09:29:50, 09:31:11). Kurs-Zeilen: 13 in der Session
  (1.4.13: 329 in 4 min) — kein Spam mehr.
- **Die Bremse war das Tempo des Empfängers:** Positionszeilen `receiver course = 136 deg at 0.0 m/s`
  (09:25:52), `88 at 0.0` (09:26:11), `286 at 0.4` (09:26:27), `112 at 0.0`, `100 at 0.0`, `189 at 0.0`
  (09:27:15–09:27:46) — der Nutzer ging in der Zeit nach Osten/Südost (Länge 8.04014 → 8.04029), die Karte
  blieb auf ~300° (NW), weil die 0,5-m/s-Sperre jeden dieser Samples verwarf. Der rohe Empfängerkurs war
  durchweg plausibel (deckungsgleich mit der Positionsbewegung); das Tempo des Empfängers ist grob
  (0,0 / 0,4–0,9) und bei langsamem Gehen oft 0,0.
- Glättung arbeitete gut: roher Empfängerkurs ±25° (327/345/297), geglätteter Kurs ±3° (328/322).

### Umsetzung (PV 1.4.15, PR r1)
- `heading.js`: **keine Tempo-Sperre** mehr für den Empfängerkurs (`isFinite(fix.course)` genügt);
  `RECEIVER_SMOOTH` 0,2 → **0,3**; `TURN_DEG` 60 → **50**; `CONFIRM_DEG` 45 → **50**; `QUANTUM_DEG` 2 → **1**;
  `MIN_SPEED_MPS` gilt nur noch für den Positions-Fallback. Steh-Rauschen fängt weiterhin die
  Zwei-Proben-Bestätigung (zwei verschiedene Ausreißer nacheinander werden beide verworfen — eigener
  Testfall für den Verwerfungs-Zweig).
- `main.qml`: `pauseNavigation()` → `heading = Heading.create(); course = NaN` + Journal
  `course none -> map north-up (paused)`; `startNavigation()` ebenso (Resume = Neustart, nordausgerichtet
  bis zum ersten Kurs). Kurs-Log-Intervall 5 → 3 s.
- Tests: Logik **202/202** (+2: Kurs auch bei 0,0 m/s; 45° innerhalb der Kurvenschwelle geglättet; zwei
  Ausreißer nacheinander verworfen; Quantum 1°), Smoke **133/133** (+2: Pause → nordausgerichtet ohne
  N-Marker; Neustart → nordausgerichtet; „0,1 m/s → pending" statt „ignoriert").
- Build ohne Warnungen; IPK `asteroid-gpxhike_1.4.15-r1_armv7vehf-neon.ipk` (196 900 B, md5 **a368c085…**) in
  `gpxhike-dist/experimental/` (Linux + Windows, `SHA256SUMS` neu, README-Tabelle). **Installiert 09:40**
  (`1:1.4.15-r1`, `.so` md5 **bc8727c5…** = Build). Nutzer-Instanz 2002 (1.4.14) unangetastet → **App neu
  starten** (schließen + Icon) für 1.4.15.

### Am Handgelenk zu prüfen (1.4.15)
1. Langsam gehen: die Karte folgt jetzt auch, wenn das Tempo 0,0 liest (Journal: `speed 0.0 m/s` neben
   `course … from receiver`).
2. Zappeln beim Geradeausgehen (Glättung 0,3; falls zu nervös → 0,25) und Verhalten an Wendepunkten
   (Kurve nach dem nächsten Fix).
3. **Stehen:** ohne Tempo-Sperre kann die Karte drehen, wenn der Empfänger im Stand zwei Proben lang
   denselben „falschen" Kurs liefert — beobachten (`course N deg from receiver | … | speed 0.0 m/s`);
   falls das stört: große Abweichungen bei Tempo 0,0 erst nach Positionsbewegung bestätigen.
4. **Pause → nordausgerichtet**, Play → nordausgerichtet bis zum ersten Kurs.

## 🧭 13.12.2026 — Draußen-Test 1.4.13: „Karte drehte nicht" → 1.4.14 (Empfängerkurs als Primärquelle)

### Nutzerbericht
- Play-Modus, GPS-Fix da; ~10 m über die Terrasse gegangen (neben dem Track), vor und zurück — keine
  Drehung der Kartenansicht erwartet worden, keine passiert. Uhr hing zum Loggen.

### Journal (PID 1916, 08:34:07–08:39:22, 542 Zeilen)
- Ablauf: 08:34:08 Start („stats restored"), 08:34:11 Track gewählt, 08:34:14 Play, erster Fix ohne Evidenz
  („no satellite info"), 08:34:14.9 „fix with evidence again", 2× „ignoring stale fix, age = -3608 s"
  (bekannt: HAL-Zeitstempel am Session-Anfang), 08:34:25 on track/armed, 08:35:06 Alarm 18 m, Statistikseite
  mehrfach, 08:37:07–08:37:21 Evidenz weg (1–3 Satelliten mit Signal), 08:37:58 `PositionSource error = 4`
  (drinnen), 08:38:54 GPS 10 s (Display aus), **08:39:22 `back from display-off with the track loaded - app
  stayed resident`** → Keep-alive über den Launcher-Patch am Handgelenk bestätigt (gleiche PID durchgehend).
- **(a) Empfängerkurs kommt an:** `receiver course = … deg` auf 16 von 17 Positionszeilen (310, 67, 115,
  100, 176, 329, 293, 314, 108, 117, 294, 297, 171, 65, 320, 320) — plausibel Ost/West im Wechsel, Ausreißer
  an den Wendepunkten. `position.directionValid` ist also wahr. **Meine 1.4.13-Analyse war falsch:** der
  geoclue-Master-Client hat zwar kein Velocity (stimmt), aber das Qt-Plugin (`positionProviderChanged(name,
  service, path, …)`) abonniert `PositionChanged`/`VelocityChanged` **direkt beim Provider** (Service/Pfad
  aus der Master-Rückmeldung), der Master ist für die Daten gar nicht im Weg. (Der alte Plugin-Log-Dump vom
  12.12. ohne `Direction` war offenbar eine Position ohne frisches Velocity.)
- **(b) Warum kein Kurs:** 1.4.13 nutzte nur die Positions-Fallback mit ≥ 10 m Weg vom Anker (Genauigkeit
  2–3 m → Schwelle 10 m). Die 10-s-Logpositionen spannen ~13 m × 10 m auf, liegen aber höchstens ~10 m vom
  Anker (erster verlässlicher Fix) entfernt — beim Zurücklaufen schrumpft der Abstand wieder; kein Kursschritt.
- **(c) Log-Spam:** `course none -> map north-up` **329× in 4 min** (2 Hz) — `app.course = NaN` auf eine
  Property, die schon NaN ist, feuert `courseChanged` (NaN !== NaN) und damit das Log.
- **(d) Statistikseite dreimal gepusht:** `opening the statistics page` 08:35:39.009 / .087 / .183 →
  `layers = 2 / 3 / 4`; der Nutzer musste dreimal zurückschwenken. Ursache: `BorderGestureArea` ist eine
  MouseArea und emittiert `gestureFinished(gesture)` auf **jedes** `released` (mehrere Touch-Kontakte an
  der Kante; `gesture` bleibt bis zum Reset „left").

### Fix (PV 1.4.14, PR r2)
- `heading.js`: **zwei Quellen.** 1) Empfängerkurs, solange `directionValid` und (`speedValid` false oder
  `speed ≥ 0,5 m/s`): `accept()` mit `RECEIVER_SMOOTH 0,2` je Fix; Abweichung > 60° → `pending`, erst wenn
  der nächste Fix innerhalb 45° ebenso zeigt → **direkt übernommen** (kein Blending: bei ~180° wäre der
  kurze Weg mehrdeutig — beim Durchrechnen der Tests aufgefallen, Kehren sind beim Wandern häufig); der
  Anker des Fallbacks wird zurückgesetzt, `pending` bleibt. 2) Fallback über die Wegstrecke (`MIN_DIST_M`
  10 → **8 m**, 2,5 × Genauigkeit, max 30 m; `POS_SMOOTH 0,5`), nur ohne Empfängerkurs. `h.source`
  („receiver"/„positions") und `h.receiver` fürs Journal; `differs()` NaN-bewusst.
- `main.qml`: Zuweisung nur bei `Heading.differs()`; Kurs-Zeile nur bei echter Änderung — erste Übernahme
  immer, danach höchstens alle 5 s (`courseLogIntervalMs`): `gpxhike: course N deg from receiver | receiver
  M deg | speed X m/s -> map course-up`; Positionszeile: `receiver course = N deg at X m/s` und
  `course = N deg (receiver|positions)`. `onStatsRequested` nur, wenn `layerStack.layers.length === 1`.
- Stubs: `PositionSource.position` hat jetzt `direction/directionValid/speed/speedValid` (wie das echte
  Qt), `emitFix(…, courseDeg, speedMps)`.

### Tests
- Logik **200/200** (+12: Empfängerkurs erste Übernahme/Glättung 90 → 92/Stehen ignoriert/pending →
  bestätigt = übernommen (272)/Einzel-Ausreißer/ohne Tempofigur zählt als Bewegung/Fallback-Anker
  zurückgesetzt/ohne Empfängerkurs → Positionskurs → Übernahme durch Empfängerkurs/`differs`; Schwellen
  8 m, 0,9 m/s zählt, 0,45 m/s nicht).
- Smoke **131/131** (+7: 12 m mit 5 m Genauigkeit bleiben unter 12,5 m → nordausgerichtet; Empfängerkurs
  90° gegen Kurs 180 → pending ohne `courseChanged`; bestätigt → 92, Quelle receiver, Canvas folgt, genau
  1 Signal; Stehen (0,1 m/s) ignoriert, 0 Signale; identischer Kurs → 0 Signale (kein Spam); `swipeLeft()`
  2× → Seite einmal offen; zurück). `course`-Zeilen im Testjournal: 3 statt hunderte.

### Build / IPK / Uhr 1
- PV 1.4.14; r1 gebaut, dann nach Korrektur der Kommentare r2 (0 Warnungen). IPK
  `asteroid-gpxhike_1.4.14-r2_armv7vehf-neon.ipk` (196 542 B, md5 **711588c4…**) in `gpxhike-dist/experimental/`
  (Linux + Windows, r1 dort entfernt, `SHA256SUMS` neu). **Installiert 08:56** (`1:1.4.14-r2`, `.so` md5
  **b362b740…** = Build). Die laufende 1.4.13-Instanz des Nutzers (PID 1916, in der Navigation) blieb
  unangetastet — **kein Headless-Test** (die Einzelninstanz hätte die Nutzer-App zum Beenden gebracht).
  1.4.14 greift nach dem nächsten App-Start (App schließen + Icon).
- Experimental-README (Linux + Windows) um 1.4.14 ergänzt (mit Hinweis „App nach dem Install neu starten").

### Am Handgelenk zu prüfen (Nutzer, 1.4.14)
1. Draußen losgehen: die Karte sollte **beim ersten Fix mit Kurs** drehen (nicht erst nach Metern); Journal
   `gpxhike: course N deg from receiver | receiver M deg | speed X m/s`. Achten auf: Zappeln beim
   Geradeausgehen (Glättung 0,2 je Fix), Verhalten an Wendepunkten (Kurve nach dem nächsten Fix), Stehen
   (keine Drehung), N-Marker/Pfeil.
2. Kein `course …`-Spam mehr im Journal; Statistikseite öffnet trotz mehrfachem Wisch nur einmal.
3. Urteil: course-up behalten (dann ggf. Umschalter/Doppel-Tipp, Parameter `RECEIVER_SMOOTH`,
   `TURN_DEG`, `MIN_SPEED_MPS`) oder 1.4.12 (nordausgerichtet) als Basis.

## 🧭 13.12.2026 — 1.4.13: Karte in Gehrichtung (course-up aus GPS-Positionen) — Experiment

### ⚠️ Korrektur durch 1.4.14
- Der „Befund" unten („der Kurs des Empfängers erreicht die App nicht") war **falsch** — das Journal des
  Draußen-Tests zeigte `receiver course = 100 deg`; das Qt-Plugin abonniert Position/Velocity direkt beim
  Provider. Seit 1.4.14 ist der Empfängerkurs die Primärquelle, die Positionsrechnung nur der Fallback
  (8 m). Die 10-m-Schwelle war außerdem der Grund, warum die Karte im Test nie drehte.

### Nutzerwunsch
- „Die Darstellung des Tracks im Play-Modus ist zur Zeit nach Norden ausgerichtet. Versuche einmal, diesen
  über die GPS Daten in Gehrichtung auszurichten.“ (zunächst als Experiment)

### Befund: Der Kurs des Empfängers erreicht die App nicht
- Kette im Quelltext geprüft: HAL `gps.pike.so` setzt `GPS_LOCATION_HAS_BEARING` aus RMC (draußen alle
  Callbacks `flags = 31`, 12.12.); Provider `hallocationbackend.cpp` → `loc.setDirection(location->bearing)`;
  `HybrisProvider::emitLocationChanged()` emittiert `VelocityChanged` **vor** `PositionChanged`; das
  Qt-Plugin (`qgeopositioninfosource_geocluemaster.cpp`) hängt `Direction`/`GroundSpeed` an die nächste
  Position — **aber nur, wenn das Signal ankommt, und der geoclue-Master-Client (0.12.99, `src/client.c`)
  implementiert kein Velocity**: `master-provider.c` sagt es selbst („TODO: implement velocity“), in
  `src/` taucht „velocity“ nur in master-provider.* auf. Beleg im Journal vom 12.12. (Qt-Plugin-Debug):
  `QGeoPositionInfo(…, HorizontalAccuracy=5.6, VerticalAccuracy=5.6)` — kein `Direction`, kein `GroundSpeed`.
  → `position.directionValid` ist in der App **nie** wahr. Die Positions-Logzeile zeigt jetzt
  `no receiver course` (bzw. `receiver course = N deg`, falls ein künftiger geoclue-Patch das liefert).

### Umsetzung (PV 1.4.13, PR r1; Commit 82d0b65)
- **`src/qml/heading.js`** (neu, rein, getestet): Kurs über Grund aus aufeinanderfolgenden Positionen.
  Zustand `{ course, pending, anchorLat, anchorLon, anchorMs }`. `onFix(state, {lat, lon, ms, accuracy,
  reliable})`: nur Fixes mit Evidenz; erster Fix setzt den Anker; ein Kursschritt braucht **≥ 10 m Weg
  vom Anker** (`MIN_DIST_M`, mit der Genauigkeit wachsend: 2,5 × accuracy, max **30 m**) — die Position
  zappelt um Meter, eine Peilung über wenige Meter ist Rauschen; unter **0,5 m/s** über diese Strecke
  steht man (Drift) → kein Kurs, neuer Anker; erste Peilung = Kurs; Peilung innerhalb **60°** → zur Hälfte
  eingerechnet (`SMOOTH 0.5`); größere Abweichung → `pending`, erst wenn die **nächste** Strecke innerhalb
  **45°** ebenso zeigt, wird übernommen (sonst Ausreißer, Kurs unverändert) — ein einzelner schlechter Fix
  dreht die Karte nie; Fix ohne Evidenz → nur Anker zurücksetzen (keine Strecke über eine Schein-Fix-Phase);
  `reanchor()` bei Play (Pause/Resume: Kurs bleibt, Messstrecke neu); `display(shown, course)` lässt den
  angezeigten Kurs nur in Schritten ≥ **2°** springen (kein Repaint für Grad-Rauschen; die Differenz wird
  gegen den angezeigten Wert akkumuliert).
- **`TrackCanvas.qml`**: neue Property `rotationDeg` (Kurs in Grad, NaN = nordausgerichtet; `onRotationDegChanged`
  → `schedulePaint`). `metrics()` rechnet jetzt mit (east, north) in Pixeln und dreht:
  `x = cx + e·cos r − n·sin r`, `y = cy − (e·sin r + n·cos r)` (Kurs 90 = Osten oben, Norden links);
  die lat/lon-Box des Sichtfensters ist die **umschreibende Box des gedrehten Rechtecks** (vier Ecken
  invers gedreht) — bei r = 0 exakt die alte achsenparallele Box, damit stimmt das Culling weiter.
  `px(lon)/py(lat)` wurden durch `x(lat, lon)/y(lat, lon)` ersetzt (alle Aufrufstellen umgestellt;
  der Smoke-Test fand einen vergessenen Ein-Argument-Aufruf in `arrowPlacement().direction()` — der Pfeil
  hatte sonst keine Richtung mehr). Symbole (Flagge, Buchstaben) bleiben aufrecht. Neu: `northMarker()`
  („N“ in dunkler Scheibe r 7 px, 10 px fett) kreist 19 px um den eigenen Punkt Richtung Norden, der Punkt
  bekommt eine Richtungsspitze (Spitze 14 px über Mitte) — beides nur bei course-up, als Letztes gezeichnet
  (darf den Pfeil-Schwanz verdecken, wenn Norden voraus liegt).
- **`NavPage.qml`**: Property `course` → `TrackCanvas.rotationDeg`. **`main.qml`**: `heading`-Zustand +
  `course` (NaN = nordausgerichtet); Einspeisung pro akzeptiertem Fix nach der Drossel, vor dem Log;
  `selectTrack` → Zustand neu + `course = NaN`; `startNavigation` → `reanchor`; `leaveNavPage` → `course = NaN`;
  Log `gpxhike: course N deg -> map course-up | none -> map north-up` (die Zeile beim Start ist der
  Initialwert-Write 0 → NaN, harmlos). `src/CMakeLists.txt`: `qml/heading.js` im qml_module.
- **Kein Umschalter** (bewusst, Experiment): Vor dem ersten Kurs und nach neuer Trackwahl nordausgerichtet;
  sonst course-up. Vergleich: 1.4.12 (nordausgerichtet, ebenfalls ohne Keeper).
- Verzögerungen (prinzipiell, ohne Kompass): ~7 s nach dem Start (10 m), ~15 s nach einer scharfen Kurve
  (zwei Strecken à 10 m); Stehen dreht nicht. Parameter sind Konstanten oben in `heading.js`.

### Tests
- Logik **188/188** (+27 `heading.js`: Peilung/angDiff/minDist, 9 m ohne Kurs, 12 m → Kurs, Geradeaus,
  Einzel-Ausreißer pending → verworfen, echte Kurve pending → bestätigt, Glättung 10° → 5°, Drinnen 0,1 m/s
  ohne Drehung, 0,6 m/s zählt / 0,4 m/s nicht, über Norden 350 → 10, 180°-Kehre, 12-m-Genauigkeit → 30 m nötig,
  Fix ohne Evidenz re-anchort, reanchor hält den Kurs, Anzeige-Quantum). **Fallstrick (Pitfall 34):** Funktionsdeklarationen
  im selben Scope werden gehoistet — mein Test-Helper `near()` überschrieb den bestehenden `near()` der
  Clip-Tests (9 FAIL) → `hdNear`. Walks müssen am **Anker** starten (der Anker hinkt bis zu einem Fix hinterher,
  sonst mischen sich Richtungen) und die Schwelle nicht exakt treffen (10,0 m ± Float).
- Smoke **124/124** (+14): echte Canvas-Kopie isoliert geladen (`import "qml"`): nordausgerichtet ohne Kurs
  (Osten rechts, Norden oben, kein N), 90 → Osten oben/Norden links/Mitte fix, 180 → Norden unten, Sichtfenster-
  Box: 130 m östlich (1,3 Radien) nordausgerichtet weggecullt, bei 45° in der umschreibenden Box und auf dem
  Canvas, kurzes Segment dort wird gedreht gezeichnet / nordausgerichtet nicht, Richtungspfeil wandert auch in
  der gedrehten Karte vor den Punkt (90 → nach links), N-Marker links/oben; App-Ebene: kein Kurs → nordausgerichtet,
  nach 1-km-Sprung nach Süden `course = 180`, Canvas folgt, N unter dem Punkt, neue Trackwahl → nordausgerichtet.
  `qmllint`: keine neuen Warnungen (TrackCanvas 40 → 38, NavPage 196 → 195).

### Build / IPK
- PV 1.4.13, PR r1; `bitbake -c clean` + Build ohne Warnungen (qmlcachegen: `heading`-Strings im `.so`).
  IPK `asteroid-gpxhike_1.4.13-r1_armv7vehf-neon.ipk` (193 712 B, md5 **2efbe7e7…**, sha256 2d443202…) in
  `~/asteroidos/gpxhike-dist/experimental/` (mit `SHA256SUMS`) und
  `C:\Users\Heino\gpxhike-dist\experimental\`. Der Haupt-Dist bleibt bei 1.4.11 (Experimente getrennt).

### Uhr 1: 1.4.13 installiert (08:17) + Headless-Ladetest ✅
- Vorher: keine App, kein Keeper, App `1:1.4.10-r1`, Launcher r2, Display aus. `opkg install` (IPK per adb
  aus dem Windows-Ordner): „Upgrading asteroid-gpxhike (1:1.4.10-r1) to (1:1.4.13)“, **„Removing obsolete file
  /usr/libexec/gpxhike-keeper“ und „…/asteroid-gpxhike-keeper.service“**, „Configuring asteroid-gpxhike“, Exit 0.
- Verifiziert: `.so` md5 **26964d79…** = `packages-split` des Builds; 9 `.qm`; Keeper-Binary/Unit weg;
  `systemctl --user is-enabled asteroid-gpxhike-keeper` = **not-found**, is-active inactive; keine Prozesse.
- Headless (`systemd-run --user --unit=gpxhike-check --collect /usr/bin/asteroid-gpxhike`, Display aus):
  `gpxhike: translations: locale "en_GB" loaded - English fallback loaded` (→ 1.4.11 wirkt auf Uhr 1),
  `layers = 0 (track list)`, `screen 240x240 round = false machine = pike`, `started, lastTrack =
  /home/ceres/gpx/meine-wanderung.gpx`, **keine QML-Fehler** (nur die bekannten booster-/invoker-Meldungen
  `sailjaild1`, `oom_score_adj` und die wl_buffer-Abbauwarnungen). Die Instanz lief > 60 s mit Display-aus
  unangetastet (ohne Track — wie am 12.12. nach dem Launcher-Neustart), dann `systemctl --user stop`.
  Zustand 08:20: keine App, keine Unit, Display aus; `asteroid-gpxhike.instance(.lock)` in `/run/user/1000`
  = normal (Einzelninstanz, wird beim nächsten Start wiederverwendet).
- **Neuer Pitfall 33:** `journalctl --user … | grep gpxhike` zeigt die Booster-App-Zeilen **nicht** (nur mce
  & Co.). Ohne `--user` und mit `_PID=<pid>` sind sie da (`asteroid-gpxhike[480]: qml: gpxhike: …`), oder
  `systemctl --user status gpxhike-check -l`. Die PID steht in `ps` (`/usr/lib/asteroid-gpxhike.so`), die
  Unit nennt nur den invoker.

### Am Handgelenk zu prüfen (Nutzer)
1. **Keep-alive:** Track laden → Play → Display aus (> 5 s) → wecken: App weiter in der Navigation (kein
   Neustart, kein Fensterrahmen, kein Sprung in die Trackliste). Journal dann
   `gpxhike: back from display-off with the track loaded - app stayed resident`; während der Wanderung kein
   zweites `gpxhike: started`; kein `gpxhike-keeper` mehr. Voraussetzung Launcher r2 (beide Uhren).
2. **Course-up:** draußen loslaufen → nach ~10 m dreht die Karte in Gehrichtung, „N“ kreist um den eigenen
   Punkt. Journal `gpxhike: course N deg -> map course-up`, Positionszeile `course = N deg` + `no receiver
   course`. Achten auf: Zappeln beim Geradeausgehen, Verhalten in Kurven/Serpentinen (~20 m Hinterherhinken),
   Stehen (keine Drehung), nach Pause/Resume, Lesbarkeit des N und des Richtungspfeils.
3. Gefällt course-up nicht: **1.4.12** installieren (`opkg install --force-downgrade`, experimental-Ordner)
   oder zurück auf 1.4.11 (Keeper) aus `gpxhike-dist`. Tipp auf das Icon während die App resident ist: die
   neue Instanz bittet die alte zum Beenden → Start an der Trackliste (Statistik der Wanderung wird beim
   erneuten Wählen desselben Tracks fortgesetzt) — bewusst so.

## 🧭 13.12.2026 — 1.4.12: Keep-alive nur noch über den Launcher-Patch (Keeper entfernt) — Experiment

### Nutzerentscheidung
- „Es scheint, als sei der Patch für Lipstick die am besten funktionierende Methode, die App auch bei Display
  off am Laufen zu halten. Wir benötigen dann die zweite Methode über den Keeper nicht mehr. Bau diesen
  einmal experimentell aus.“ → Ausgebaut als **1.4.12** (Commit 5345b0f): App ohne Keeper, nur noch Patch.

### Was entfernt wurde / was bleibt
- Weg: `src/keeper.cpp`, `src/asteroid-gpxhike-keeper.service`, CMake-Target + Unit-Install, Resume-Flag
  (`hasResumeFlag/setResumeFlag/resumeFlagPath`), Keeper-Socket/-Retry/`systemctl`-Start, MCE-DBus-Abo und
  `shutdown()` in `GpxFileList`, `gpxhikeReplacing`-Property, `Qt6::DBus`-Link (die App linkt nur noch
  `Qt6::Network` für die Einzelninstanz). Die App startet immer an der Trackliste (kein Resume-Sprung).
- Bleibt: `syncOverrides()` (`setOverridesSystemGestures(track !== null)`, Re-Sync bei jedem Layer-Wechsel)
  = der App-Teil des Patch-Vertrags; Einzelninstanz-Schutz (jetzt der Fall „Tipp auf das Icon, während die
  App resident ist“); Statistik-Persistenz (wird bei erneuter Trackwahl desselben Tracks fortgesetzt).
- Neu: `displayOffWithTrack` — bei Display-an nach einer Display-aus-Phase mit geladenem Track erscheint
  `gpxhike: back from display-off with the track loaded - app stayed resident` (erscheint nur, wenn die
  Instanz die Aus-Phase wirklich überlebt hat = Feldbeweis für den Patch).
- Rezept: `FILES` ohne Keeper/Unit; postinst räumt Altlasten ≤ 1.4.11 auf (Unit disable/stop, daemon-reload,
  Resume-Flag löschen — opkg entfernt Binary + Unit selbst als „obsolete“, auf Uhr 1 beim Upgrade auf 1.4.13
  gesehen). **Launcher-Patch + bbappend jetzt im Repo** (`yocto/appends/asteroid-launcher/`, Tabelle/Restore/
  Snapshot in `yocto/README.md`) — die App hängt damit vom gepatchten Launcher ab.
- Patch-Pfad im Quelltext verifiziert: lipstick `topmostWindowRequestsGesturesDisabled` ←
  `window.overridesSystemGestures` (wird per `zasteroid_gesture_surface_v1`-Request in
  `LipstickCompositorWindow` gesetzt und bleibt für die Lebensdauer des Fensterobjekts);
  `Application_p::setOverridesSystemGestures` sendet nur bei Wertwechsel (early return) und bindet die
  Gesture-Surface einmalig an das erste `wl_surface` — ein erneutes Setzen desselben Werts sendet nichts,
  ein App-seitiges Re-Assert bringt also nichts (unterlassen). Ohne Patch (Stock-Launcher) schließt lipstick
  die App wie jede andere 5 s nach Display-aus (Statistik-Record wird bei erneuter Trackwahl wiederhergestellt,
  GPS muss neu gestartet werden).
- Smoke 110/110 (+2: Stub ohne Resume-API, Override-Flag hält über Display-aus, Instanz nach dem Wecken
  dieselbe); Logik 161/161 unverändert. Build ohne Warnungen; IPK md5 **dced88a4…** (184 310 B) in
  `gpxhike-dist/experimental/`. **Nicht auf einer Uhr installiert** (1.4.13 ist die Obermenge und drauf).

### Nächste Schritte
- [ ] **Praxistest 1.4.13 am Handgelenk (Nutzer):** Keep-alive (s. o.) und course-up (s. o.).
- [ ] Course-Urteil: gefällt es → Umschalter (z. B. Doppel-Tipp auf die Karte) oder dauerhaft, Parameter
      (`MIN_DIST_M`, `SMOOTH`, `TURN_DEG`) justieren; gefällt es nicht → 1.4.12 als Basis
      (`git revert 82d0b65` bzw. IPK aus experimental/).
- [ ] 1.4.13 auf Uhr 2 beim nächsten Anstecken (Launcher r2 ist dort drauf; Voraussetzung für Keep-alive).
- [ ] Kurs direkt vom Empfänger erst, wenn der geoclue-Master Velocity implementiert (Patch in `client.c`/
      master-provider) — nicht angefasst; die Logzeile `receiver course = …` zeigt, wenn es je ankommt.
- [ ] Alt: Master-Use-after-free-Spam, Provider-Zeitstempel aus der Systemuhr, Geoid im Provider.

## ✅ 12.12.2026 — Uhr 2: GPS ohne Fix (EPO ok, Verdacht RF-Strecke) + Launcher-Patch r2 installiert

### GPS: Nutzer meldet „Fix kommt nicht, auch nach Neustart"
- **EPO ist drauf und überlebt den Neustart:** `/data/misc/gps/EPO.DAT` md5 0ba3e67c… (12.12.), Rechte-Dienst
  lief beim Boot (`Finished Permissions …`), `/data` o+x, `/data/gps_mnl` root:android-inet 770, mnld läuft. Am
  Schreibtisch misst `test_gps` auf Uhr 2 dasselbe wie auf Uhr 1 dort: 13 im Almanach, **kein** Signal (SNR alle 0) —
  drinnen normal, trennt Software nicht von Antenne.
- **Journal der Nutzer-Sessions:** 17:31–17:34 (vor dem Neustart) „0 of 0 in view"; nach dem Neustart 17:37–17:49
  (~12 min): „0 of 0" → **17:38:24 „1 of 1 in view, strongest 27"** → 17:49:32 „0 of 13 in view, strongest 0".
  Der Almanach wurde also empfangen (mind. ein Sat über längere Zeit bei 27 dBHz), aber nie ein zweiter/dritter —
  kein Fix (4 nötig), kein einziges Positions-Update, `PositionSource error = 4`. Kein mnld-/EPO-Fehler im logcat
  (nur die bekannten agps-Socket- und epoll-Meldungen wie auf Uhr 1).
- **Einschätzung:** Wenn draußen getestet, ist 1 Satellit in 12 Minuten ein RF-Bild (Antenne/LNA/Kontakt), passend
  zur Nutzer-Info vom 06.12. („Uhr 2 hatte auch unter Stock-WearOS kein GPS"). Draußen auf Uhr 1: 12–17 mit Signal.
  **Nächster Schritt: beide Uhren nebeneinander (Fenster/draußen), „SAT x/y" vergleichen** — Uhr 2 müsste
  deutlich weniger „mit Signal" zeigen. Softwareseitig ist nichts mehr offen (gleiche Pakete wie Uhr 1).
- Falls doch softwareverdächtig: EPO mal testweise wegnehmen (mnld lädt EPO.DAT bei jedem Start; ein defekter
  Almanach/EPO-Satz könnte die Suche behindern) — auf Uhr 1 nie nötig gewesen.

### Launcher-Patch r2 auf Uhr 2 (Nutzer: „Relaunch kommt im Fensterrahmen und in der Trackauswahl hoch; mit dem
gepatchten Launcher lief das besser")
- Journal bestätigt das Wake-Problem von 08.12.: Relaunch 17:33:22 und 17:49:28 → `started, resumeFlag = true`,
  `layers = 1`, GPS an — die App *war* in der Navigation, aber das Fenster hängt im CSD-Rahmen und zeigt optisch
  Seite 1; 17:49:37 (9 s später) „app ended with the display on". Ohne Launcher-Patch schließt lipstick die App
  bei **jedem** Display-aus → jeder Weck läuft in diesen Zustand.
- **Installiert 17:59:** `asteroid-launcher 1:2.1+179+git0+30c4f3b066-r2` (IPK vom 06.12. aus
  `C:\Users\Heino\apps-dist`, md5 22c1ad64…), gleiche Upstream-Version wie das Stock-r1 auf Uhr 2 → direkter
  Upgrade. Binary md5 **98a24ab7… = identisch mit Uhr 1**. Original gesichert:
  `/home/ceres/asteroid-launcher.r1.bak` (md5 2280ad0a…). Lipstick danach per
  `systemctl --user restart asteroid-launcher` neu gestartet (neue PID, aktiv; Shutdown-Meldungen des alten
  Prozesses: `homeActive of null`, ShaderEffect-Warnungen — Abbaumusik). `daemon-reload` nachgezogen.
- Resident-Test **nicht programmatisch möglich**: D-Bus-Wake (`req_display_state_on`) wurde nach dem
  lipstick-Neustart 3× ignoriert (Display bleibt „off", bekanntes MCE-Verhalten, echter Knopfdruck nötig).
  Immerhin: eine mit Display-aus gestartete App-Instanz lief > 40 s unangetastet (ohne Patch: Kill nach ≤ 5 s).
  **Am Handgelenck zu prüfen:** App in Navigation → Display aus → wecken → App weiter in der Navigation, kein
  Rahmen, kein Trackliste-Sprung.
- **Sprache nach Neustart:** Apps starten jetzt mit `LANG=en_GB.utf8` (vor dem Neustart de_DE) — lipsticks
  `selectLocale` setzt LANG nur bei der *Auswahl* der Sprache (in den systemd-User-Manager), beim Boot wird es
  nicht erneut angewendet. App zeigt dank 1.4.11 Englisch statt IDs; Deutsch kommt zurück, sobald die Sprache in
  den Einstellungen neu gewählt wird. Nicht von mir geändert.
- Zustand 18:02: keine App, kein Keeper, kein Resume-Flag, Provider inactive, GPS-Chip aus
  (`WMT turn off GPS`), Launcher r2 aktiv.

## ✅ 12.12.2026 — 1.4.11 auf Uhr 2 installiert (75675600CA13FF13)

- **Vorher:** App 1.1.1-r1 (06.12.), GPS-Kette komplett (gleiche Versionen wie das Dist) aber Provider **r6**,
  Stock-Launcher r1 (kein Patch — bewusst so gelassen), 3 GPX-Tracks, alter Boot-Keeper (PID 369) lief,
  **kein `/data/misc/gps`/EPO** (Ursache des 9-min-Cold-Starts mit 0 Sats am 06.12.).
- **Installiert 17:12:** App `1:1.4.11-r1` + Provider `+git0+6d13f89535-r9` in einem opkg-Aufruf (Upgrades; die
  restliche Kette versionsgleich, nicht angefasst). Binär-MD5s = Build (`.so` 6b9db338…, Keeper 0076fd1c…,
  Provider c136ab57…). Das Paket-Upgrade entfernt den alten Keeper-Autostart
  („Removing obsolete file … default.target.wants/asteroid-gpxhike-keeper.service“); der noch laufende alte
  Keeper-Prozess wurde per `kill` beendet. 9 Übersetzungen + 9 `Name[xx]` installiert.
- **EPO.DAT frisch geladen** (`https://epodownload.mediatek.com/EPO.DAT`, 276 480 B, md5 0ba3e67c…, 12.12.) nach
  `/data/misc/gps/EPO.DAT` (0644 root, Verzeichnis 0755). Der EPO-Timer (`mtk-gps-epo.timer`) und der
  Rechte-Dienst sind aktiviert (postinst), udev-Regel liegt als `/etc/udev/rules.d/99-geoclue-gps.rules`
  (Paketname; auf Uhr 1 heißt die manuelle von 05.12. `99-gps.rules`). Gruppen/Rechte ok: ceres in `gps` und
  `android-inet` (3003), `/data` o+x, `/data/gps_mnl` root:android-inet 770, `/dev/gps` root:gps 660.
- **Ladetest:** keine QML-Fehler; Uhr 2 läuft mit **de_DE** → `translations: locale "de_DE" loaded - English
  fallback loaded` (dort war die rohe ID nie sichtbar, weil der deutsche Katalog existiert; en_GB-Bug betraf Uhr 1).
  `lastTrack` = Heino_Schneider_2026-11-29_14-50-05.GPX.
- **GPS-Kette auf Uhr 2 verifiziert** (`test_gps` ~22 s, drinnen): init → engine on → gps tracking started,
  NMEA 2 Hz (45 Epochen), mnld ohne Fehler. Danach per SIGINT beendet (`mnl2agps_gps_close` nach 4 s);
  `test_gps` hängt danach im HAL-Cleanup (bekannter Deadlock) → `kill -9`. **Chip geht erst ~60–90 s nach
  `gps_close` aus** (`GPS_close`/`WMT turn off GPS OK!`, dmesg 1013 s) — mnlds eigene Verzögerung, wie am
  10.12. („15–45 s"). Also auch beim Provider r9 (der das HAL-Cleanup überspringt) kein dauerhaft anbleibender
  Chip; mnld schaltet nach dem Close selbst ab. Erneut prüfen: `dmesg | grep 'WMT turn'` auf Uhr 1 nach einer
  Session. Ein `kill` von mnld (PID 238) zeigte keine Wirkung (Prozess blieb) — nicht weiter verfolgt.
- **Fallstrick `test_gps`:** ein Abbruch per Timeout/adb-Verbindungsabbruch sendet **kein** `gps_close` → Chip
  bleibt an. Immer SIGINT senden (`kill -INT <pid>`), danach ggf. `kill -9` (Cleanup-Deadlock).
- **Nebenbefund Uhr 2:** Hardware-Uhr geht ~2 h vor (`date -u` 18:17 bei real 16:18 UTC), Zeitzone
  `/etc/localtime → Atlantic/Cape_Verde` (−1) statt Europe/Berlin — die angezeigte Zeit stimmt dadurch
  zufällig fast (±1 min), alle Log-Zeitstempel (journal/logcat) liegen aber 2 h daneben. Nicht geändert —
  Nutzer sollte Zeitzone/Zeit einmal korrekt setzen (NTP/GPS).
- Uhr 2-Zustand 17:18: keine App, kein Keeper, kein Resume-Flag, GPS-Chip aus. Uhr 1 hat weiterhin **1.4.10**
  (1.4.11 liegt in `gpxhike-dist`, Installation beim nächsten Anstecken).

## ✅ 12.12.2026 — 1.4.11: Lokalisierung — englischer Rückfall + 9 Sprachen (nach dem eingefrorenen Release)

### Nutzerfrage
- „Wir haben bisher keine vernünftige Lokalisierung. Deutsch ist in Ordnung, aber andere Sprachen werden bisher nicht
  unterstützt?"

### Befund
- Infrastruktur war da: ID-basierte Übersetzung (`qsTrId`, 10 Texte in QML + App-Name), `i18n/asteroid-gpxhike.de.ts`
  (11 Texte), Build erzeugt `.qm` → `/usr/share/translations/`, `Name[de]` in der Desktop-Datei. Andere sichtbare
  Texte sind bewusst nicht übersetzt („SAT n/m", „± N m", Zahlen).
- **Aber:** `AsteroidApp::application()` (`qml-asteroid-src/src/app/asteroidapp.cpp`) installiert nur einen
  Übersetzer für die Systemsprache (`QTranslator::load(QLocale(), app, ".", "/usr/share/translations", ".qm")`);
  ein Fehlschlag wird nur geloggt — das war die Journal-Zeile `Failed to load "en_GB" translations`, bei jedem
  Start. Und `qsTrId` zeigt ohne Katalog **nicht** den englischen Quelltext aus dem `//%`-Kommentar, sondern die
  **rohe ID** (Host-Test: `qsTrId("id-stat-walked")` → `id-stat-walked`). Folge: auf jeder Uhr ohne deutschen
  Katalog — auch auf Uhr 1 mit **en_GB** — zeigten Statistik-Beschriftungen und Hinweise („Warte auf GPS",
  „Tippen für Start", „Pausiert", Fehler) rohe IDs. Lipstick selbst löst das mit einem zusätzlich installierten
  englischen Rückfallkatalog (`localemanager.cpp`), Apps über `AsteroidApp` haben den nicht.

### Fix (PV 1.4.11, PR r1)
- `src/main.cpp`: nach `AsteroidApp::application()` zwei zusätzliche `QTranslator` (Kinder der App): zuerst der
  **englische Rückfallkatalog** (`asteroid-gpxhike.en`), dann der **Locale-Katalog nochmal** (`load(QLocale(), …)`).
  Qt durchsucht Übersetzer in umgekehrter Installationsreihenfolge → Locale gewinnt, Englisch füllt den Rest,
  `AsteroidApp`s eigener (evtl. leerer) Übersetzer kommt zuletzt. Log beim Start:
  `gpxhike: translations: locale <lang> loaded|none - English fallback loaded|MISSING`.
- Kataloge in `i18n/`: **de, en, fr, es, it, nl, pt, pl, sv** (fr–sv erste, ungeprüfte Übersetzungen der 11 kurzen
  Texte; App-Name bleibt „GPX Hike", nur de „GPX-Wanderung"). Desktop-Datei bekommt `Name[en] … Name[sv]`.
- Verifikation: Host-Testprogramm gegen die echten `.qm` (Qt-Header aus `qtbase-native/6.11.3/build/include`,
  Link gegen `libQt6Core.so.6.11.3` des SDK): de_DE → „Gegangen | Warte auf GPS"; **en_GB → „Walked | Waiting for
  GPS"**; fr_FR → „Parcouru | En attente du GPS"; sv_SE → „Gått | Väntar auf GPS"; da_DK (kein Katalog) →
  „Walked | Waiting for GPS". Gegenprobe altes Verhalten (nur Locale-Katalog): en_GB und fr_FR → `id-stat-walked`.
- Build: wegen neuer `.ts`-Dateien `bitbake -c clean` nötig (Liste wird zur Configure-Zeit gelesen); Image enthält
  9 `.qm`; `lconvert` zeigt den kompilierten fr-Katalog mit allen 11 Texten. Logik 161/161 (QML unverändert).
- IPK md5 64dcd3fe… in `gpxhike-dist` + Windows-Dist. **Noch nicht auf der Uhr** (beim Build abgezogen) —
  Installation + Prüfung des Start-Logs (Locale en_GB → „Walked") beim nächsten Anstecken. Release-Ordner 1.4.10
  unverändert (SHA256 erneut geprüft).

## 🔒 12.12.2026 — Release 1.4.10 eingefroren (`v1.4.10`)

- **Git:** alle Änderungen seit 1.4.3-r4 (1.4.4–1.4.10) committed, annotiertes Tag **`v1.4.10`**
  (Autor wie bisher `gpxhike <gpxhike@localhost>`, per `-c`; kein Remote konfiguriert). Neue Dateien im Repo:
  `CHANGELOG.md` (1.4.4–1.4.10 + GPS-Stack) und **`yocto/`** — Snapshot der Build-Eingaben außerhalb des Repos
  (App-Rezept `asteroid-gpxhike_git.bb` mit PV 1.4.10/PR r1 und `externalsrc` auf dieses Repo; Provider-
  bbappend r9 mit allen Patches/Units/`mtk-gps-epo`), inkl. `yocto/README.md` (Restore-/Rebuild-/Snapshot-Pfade).
  Damit enthält der Tag alles, um den Stand bitgleich nachzubauen.
- **Eingefrorener Release-Ordner** `~/asteroidos/releases/asteroid-gpxhike-1.4.10/` (+ Kopie unter
  `C:\Users\Heino\gpxhike-release-1.4.10\`): `dist/` (alle IPKs + install.sh/install-windows.cmd/verify.sh/
  watch-Paketlisten aus `~/asteroidos/gpxhike-dist`, Stand 16:26), `SHA256SUMS` über alles,
  `source/asteroid-gpxhike-1.4.10.tar.gz` (`git archive` des Tags, ohne `.git`), `RESTORE.md`.
- **Paketstand im Release:** App `1:1.4.10-r1` (IPK md5 c16044aa…), Provider `+git0+6d13f89535-r9`
  (md5 9752b858…), geoclue 0.12.99-r0, qtpositioning 6.11.3-r0 (+ geoclue-Plugin 1.0-r0), libqt6serialport6,
  libglib-2.0-utils, libqofono-qt6-0, libqofonoext-qt6-1 — identisch mit dem auf Uhr 1 installierten Stand
  (Binär-MD5s gegen `packages-split` des 1.4.10-Builds geprüft und in `BINARIES.md5` festgehalten: App `.so`
  741dcd99…, Keeper 2e10b0e3…, Provider c136ab57…; `restore.sh` vergleicht sie mit der Uhr).
- **Zurückkehren:** Quellen `git checkout v1.4.10` (+ `yocto/`-Dateien zurückkopieren, siehe
  `yocto/README.md`); Uhr: `restore.sh` im Release-Ordner (über adb, `opkg install --force-downgrade` —
  auch von einer neueren Version zurück; das normale `dist/install.sh` macht keine Downgrades). Der Provider
  muss mit r9 installiert sein (App 1.4.7+).
- Getestet mit diesem Stand: Logik 161/161, Smoke 108/108; Nutzer-Praxistest „gut benutzbar und
  releasefähig" (1.4.10).

## ✅ 12.12.2026 — 1.4.10: Genauigkeitsanzeige geht ohne Empfang auf „--" (grau) zurück

### Nutzermeldung (1.4.9)
- Drinnen ohne Empfang blieb die Genauigkeitsanzeige grün mit dem letzten Wert; sie soll wie SAT grau
  werden und auf „--" zurückfallen.

### Ursache und Fix (PV 1.4.10, PR r1)
- `accuracyCurrent` wurde nur im Fix-Handler gesetzt — der läuft nur, solange Fixes ankommen. Hört der
  Empfänger drinnen auf zu liefern, blieb der letzte Zustand (grün) stehen. SAT hängt dagegen an
  `fixReliable` (Fix-Timeout).
- `main.qml` (NavPage-Wiring): `accuracyCurrent: app.accuracyCurrent && app.fixReliable`; `NavPage.qml`:
  Text nur bei `accuracyCurrent` → „± N m", sonst „--" (grau). Der „letzter Wert grau"-Zustand entfällt
  damit. objectName des Labels jetzt `accuracyLabel` (für den Test).
- Smoke +2 / umgestellt („--" vor dem ersten Fix; ohne Evidenz „--" grau; **Fix-Timeout → „--" grau**
  (der gemeldete Fall); Schein-Fix → „--"; frozen → „--"; lebendig → „± 2 m" grün) = **108/108**; Logik
  161/161.
- Build ohne Warnungen; IPK md5 c16044aa… in `gpxhike-dist` + Windows-Dist. **Installiert 16:26**
  (`1:1.4.10-r1`, `.so` 741dcd99… = Build). Die laufende App des Nutzers (1.4.9) blieb unangetastet —
  1.4.10 greift nach dem nächsten App-Start.

## ✅ 12.12.2026 — 1.4.9: Genauigkeit „± N m" unter der SAT-Anzeige

### Nutzerwunsch
- Unterhalb der SAT-Anzeige eine Genauigkeitsangabe in Metern (die Information liegt in jedem Fix).

### Umsetzung (PV 1.4.9, PR r1)
- `main.qml`: `lastAccuracy` / `accuracyCurrent` als **normale Properties, gesetzt im Fix-Handler** (bewusst
  keine von `position` abgeleiteten Bindings): Die Genauigkeit ändert sich auch bei unveränderter Koordinate, und
  das darf die „nichts geändert"-Abfrage (keue Neuberechnung, kein Repaint) nicht aushebeln. Nur Fixes **mit
  Evidenz** zählen (die behauptete Genauigkeit eines Schein-Fixes wird nicht angezeigt); ohne aktuellen
  vertrauenswürdigen Fix bleibt der letzte Wert (grau), „--" wenn nie einer da war; Reset beim Trackwechsel.
- `NavPage.qml`: neues Label `accuracyLabel` (objectName „statusLabel") unter `satsLabel`, sichtbar nur während
  der Navigation, Text `± N m` (Math.round), grün wenn aktuell, sonst grau. Rechte Spalte jetzt: Batterie,
  Höhe, SAT, ± Genauigkeit.
- Smoke +6 („± 5 m" grün unter SAT inkl. `checkInside` der Runddisplay-Geometrie mit dem neuen Label; ohne
  Evidenz letzter Wert grau; Schein-Fix-„2 m" wird nicht übernommen; vertrauter Fix → „± 2 m" grün; frozen →
  grau) = **106/106**; Logik unverändert 161/161.
- Build ohne Warnungen; IPK md5 c17c1a9a… in `gpxhike-dist` + Windows-Dist. **Installiert 16:07**
  (`1:1.4.9-r1`, `.so` 31cd42ce… = Build). Die laufende App des Nutzers (1.4.8, von ihm gestartet, in der
  Navigation) blieb unangetastet — 1.4.9 greift nach dem nächsten App-Start.
- **1.4.8 im Praxistest des Nutzers bestätigt (Journal 15:58–16:00, drinnen):** Empfänger meldet Fixes mit
  „2–4 m" bei 0–3 Satelliten mit Signal (strongest 17–26) → „fix without evidence: only N satellites with
  signal", grau, Alarm pausiert; 15:59:34 kurz 4–5 mit Signal (strongest 33–36) → „fix with evidence again" →
  sofort „off-track alarm, distance = 27 m" (regelkonform: echter Fix, Haus liegt abseits des Tracks).
- Nicht prüfbar von hier: Optik der vierten Zeile (Screenshots unbrauchbar) → Nutzer.

## ✅ 12.12.2026 — 1.4.8: Schein-Fixes drinnen (SAT grün, wandernde Anzeige, Fehlalarme) und „SAT hängt"

### Nutzerbericht (Test 1.4.7, 13:16–15:24)
- Draußen Fix; dann drinnen auf den Tisch: Anzeige „wanderte", SAT blieb grün, Warnung der
  Tracküberwachung. Später genommen: SAT immer noch grün „1/10 oder so". Draußen sofort gut, „irgendwann
  Leben in SAT" (2/11 …); wieder drinnen: SAT nach ca. 30 s grau.

### Befund (Journal) — zwei Dinge, kein Anzeigefehler der App
- **Drinnen liefert der MTK-Motor stundenlang Schein-Fixes mit behaupteter Genauigkeit 1–8 m** (13:17–15:13,
  bei 10-s-Takt weiter): Position wandert 20–60 m (z. B. 13:22:56 46 m neben dem Track bei „8 m"), Höhe
  springt 279–327 m. **12 Fehlalarme** (17–59 m, dann jeweils „back on track"), da „reliable" nur an
  Genauigkeit ≤ 50 m hing. Die Genauigkeit ist ein Geometrie-(DOP-)Wert und ignoriert die Signalqualität.
- **„SAT hängt" = eingefrorenes Satellitenbild:** von 13:17:05 bis 15:14:17 (fast 2 h) keine einzige Änderung
  von inUse/inView (1/12) — der Empfänger meldete dieselben Werte weiter, während „Fixes" kamen. Draußen
  ändert sich das Bild mit jeder Epoche (NMEA-Aufzeichnung 09:57–10:04: gerundete Signale nur in 3–5 % der
  Epochen identisch zur vorigen, längste Folge 1 s; 12–17 Satelliten ≥ 20 dBHz). Drinnen nach echter
  Abschirmung (15:17:55, 15:21:20): „fix lost" nach 15/25 s → grau ✓ (das war das „ca. 30 s").
- Die kurzen grünen Phasen 15:16:43–15:17:40 und 15:19:55–15:21:20 waren Schein-Fixes direkt nach dem
  Reinkommen (Motor trackte noch Reste).

### Fix (PV 1.4.8, PR r1): Fix-Nachweis v2 — `src/qml/fixevidence.js` (rein, getestet)
- Ein Fix zählt nur mit **allen**: Genauigkeit ≤ 50 m; Satelliteninfo vorhanden und nicht älter als der
  Fix-Timeout (15 s bei 1 Hz, 25 s bei 10 s); **≥ 4 Satelliten mit Signal ≥ 20** (MTK-Skala, wie GSV; ein 3D-Fix
  braucht vier); Satellitenbild hat sich **innerhalb der letzten 60 s geändert** (Signatur = sortierte,
  gerundete Signale > 0). Ohne Evidenz: Punkt grau, `distanceToTrack = NaN`, kein Alarm, Statistik pausiert,
  Höhe „letzter Wert grau" (wie bisher). `rejectReason(acc, state, now, freshMs)` liefert den Grund
  (Log „fix without evidence: <why> | accuracy … | satellites N with signal of M in view, strongest X").
- App-seitig zusätzlich behoben: „nichts geändert"-Abfrage vergleicht jetzt auch `reliable` — bei identischer
  Koordinate blieb sonst der alte Grau/Grün-Zustand hängen (Schein-Fix und echter Fix können dieselbe
  Koordinate teilen; vom Smoke-Test aufgedeckt).
- **SAT-Label zeigt jetzt „mit Signal / in Sicht"** (z. B. „SAT 13/18") statt der unbrauchbaren „in use"-Zahl
  (0–2 bei 13 in Sicht); „in use" wird nur noch geloggt. Neues Log je Wechsel: „satellites with signal (>= 20)
  = N of M in view, strongest X"; Positions-Log: „sats with signal = N/M" bzw. „-> no evidence (<why>)".
- Kalibrierung: Schwelle 60 s weit von Fehlalarmen draußen (draußen längste identische Folge 1 s).
  Unklar bleibt die Trennschärfe bei Fensterplatz/Schwachsignal (4+ Satelliten ≥ 20 trotz Mehrweg) —
  dann gäbe es weiterhin Evidenz mit größerem Fehler; Log zeigt es („strongest", N).
- Tests: Logik +22 (Signatur, usable/max/count, identisches Bild = keine Änderung, 20 vs 19.9, 3 vs 4
  Satelliten, drinnen 12 ohne Signal, frozen 60/61 s/lebendig, stale 25 s/25.001 s, keine Info, leere Liste,
  Schwellen) = **161/161**; Smoke +6 (SAT-Label „mit Signal/in Sicht", „SAT 0/3" ohne Signal, Indoor-Schein-Fix
  2/12 → grau/kein Alarm/keine Entfernung/Höhe nicht aktuell, eingefrorenes Bild: eben erscheinen = Evidenz,
  1,1 s identisch = Evidenz, > 1,5 s = „frozen", lebendig = Evidenz) = **100/100**. Stub jetzt mit
  `signalStrength` (jittert; `satFrozen` replayt identisch; `emitFix` wiederholt das Bild wie ein echter
  Empfänger; inView 0 = Lücke). Testfallen: Fix-Timeout-Override 400 ms aus früheren Fällen muss vor
  1,1-s-Schritten zurückgesetzt werden; zwei Fixes in derselben ms = „wiederholter Fix".
- Build ohne Warnungen; IPK md5 182f3718… in `gpxhike-dist` + Windows-Dist. **Installiert 15:43**
  (`1:1.4.8-r1`, `.so` f4ba4049… = Build). Headless: keine QML-Fehler; am Tisch „satellites with signal
  (>= 20) = 0 of 13 in view, strongest 0". Uhr 15:45 aufgeräumt (Provider inactive, gps_close 15:44:41).
- **Offen: Praxistest** (drinnen: grau trotz „Fix", kein Alarm; draußen: grün mit „SAT n/m", Alarm funktioniert).

## ✅ 12.12.2026 — 1.4.7 + Provider r9: „draußen kein Empfang / hängt nach Trackwechsel" — Ursache war der GPS-Dienst

### Nutzerbericht (Test 1.4.6, 12:10–12:36)
- Draußen kein Empfang; nach einem Trackwechsel hing die App kurz komplett; Verdacht „App läuft mehrfach".
- Prüfung: **keine Doppelinstanz** in diesem Test (drei Starts nacheinander: 15327 → 15584 → 15617; der
  zweite „booster"-Prozess ist nur der vorgewärmte Launcher-Booster). Eine Doppelinstanz gab es real um
  10:33 (Keeper-Relaunch + manuell) und am 11.12. → Einzelninstanz-Schutz trotzdem eingebaut.

### Ursache (Journal + Android-logcat + /proc) — nicht die App
- 12:10–12:12 lief alles (Fixes mit Höhe 301–306 m MSL). 12:12:15 App beendet → 12:12:45 GPS-Stopp erreicht
  mnld (`mnl2agps_gps_close`). **12:13:25 GPS-Neustart (Play nach Trackwechsel): bei mnld kommt nie ein
  `gps_init` an; 25 s später** `Failed to set Geoclue positioning requirements … InvalidObjectPath` + Master
  `Error setting provider options: Did not receive a reply` = der „Hänger" (blockierender D-Bus-Aufruf des
  Qt-Plugins). 12:32 neue Instanz: auch kein `gps_init` → draußen kein Empfang.
- Der Provider-Prozess (PID 15534, seit 12:10:50 „active (running)") war ein **Zombie**: Hauptthread in
  `futex_wait` (syscall 0 = restart_syscall, FUTEX_WAIT), HAL-Thread 15536 weiter in `epoll_wait`, Idle-Exit
  (30 s) nie gefeuert, keine D-Bus-Antwort mehr. Gegenprobe im Journal: der Idle-Exit (`have been idle for too
  long, quitting`) kam heute genau **einmal** durch — 10:43:01, nach einer kurzen Sitzung ohne Fix (15 s);
  nach 10:30:11 und 12:12:45 (Sitzungen mit Fix, Minuten) **nie**.
- Mechanismus: `gps_state_stop()` der MTK-HAL (Pike) wartet auf eine Quittung ihres State-Threads, die nie
  kommt, weil die Control-Pipe nicht im epoll liegt (`epoll register control_fd error`, seit jeher im logcat).
  Der Stopp erreicht mnld vorher (Chip geht aus), dann hängt der Hauptthread → Hauptschleife tot → der
  nächste Start läuft ins Leere. Ein frischer Prozess (D-Bus-Aktivierung) startete heute immer (10:18, 12:06,
  12:10, 12:59). Die frühere Annahme „GNSS-Neustart im selben Prozess hängt" war also nur das Symptom.
- Unabhängig davon: `geoclue-master` emittiert nach einem App-Ende mit 2 Hz `G_TYPE_CHECK_INSTANCE … failed`
  (Use-after-free toter Clients; seit 10:47:41, 1365 Zeilen heute) — harmlos für neue Clients (12:11 kamen
  trotz der Fehler echte Fixes), aber Journal-Lärm; nicht behoben.

### Fix A: Provider `geoclue-provider-hybris-hal` r9 (Patch 0005 „fresh process after stop + watchdog")
- `gnssStop()` läuft auf einem abgetrennten `std::thread`; die Hauptschleife wartet nie darauf.
- Kein Client mehr nach einem Stopp ⇒ Prozess-Exit (200-ms-Poll nach `s_stopDone`, spätestens 8 s),
  **ohne Destruktoren** (`_exit(0)`; die HAL-Cleanup würde ebenso ewig warten). Idle-Exit ebenfalls `_exit(0)`.
- **Wachhund:** Heartbeat-Timer (1 s) im Hauptthread + Thread, der bei > 12 s Stillstand `_exit(3)` zieht.
- `set_position_mode`-Fehler → `StatusError` statt still; Start während des Exits → `StatusError` (der
  Retry des Clients trifft den frischen Prozess).
- Fallstrick beim Bauen: der erste r9-Build lief **ohne** den Patch (SRC_URI-Edit gescheitert, PR-Edit nicht)
  → immer Binärstrings gegenprüfen (`strings … | grep 'main loop stalled'`).

### Fix B: App 1.4.7 — nur eine Instanz
- `invoker --single-instance` ist ein No-Op … **aber nicht immer**: Im Test blockierte der Launcher einen
  Zweitstart selbst (invoker Exit 0, kein zweiter Prozess); um 10:33/11.12. kam es trotzdem zu zwei Prozessen.
- Neu `src/singleinstance.{h,cpp}` (+ `instancepaths.h`, vom Keeper mitbenutzt): die laufende Instanz hält
  `flock` auf `$XDG_RUNTIME_DIR/asteroid-gpxhike.instance.lock` (mit PID) und lauscht auf
  `…/asteroid-gpxhike.instance`; eine zweite Instanz schickt „quit", wartet (3 s, dann SIGTERM, nach 5 s
  weiter), bevor ihr Fenster entsteht. Die alte geht den **graceful**-Weg (`aboutToQuit` → `shutdown()`), mit
  Property `gpxhikeReplacing` ⇒ Resume-Flag weg wie „vom Nutzer geschlossen" (auch bei Display-aus).
- Keeper: startet keinen Relaunch, wenn auf dem Instanz-Socket schon eine App antwortet (wartet nur die
  Grace-Zeit).
- Gerätetest mit einem cross-kompilierten Hilfsprogramm (`/tmp/insttest` auf dem Host, hold/probe; Qt aus dem
  recipe-sysroot der App, Arch-Flags `-march=armv7ve -mfpu=neon -mfloat-abi=hard`, ohne sie fehlt
  `gnu/stubs-soft.h`):
  - App läuft (17113), `insttest probe` → „another instance is running (pid 17113) - asking it to quit" →
    App „a new instance asked me to quit - making room" + „display status at shutdown off", Resume-Flag weg →
    Probe „acquired" nach 220 ms. ✅
  - `insttest hold`, dann App → App „another instance is running (pid 17433)" → Halter „quit requested ->
    leaving" (1 ms) → App startet durch (`started, resumeFlag = true`). ✅
  - Keeper-Relaunch-Skip nicht auslösbar (D-Bus-Weck ignoriert, bekannt); Logik = 300-ms-Socket-Probe.

### Fix-Verifikation Provider auf der Uhr (r9)
- App hart beendet (SIGTERM) 12:58:01 → Master-GC nach 30 s → Provider-Stop per Helfer-Thread → mnld
  `gps_close` 12:58:31 → Prozess-Exit, Unit inactive/0. Neustart 12:59:16 → frische Aktivierung → `gps_init`. ✅
  (genau die Sequenz, die um 12:13/12:32 versagte)
- App graceful beendet 13:03:22 → `gps_close` 13:03:53 → Exit. ✅  Wachhund: 2-minütige Sitzung ohne
  Fehlalarm (Hauptthread im `poll`). ✅
- Fallstrick: `systemctl --user stop geoclue-providers-hybris.service` bei laufendem GPS tötet den Provider
  **ohne** `gps_close` (Chip bleibt an!) → danach eine App-Sitzung starten und graceful beenden, damit r9
  sauber stoppt. Für Test-Resets also lieber: App beenden, 35 s warten.

### Build / Install / Stand
- App PV 1.4.7, PR r1: IPK md5 11b10774…; Provider r9: md5 9752b858…; beide in `gpxhike-dist` und den
  Windows-Dist-Ordnern (r8/r6 dort ersetzt). Host-Tests unverändert grün (139/139, 94/94).
- **Installiert 12:55** (`1:1.4.7-r1`, `.so` 9f599883…, Keeper f9d05812…, Provider c136ab57… = Builds).
- Uhr 13:04 aufgeräumt: keine App, kein Keeper, keine Flags/Sockets, Provider inactive, GPS-Chip aus.
- **Offen: Praxistest draußen durch den Nutzer** (Empfang nach Trackwechsel/Neustart; keine Doppelinstanz mehr).
- Später: Master-Use-after-free-Spam; Geoid im Provider; Zeitstempel aus der Systemuhr.

## ✅ 12.12.2026 — 1.4.6: Track bis zum Bildschirmrand, Start-/Zielsymbol, Bergsymbol vor der Höhe

### Nutzerwünsche / Findings
- „Testtour-Estia" (Komoot, wenige Wegpunkte → lange Linien): Track teils gar nicht im Display, z. B. beim Start.
- Dazu gewünscht: Start mit kleinem Symbol, Ziel mit Mini-Zielflagge, kleines Bergsymbol vor der Höhe.

### Ursache (Culling im TrackCanvas) und Fix
- Es wurden nicht nur „komplett sichtbare" Stücke gezeichnet, sondern: der **Eintritt** in den Sichtbereich
  wurde vom letzten Außenpunkt an gezeichnet, der **Austritt** aber nicht — der Strich endete am letzten Punkt
  *innerhalb*. Bei langen Abschnitten fehlt damit der ganze sichtbare Rest (wenige Wegpunkte — oder jeder Track
  beim Hineinzoomen: der Testtrack hat 55,6-m-Abschnitte bei 50-m-Radius). Zwei Außenpunkte, deren Verbindung die
  Sichtfläche querft, wurden gar nicht gezeichnet.
- `gpx.js clipSegment()` (Liang–Barsky) + `TrackCanvas.traceTrack(ctx, metrics)`: je Abschnitt clippen, sobald
  ein Ende außerhalb liegt; beide innen unverändert (Sub-Pixel-Merge); Bounding-Box-Culling je Segment bleibt.
  `ctx` braucht nur moveTo/lineTo → der Host-Test zeichnet in einen Rekorder. `metrics()` bündelt die
  Bildabbildung (nutzt jetzt auch `arrowPlacement`).

### Symbole
- **Start** = erster Punkt des ersten Segments: offener Ring (r 9,5 px, weiß mit dunkler Kontur) mit Punkt —
  groß genug, um um den eigenen Positionspunkt (Ring bis 8,3 px) sichtbar zu bleiben. **Ziel** = letzter Punkt
  des letzten Segments: Mast 13 px mit kariertem Fähnchen 9×6,5 px (3×2 Karos). Beide unter Richtungspfeil und
  Positionspunkt, nur wenn (teilweise) auf dem Canvas; bei einer Rundtour Ring und Flagge am selben Ort.
- **`MountainIcon.qml`** (neu: Canvas, ~1,35 em × 0,8 em, zwei Gipfel mit dunkler Kontur, folgt der Farbe des
  Höhen-Texts): NavPage links vom Höhen-Label (versteckt bei „--"), StatsPage in einer Row davor (ein
  verstecktes Icon belegt keinen Platz → „--" bleibt zentriert). In `src/CMakeLists.txt` (qml_module)
  eingetragen (Pitfall 17).

### Tests / Build / Install
- Logik +13 (`clipSegment`) = **139/139**; Smoke +7 (Start = erster / Ziel = letzter Punkt, Übersicht: beide
  sichtbar, eingezoomt: beide aus; langes Stück bis −8/248 px geclippt statt weggelassen; Bergsymbol versteckt /
  angezeigt / links der Zahl / gleiche Farbe; Statistikseite) = **94/94**. Eigene Falle: beim Einfügen von
  `clipSegment` einen `/*!`-Kommentar nicht geschlossen → `distanceM` verschluckt → Smoke 24 FAIL (behoben).
- PV 1.4.6, PR r1; Build ohne Warnungen; IPK `asteroid-gpxhike_1.4.6-r1_armv7vehf-neon.ipk` (md5 240a6fe2…) in
  `gpxhike-dist` und beiden Windows-Dist-Ordnern. **Installiert 12:06** (`1:1.4.6-r1`, `.so` md5 d97ed8e8… =
  Build). Headless-Test mit Resume-Flag direkt in die Navigation: keine QML-Fehler; die gecachte Position des
  Plugins kam gleich mit `first fix with altitude 308 m MSL, 356 m ellipsoidal (HAL)` (→ 1.4.4 greift auf dem
  Gerät). Uhr 12:08 aufgeräumt (keine App, kein Keeper, kein Flag, Provider gestoppt).
- Nicht prüfbar von hier: Optik der drei Symbole (Screenshots unbrauchbar) → Nutzer schaut sie sich an.

## ✅ 12.12.2026 — 1.4.5: 2 Hz bei Display-an, Pfeil rückt vom Positionspunkt weg

### Nutzerwünsche
- 2 Hz statt 1 Hz bei Display-an („der Provider liefert doch eh 2 Hz — bringt 1 Hz etwas?").
- Auf dem Track überlagert der Pfeil den eigenen Punkt → bei auch nur teilweiser Überlappung entlang des Tracks
  in Wanderrichtung verschieben, bis beide getrennt sind.

### Bewertung 2 Hz
- Empfänger, Provider und Qt-Plugin liefern 2 Hz, unabhängig vom angeforderten Intervall. Das Plugin klemmt
  `updateInterval` auf `MINIMUM_UPDATE_INTERVAL` 1000 ms (`qgeopositioninfosource_geocluemaster.cpp:234`,
  `qMax`) → die Property zeigt 1000 ms (Log „GPS interval = 500 ms", dann „= 1000 ms"), die Signale kommen
  trotzdem mit 2 Hz (12.12. gemessen). 1 Hz war nur die App-Drossel (`gpsIntervalMs − 200`).
- Vorteil von 2 Hz: halbe Sprungweite von Punkt, Karte und Entfernung (bei 1,4 m/s und 50-m-Radius 3,4 px je
  0,5 s statt 6,8 px je 1 s). Preis: eine Distanzberechnung und ein geculltes Repaint mehr pro Sekunde bei
  Display-an; Display und GNSS-Chip dominieren den Verbrauch. Statistik ist zeitbasiert, der Alarm hat seine
  10-s-Drossel → unverändert. Journal-Log weiter etwa alle 10 s (jetzt alle 20 Fixes).

### Umsetzung (PV 1.4.5, PR r1)
- `main.qml`: `gpsIntervalOnMs` 1000 → 500. **Stale-Regel:** Fixes tragen nur Sekunden-Zeitstempel (Plugin
  `fromSecsSinceEpoch`) → der zweite Fix derselben Sekunde ist gültig, wenn die Position anders ist; verworfen
  werden ältere Zeitstempel und wörtliche Wiederholungen (`lastFixLat/Lon`). Log-Kadenz
  `max(10, round(10000 / gpsIntervalMs))`. `nearestPoint` trägt jetzt `seg/idx/t` (liefert `nearestOnTrack` mit).
- `gpx.js`: `pointAhead(segments, s, i, t, aheadM)` — entlang des Tracks laufen (Lücken zwischen Segmenten als
  Strecke), am Trackende extrapolierter Weiterblick; landet man < 1 mm vor einem Stützpunkt, zeigt die Richtung
  über ihn hinweg (sonst Floating-Noise). `pointTriangleDist(px, py, x1..y3)`.
- `TrackCanvas.arrowPlacement()` (eigene Funktion → host-testbar): Pfeildreieck (Spitze 14, Heck −8/±9 px) gegen
  den Punkt (Ring 8,3 px) + 3 px Luft; bei Berührung in 3-px-Schritten bis 60 px entlang des Tracks vorrücken,
  Richtung dort = Trackrichtung; am Trackende so weit wie möglich; ohne Fix (Vorschau) und neben dem Track
  unverändert. `onPaint` zeichnet nur noch das Ergebnis (Randpfeil unverändert).
- Tests: Logik +17 (`pointAhead` 12, Dreieck 5) = **126/126**; Smoke +3 (Intervall 500, Pfeil auf dem Track
  vorgerückt und frei, neben dem Track unverändert) = **87/87**; Erwartungen „updateInterval === 1000" → 500.
  Fallen: das Ecke-Fixture lag der zweiten Kante näher (2 m vs. 2,2 m); „exakt auf einem Stützpunkt landen".
- Build ohne Warnungen; IPK `asteroid-gpxhike_1.4.5-r1_armv7vehf-neon.ipk` (md5 dc77cfbb…) in `gpxhike-dist`
  und beiden Windows-Dist-Ordnern. **Installiert 11:30** (`1:1.4.5-r1`, `.so` md5 a5cd886e… = Build),
  Headless-Ladetest ohne QML-Fehler. Uhr-Zustand 11:32: keine App, kein Keeper, kein Flag, Provider gestoppt.

## ✅ 12.12.2026 — 1.4.4: Höhe wird angezeigt — Ursache war ein App-Bug (`coordinate.altitudeValid`)

### Beweiskette (Spaziergang 10:45–10:48, alle Diagnose-Schalter an)
- Provider: `Set location … 357.2–362.3`, **191/191 mit Höhe, 0× nan**.
- dbus-monitor (Session-Bus, `interface='org.freedesktop.Geoclue.Position'`, Datei auf der Uhr): Provider-Signal
  191× `int32 7` mit numerischer Höhe; Master-Clients 105/107 (262×/524×) ebenfalls `fields 7`, Höhe numerisch.
- Qt-Plugin (`qtlogging.ini`): 130× `position changed with fields 7` und direkt danach
  `QGeoPositionInfo(…, QGeoCoordinate(50.873991667, 8.04033, 362.3), HorizontalAccuracy=5.6, VerticalAccuracy=5.6)`.
- App in derselben Millisekunde: `position … accuracy = 6 m  no altitude`.

### Ursache
- Qt 6.11.3-Quelltext: das QML-`coordinate` kennt nur `latitude`, `longitude`, `altitude`, `isValid`
  (`qgeocoordinate.h`) — **kein `altitudeValid`**; das gibt es nur am `Position`-Typ
  (`qdeclarativeposition_p.h`). `c.altitudeValid` ist still `undefined` → seit 1.1.3 „no altitude", obwohl
  Treiber, Provider, geoclue-Master und Qt-Plugin die Höhe durchreichten. Der Host-Smoke-Test-Stub trug
  `altitudeValid` fälschlich auf der Koordinate → der Fehler war unsichtbar. Damit sind alle früheren Hypothesen
  („HAL setzt das Flag nie", „2D-Fix") endgültig vom Tisch; die Höhe kam am 08.12. wie heute am Provider an.

### Fix (`main.qml`, Stubs, Tests; PV 1.4.4, PR r1)
- `altOk = isFinite(c.altitude)` für Log, `position.altValid` und den „nichts geändert"-Check.
- **Anzeige über Meer:** `app.altitude = alt − geoidSepM` (`property real geoidSepM: 47.8`; der MTK-HAL liefert
  Meereshöhe + Geoid-Trennung aus GGA). In Mitteleuropa auf wenige Meter richtig, sonst anpassen. Log jetzt
  `first fix with altitude <MSL> m MSL, <ellipsoidisch> m ellipsoidal (HAL)`.
- Stubs spiegeln Qt (Koordinate ohne `altitudeValid`, `Position.altitudeValid`); 2 neue Checks (Stub-Treue,
  647,8 m → „600 m"). **Smoke 84/84, Logik 108/108**; Gegenprobe mit altem Code: 5 FAIL → der Test findet den Bug.
- Bitbake ohne Warnungen; IPK `asteroid-gpxhike_1.4.4-r1_armv7vehf-neon.ipk` (md5 c2c0bd14…) in `gpxhike-dist`
  und beiden Windows-Dist-Ordnern (alte 1.4.3-r4 entfernt). **Installiert 11:02** (`1:1.4.4-r1`, `.so` md5
  59059e0e… = Build), Headless-Ladetest ohne QML-Fehler.
- **Diagnose-Schalter alle entfernt** (Provider-Drop-in + daemon-reload, `qtlogging.ini`, `gpx-dbusmon`, Dateien in
  `/run`). Zustand 11:04: keine App, kein Keeper, kein Flag, Provider inactive → Nutzer startet die App selbst
  (sein Wunsch: vorher alles beenden).

### Nebenbefunde
- Dritter Spaziergang 10:32–10:40 datenlos: GNSS-Neustart im laufenden Provider-Prozess hing (Master „Did not
  receive a reply", 25 s), dazu Doppelinstanz (Keeper-Relaunch + manuell) → SAT 0/0. Frischer Provider-Prozess
  startet sauber. Reparatur-Idee: Provider nach „Stopping positioning"/Idle beenden statt stop/start im Prozess.
- Zeitstempel im Provider-Pfad 1 h voraus (`age = -3608 s`, HAL-`mktime` mit Session-TZ; `test_gps` als root
  ohne TZ korrekt) — nur am Session-Anfang, folgenlos; Verbesserung: Provider nimmt die Systemuhr.
- Verbesserung für die Höhe: Geoid-Trennung im Provider aus GGA abziehen (überall korrekt) statt konstante 47,8 m.

## 🧭 12.12.2026 — Höhe: Hypothese „Intervallwechsel setzt Höhenberechnung zurück" widerlegt (Journal 11.12.)

### Nutzerfragen
- „SAT x/y": x = *in use* (HAL `used_in_fix_mask`, unzuverlässig), y = *in view*. **Korrektur zur bisherigen
  Deutung:** *in view* ist auf der Pike nur die Zahl der Satelliten in den GSV-Sätzen (Almanach-Positionen des
  aktuellen Himmels) — auch ohne jedes Signal. `test_gps` am Schreibtisch: 13 GPS + 8 GLONASS gelistet
  (Elevation/Azimut), SNR in allen 7813 sv-status-Callbacks 0,000, GSA-Modus 1, GGA quality 0. Die Zahl sagt
  nichts über Empfang (drinnen „SAT 0/13" ist normal).
- Hypothese (Nutzer): jedes `set_position_mode` (1 s ↔ 10 s) lässt den Chip die Höhe von vorne berechnen →
  deshalb nie eine Höhe, auch nach 15 Minuten nicht.

### Befund aus dem Journal vom 11.12. (1.4.3-r4)
- **16:43:19–16:58:19 (die „knapp 15 Minuten"):** GPS an 16:43:29, erster Fix 16:44:10 (40 s), ab 16:45:41
  durchgehend 2 m Genauigkeit, 13 in view. **Nur ein Intervallwechsel:** 16:54:14 → 10 s (30 s nach Display-aus
  16:53:44), 16:56:04 → 1 s. Also **10 min 45 s ohne jeden `set_position_mode`** bei 1 Hz — und kein Fix mit Höhe.
  Ganzer Tag: 210 Positionszeilen, 0× `alt = `, 0× `first fix with altitude`.
- Der Wechsel selbst ohne Neustart-Evidenz: kein `fix lost`, Sat-Liste lief weiter (13 in view), nach dem
  Rückschalten auf 1 s sofort wieder 2 m (Log 16:56:11).
- **15:46–16:18 (32 min):** Fixes 15:46:52–15:49:02 (2 m, Startpunkt), `fix lost` 15:49:18, danach bis zum Ende
  **keine Position mehr (29 min)** — bei 8 Intervallwechseln; der Verlust trat 2,5 min vor dem ersten Wechsel ein.
  Offen: War der Nutzer draußen? (dann Re-Acquisition-Problem, unabhängig von der Höhe.)
- Alle Fixes des Tages lagen am Startpunkt 50,8741/8,0402 (13:34, 14:34, 15:19, 15:46) bzw. auf der Wanderung
  16:43–16:58; zu Hause (50,8723/8,0330) nie ein Fix.
- Fazit: Die Hypothese erklärt die fehlende Höhe nicht. Kette: HAL `gps.pike.so` (Strings `nmea_reader_parse/
  update_latlong/update_sv_status`, vom AOSP-Referenz-HAL abgeleitet) setzt `GPS_LOCATION_HAS_ALTITUDE` nie;
  der Provider reicht die Höhe nur mit diesem Flag durch (`hallocationbackend.cpp:60`). `SetOptions` ruft
  `gnssSetPositionMode` direkt (kein stop/start, kein delete aiding data).

### NMEA-Test mit `test_gps` (neu vorbereitet)
- `/usr/bin/test_gps` (als root, ohne Argumente = Standalone, `-c` = Kaltstart) gibt pro Callback `flags`,
  lat/lon/accuracy, sv-status (PRN/Elevation/Azimut/SNR) und den **Roh-NMEA** aus: `$GNGGA` (2 Hz, quality +
  Höhe), `$GNRMC`, `$GNVTG`, `$GPGSA`/`$GLGSA` (Modus 1/2/3), `$GPGSV`/`$GLGSV`, `$GNACCURACY` (ohne Fix
  531→169). Damit direkt entscheidbar: GSA-Modus 3 + GGA-Höhe, aber `flags` ohne Bit 0x2 ⇒ HAL-Flag-Problem
  (Workaround: Höhe im Provider aus GGA lesen); GSA-Modus 2 ⇒ der Motor hat keinen 3D-Fix.
- 09:02:45–09:12:45 Aufzeichnung am Schreibtisch (`adb shell /usr/bin/test_gps > /tmp/nmea_test.txt`): kein
  Signal, kein Fix — dort kein Himmelsblick; Test muss am Fenster/draußen wiederholt werden.
- Fallstrick: `adb logcat` (Host-Kommando) meldet „logcat: not found" → `adb shell /system/bin/logcat -v time`.
  Puffer 64 KB, mnld-Zeilen werden von chatty gekürzt („expire N lines"). mnl.prop: weder `/data/misc/gps/` noch
  `/sbin/gps/`, `persist.radio.mnl.prop` unset ⇒ mnld mit Built-in-Defaults.

### Zweite Runde (09:10–09:52): Draußen-Test der App ohne Höhe, WearOS-Pike MIT Höhe → HAL analysiert
- **App-Sitzung 09:10:35–09:24:13 (r4, „Testtour-Estia.gpx"):** erster Fix 09:12:11 (83 s; die App startete, während
  noch `test_gps` lief → zwei HAL-Clients, mnld-Neustart 09:11:49), Fixes 09:12:11–09:19:57 mit 1–3 m, 13 in view,
  **durchgehend „no altitude"**; `fix lost` 09:20:11, danach drinnen keine Position. Display laut Journal *nicht*
  dauerhaft an (aus 09:12:01, 09:19:28 …; GPS 10 s von 09:12:31 bis 09:19:17). Erste Fixes nach Motorstart tragen
  einen Zeitstempel 1 h voraus (`age = -3608 s`, HAL-Zeitstempel) → werden verworfen, harmlos.
- **Nutzer-Paralleltest:** zweite Pike unter WearOS: nach 2–5 min grob passende Höhe → Hardware kann Höhe.
- **HAL-Analyse (`/system/lib/hw/gps.pike.so`, Disassembly mit `build/tmp/sysroots-components/x86_64/llvm-native/
  usr/bin/llvm-objdump --triple=thumbv7-linux-gnueabi`, lokale Symbole aus `.gnu_debugdata`, mit Python aus dem
  ELF extrahieren; kein ARM-objdump im SDK):**
  - Dispatcher matcht `Adresse+2` gegen `GGA`/`RMC`/`ACCURACY` (8 Zeichen, beliebiger Talker) und die volle Adresse
    gegen `GPGSA`/`GPGSV` → **GLGSA/GLGSV werden ignoriert** (nur GPS zählt für Fix-Typ und sv-Status).
  - GGA-Handler (0x437c): `update_time`, `update_latlong` (0x66c8: nur `flags |= 1`, N/S-, E/W-Vorzeichen,
    ddmm-Umrechnung), dann **`flags |= 2` (HAS_ALTITUDE)** und `altitude = Token 9 [+ Geoid Trennung Token 11]`;
    leeres Token 9 → kein Bit. Callback-Auslösung (Tail 0x48d2 nach jedem Satz): GPGSA-Typ ∈ {2,3} && flags ≠ 0.
  - Genauigkeit kommt aus `$GNACCURACY` (nur bei GSA-Typ 2/3), Speed/Bearing aus RMC, `used_in_fix_mask` aus den
    GSA-IDs. Epochen-Reihenfolge: GGA → GPGSA → GLGSA → GSV×n → RMC → VTG → ACCURACY (2 Hz).
- **Referenz 08.12. 16:28:54 (Provider r7, Debug an, Journal):** `$GNGGA,…,E,1,5,1.59,316.1,M,47.8,M,,` +
  `$GPGSA,A,3,29,11,18,28,…` → `Set location … 363.9` = 316.1 + 47.8. **Die Höhe kam am 08.12. mit dem allerersten
  Fix (nicht nach Minuten), 22/22 Callbacks mit Wert, 0× nan.** Kette HAL→Provider→geoclue→Qt war intakt.
  „HAL setzt HAS_ALTITUDE nie" (11.12.) war ein Fehlschluss aus App-Sicht — korrigiert.
- **Schlussfolgerung:** Am 11./12.12. trug das GGA im Fix offenbar keine Höhe (vermutlich 2D-Fix, GSA-Modus 2) —
  Ursache unklar (Signal-/Ephemeris-Lage, Motor-Zustand `mtkgps.dat`/`BEE.BIN`/`ARC.BIN`, die am 08.12. noch nicht
  existierten). Beweis nur mit NMEA im Fix. **Achtung:** Die Höhe ist ellipsoidisch (MSL + 47,8 m Geoid) → für die
  Anzeige muss die App die Geoid-Trennung abziehen (WearOS zeigt MSL).
- No-Fix-GGA trägt trotzdem eine angenommene Höhe (306.7 / 244.4 / 102.2 / 309.1).
- `test_gps`-Aufzeichnung 2: 09:37:35–09:52:35 (`/tmp/nmea_test2.txt`, logcat `/tmp/logcat_live2.txt`); dafür App
  per `kill` beendet, Resume-Flag entfernt, Provider per `systemctl --user stop geoclue-providers-hybris.service`
  (als ceres) gestoppt; Keeper 10624 exitet beim nächsten Display-an ohne Relaunch.
- **Nutzer-Info:** Sitzungen ohne Signal am Schreibtisch (11.12. 04:53–07:53 und 15:46–16:18 usw.)
  waren Akku-Laufzeittests; drinnen am Schreibtisch gibt es *grundsätzlich kein Signal*; das USB-Kabel ist zu kurz
  für einen Live-Mitschnitt draußen → **Draußen-Tests immer ungekabelt, Aufzeichnung muss auf der Uhr laufen.**
- **Fehlschlag 09:37–09:52:** Die per adb gestreamte `test_gps`-Aufzeichnung endete beim Abziehen des Kabels
  (09:40:00, `exit=0`); die Draußen-Phase (~09:40–09:52, ohne App, Display an) ist **nicht erfasst** — logcat
  enthält dazu nichts (mnld wird von logd/chatty gedrosselt). Indirekter Beleg: `mtkgps.dat` 09:42,
  `BEE.BIN`/`ARC.BIN` 09:46 geschrieben (Motor lief, Ephemerisen gespeichert).
- **Neu: Aufzeichnung auf der Uhr** — `systemd-run --unit=gps-nmea --property=RuntimeMaxSec=2400 /bin/sh -c
  'exec /usr/bin/test_gps > /run/nmea.log 2>&1'` (System-Unit als root, `/run` = tmpfs 253 MB, ~4 KB/s, kein
  Flash-Verschleiß). Start 09:54:42, Ende spätestens 10:34:42; überlebt adb-Trennung (mit `adb reconnect`
  getestet). Stop: `systemctl stop gps-nmea.service`; Auswertung: `/run/nmea.log` (CR beachten). Nicht per adb
  streamen, wenn das Kabel gezogen wird.
- **Pitfall `adb.exe reconnect`:** danach bleibt das Gerät weg („no devices/emulators found") → `adb.exe kill-server`
  + `adb.exe start-server`, dann ist es nach ~10 s wieder da.
- Nebenbefund: `mtk-gps-epo.service` steht auf „activating auto-restart" (kein Netz → Download schlägt fehl;
  RestartUSec=30 min, harmlos).
- **Draußen-Aufzeichnung 09:57:45–10:04:45 auf der Uhr (`/run/nmea.log`, lokal `/tmp/nmea3.log`) — der Beweis:**
  erster Fix 08:57:45.5 UTC, **6 min 35 s GGA quality 1 + GPGSA-Modus 3** (4–9 Satelliten, PDOP 1,41/HDOP 1,12/
  VDOP 0,86, SNR max 44), GGA-Höhe (MSL) 299,8→314,7 m; **alle 824 Location-Callbacks `flags = 31`**
  (LAT_LONG|ALTITUDE|SPEED|BEARING|ACCURACY), accuracy 6,1→0,7 m; danach (zurück drinnen) quality 6 (DR) im
  Wechsel mit 1/2/3, ab 09:04:48 kein Fix. `test_gps`: NMEA 2 Hz, ein Callback pro Epoche (nach GPGSA).
  → **Motor und HAL liefern die Höhe draußen in Sekunden; die Hypothese „2D-Fix draußen" war falsch.** Die Höhe
  fehlt nur im App-Pfad.
- Kette geprüft (Quellcode): Provider `emitLocationChanged` setzt `AltitudePresent` gdw. Höhe nicht NaN; geoclue
  `master-provider.c`/`client.c` reichen `fields` unverändert weiter (nur Rate-Limit `min_time`); Qt-Plugin
  `updatePosition`: `if (fields & Altitude) setAltitude`. Nirgends wird Höhe bewusst verworfen → im App-Pfad
  müssen die HAL-Callbacks selbst ohne Bit 2 angekommen sein. Verdacht: Die App fordert seit 1.2.0
  `updateInterval: 1000` (am 08.12. lief der Provider mit Standard-Intervall → 2 Hz, Höhe da); das
  Callback-Gate des HAL (Alarm `MNL_AT_SET_ALARM`, `enable`-Byte, Tail 0x48d2) könnte dann Callbacks aus
  RMC+ACCURACY liefern (flags 0x1D = lat/lon+speed+bearing+accuracy, ohne Höhe). Unbewiesen.
- **Instrumentierung für den nächsten App-Spaziergang (12.12. 10:11):** Drop-in
  `~/.config/systemd/user/geoclue-providers-hybris.service.d/10-gpxhike-debug.conf` (`Environment=
  GEOCLUE_HYBRIS_DEBUG=1` → NMEA + „Set location … <Höhe>" im Journal, ~5 KB/s nur während GPS) und
  `~/.config/QtProject.conf` (`[Rules] qt.positioning.geoclue.debug=true` → „position changed with fields N" +
  QGeoPositionInfo-Dump im App-Journal). **Danach beides wieder entfernen** (Drop-in + QtProject.conf löschen,
  `systemctl --user daemon-reload`). Auswertung: fields ohne Bit 4 (Altitude) bzw. „Set location … nan" ⇒
  HAL-Callback im App-Pfad; fields mit Bit 4 ⇒ Verlust in der App.
- **App-Spaziergang 10:17:57–10:24:17 („meine-wanderung.gpx") mit Instrumentierung:** Provider (Debug an)
  `Set location … 299.8 / 334.5 / … / 335.7 … 356.4` — **194/194 mit Höhe, 2 Hz**; gleichzeitig die App
  `position … accuracy = 1–8 m  no altitude`. → **Die Höhe erreicht den Provider, geht zwischen Provider und
  App verloren.** (Vermutung „HAL-Callback ohne Bit 2 im App-Pfad" damit widerlegt.) Erste Fixes nach Start
  wieder `age = -3608 s` (Provider-Pfad: HAL-Zeitstempel 1 h voraus, nur am Session-Anfang).
- Qt-Log blieb aus: `~/.config/QtProject.conf` mit `[Rules]` wird von Qt 6 **nicht** gelesen → richtig ist
  `~/.config/QtProject/qtlogging.ini` (seit 10:28 angelegt). Prüfen beim nächsten Start: `qt.positioning.geoclue:
  position changed with fields N`.
- Master-Clients der App: `/org/freedesktop/Geoclue/Master/client99|client100` (Position + Satellite). Ohne Fix:
  `GetPosition` → „master client has no usable Position providers" (Master gibt den Provider ohne Fix frei);
  Provider-Objektpfad ist nicht `/org/freedesktop/Geoclue/Position` (noch nicht gefunden).
- Quellcode-Kette erneut geprüft: Provider-Enum `AltitudePresent = 0x04`, Plugin `Altitude = 1 << 2`,
  geoclue `GEOCLUE_POSITION_FIELDS_ALTITUDE = 1 << 2`; Master `client.c::position_changed` reicht `fields` 1:1 an
  `gc_iface_position_emit_position_changed`; keine Maskierung im ganzen geoclue-Baum. Statisch keine Erklärung.
- **Laufzeit-Mitschnitt (12.12. 10:29):** User-Unit `gpx-dbusmon.service` (transient, RuntimeMaxSec=2 h, Skript
  `/run/user/1000/gpx-dbusmon.sh`) → `dbus-monitor --session "type='signal',interface='org.freedesktop.
  Geoclue.Position'"` → `/run/user/1000/dbusmon.log` (erfasst Provider-Signale **und** Master-Client-Signale,
  `fields`/`altitude` vergleichbar). App dazu per `kill` beendet → Keeper „will relaunch on wake" (Resume-Flag
  bleibt). Heredoc über `adb shell` mit `#!/bin/sh`: WSL-bash-History-Expansion schluckt die Shebang-Zeile
  (harmlos, Skript läuft per `/bin/sh <file>`).
- Aufräumen nach dem Test: Drop-in `10-gpxhike-debug.conf` entfernen + `systemctl --user daemon-reload`;
  `~/.config/QtProject/qtlogging.ini` löschen; `systemctl --user stop gpx-dbusmon.service`.
- **Dritter Spaziergang 10:32–10:40: DATENLOS — das GNSS startete gar nicht.** Ablauf: App-Kill 10:29:41 →
  Master „Impolite app disconnected" ×2 → Provider 10:30:11 „no watched services, starting idle timer" +
  „Stopping positioning" → Keeper-Relaunch 10:32:32 (App resumpt, `startNavigation` 10:32:33) → **Master 10:32:58
  „Error setting provider options: Did not receive a reply" (25-s-Timeout): der Provider reagierte nicht** →
  kein „Starting positioning", keine Position, dbus-monitor ohne ein einziges PositionChanged; Nutzer sah
  „SAT 0/0". 10:33:07 zweite App-Instanz (Launcher) verdrängte die Keeper-Instanz (Pitfall 29): `started,
  resumeFlag = false`, Play 10:33:21 → client103/104 → sofort „cleaning up position source" +
  `PositionSource error = 4`. Später Ping auf den Provider wieder ok (Hänger vorüber). → **Befund: Der
  GNSS-Neustart im laufenden Provider-Prozess kann hängen** (App-Kill, Relaunch 2,5 min später); ein frischer
  Provider-Prozess (10:18, nach `systemctl --user stop`) startete sauber. Passt zu älteren Bildern
  („PositionSource error = 0", „SAT 0/0 friert ein"). Qt-Log via `qtlogging.ini` greift jetzt („requested to set
  methods …", „creating master interface", „Geoclue client path …").
- Zustand 10:43: Provider gestoppt (inactive; Environment=GEOCLUE_HYBRIS_DEBUG=1), App beendet, Keeper 12906
  „will relaunch on wake" (Resume-Flag da), `gpx-dbusmon.service` aktiv bis 12:29 (`/run/user/1000/dbusmon.log`
  bisher nur NameAcquired). Drop-in war world-writable (systemd-Warnung) → chmod 644/755.
- **Protokoll für den nächsten Versuch:** *mit Kabel* wecken → im Journal „Starting positioning" + „Set location
  …" (der Motor meldet beim Start seine gespeicherte Position) bzw. auf dem Display SAT zweite Zahl > 0 prüfen →
  erst dann abziehen und raus. App nicht manuell starten (Keeper-Relaunch), sonst Doppelinstanz.
- Reparatur-Ideen: (a) Provider nach „Stopping positioning"/Idle **beenden** (Prozess-Exit statt stop/start im
  laufenden Prozess; die D-Bus-Aktivierung startet ihn frisch), (b) App-seitig nach Fehlstart den Provider
  neu starten lassen.

### Offen
- [x] NMEA im Fix-Zustand → 3D-Fix in Sekunden, alle Callbacks `flags = 31` (erledigt).
- [ ] Nutzer fragen: draußen während 15:49–16:18 am 11.12.?
- [x] README: Bedeutung „in view" korrigiert (GSV-Liste, kein Signalbezug).
- [x] Höhe anzeigen als MSL — 1.4.4 (Ursache war `coordinate.altitudeValid`).
- [ ] **Praxistest 1.4.4 (Nutzer):** App selbst starten, draußen Höhe prüfen (Journal `first fix with altitude`).
- [ ] Provider: nach Idle beenden (statt stop/start im Prozess); Zeitstempel aus der Systemuhr; Geoid-Trennung
      aus GGA abziehen.
- [ ] GNSS-Neustart-Hänger im laufenden Provider-Prozess (10:32–10:40) beobachten.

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
| Fertiges IPK | `~/asteroidos/asteroid-build/build/tmp/deploy/ipk/armv7vehf-neon/asteroid-gpxhike_<PV>-r<n>_armv7vehf-neon.ipk` (aktuell 1.6.0-r1); offizielle IPKs im Haupt-Dist `~/asteroidos/gpxhike-dist/`, Versuchsstände 1.4.12–1.4.16 archiviert in `…/experimental/` (+ Windows) |
| GPS-Runtime-IPKs | `~/asteroidos/gpxhike-dist/` — kuratierte Installationsmenge (10 IPKs + install.sh + verify.sh; App dort 1.6.0, `qtpositioning-geoclue` r2 gepatcht) |
| Launcher-Patch (Keep-alive) | Uhr: `asteroid-launcher` r2 (beide Uhren); Vorlage: Repo `yocto/appends/asteroid-launcher/` = `~/asteroidos/asteroid-build/build/workspace/appends/asteroid-launcher/` |
| Build-Logs | `/tmp/gpxhike-build*.log` (flüchtig) |
| Logik-Tests | `tests/gpxtest.qml` (233 Checks, headless via SDK-`qml`, siehe README) |
| UI-Smoke-Test | `tests/host/run.sh` (echtes QML gegen Stub-Module, 174 Checks, ~75 s) |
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
      **Stand 1.4.12 (13.12.): Keeper entfernt — Keep-alive läuft nur noch über den Launcher-Patch
      (Nutzer: beste Methode; mit echtem Knopfdruck „bleibt zuverlässig oben“, das CSD-Problem trat nur
      beim D-Bus-Weck auf). Beweiszeile im Journal: `back from display-off with the track loaded - app
      stayed resident`. Am Handgelenk mit 1.4.13 zu bestätigen.**
- [x] **1.4.2-r3 auf Uhr 1 installiert** (11.12.; Keeper kein Boot-Dienst mehr, beide Enable-Symlinks weg,
      Gerätetest-Pfade im Journal bestätigt — siehe Abschnitt 1.4.2 oben).
- **Uhr 2:** ~~GPS-Rechte-Unit + EPO ebenfalls aufspielen~~ **erledigt 12.12.** (Provider r9-Postinst + frische
      EPO.DAT; App 1.4.11-r1, Launcher unpatched, siehe „1.4.11 auf Uhr 2 installiert").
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
- [x] Kompassrotation der Karte → **1.4.13 (13.12., Experiment): course-up aus den GPS-Positionen**
      (`heading.js`), Urteil des Nutzers am Handgelenk offen. Genauigkeitsanzeige → 1.4.9. Offen: Aufzeichnung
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
> **Hinweis 13.12. (1.4.12):** Die Keeper-Fallstricke 12, 13 (Resume-Flag-Teil), 21 (Keeper-Relaunch-Teil), 23 und 26 gelten nur für ≤ 1.4.11 — seit 1.4.12 gibt es keinen Keeper, kein Resume-Flag und keine Keeper-Unit mehr; Keep-alive = Launcher-Patch allein.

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
    **13.12.: die Wurzel war der Moduswechsel des Plugins (Broadcast → provider-spezifisch nach dem
    ersten Fix; ein Neustart im spezifischen Modus verstummt nach ~1 s) — mit `qtpositioning-geoclue`
    r1 (Patch, immer Broadcast) ist Stop/Start unkritisch; Pitfall damit nur noch für r0. r2 trennt die
    Subscription zudem sofort bei Stop (r1: bis 30 s Nachlauf-Signale).**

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
33. **App-Journal (Booster-Instanz):** `journalctl --user … | grep gpxhike` zeigt die Zeilen der App **nicht** (nur mce & Co.) — ohne `--user`, mit `_PID=<pid>` sind sie da (`asteroid-gpxhike[<pid>]: qml: gpxhike: …`), ebenso `systemctl --user status gpxhike-check -l`. Die PID steht in `ps` (`/usr/lib/asteroid-gpxhike.so`), die Unit nennt nur den invoker. BusyBox: `head -n N`.
34. **JS-Funktionsdeklarationen im selben Scope werden gehoistet:** ein neuer Test-Helper `near()` in `gpxtest.qml` überschrieb den bestehenden `near()` der Clip-Tests (9 FAIL, ohne Zusammenhang mit der Änderung) → Helper eindeutig benennen (`hdNear`).
35. **QML: NaN auf eine NaN-Property zuweisen feuert das Changed-Signal** (NaN !== NaN): 1.4.13 loggte mit jedem Fix (329 Zeilen in 4 min). Bei `property real x: NaN` mit Handler/Log vorher NaN-bewusst vergleichen (heading.js `differs`). Auch der Initialwert-Write 0 → NaN beim Laden feuert einmal.
36. **BorderGestureArea emittiert gestureFinished pro released** (MouseArea; mehrere Touch-Kontakte an der Kante → 13.12. layers = 2/3/4 in 150 ms): ein push() über einen Rand-Wisch gegen eine Layer-Anzahl absichern, sonst stapeln sich Seiten.
37. **Cross-Compile eines Testprogramms für die Uhr:** mit dem SDK (`. /usr/local/oecore-x86_64/environment-setup-armv7vehf-neon-oe-linux-gnueabi`, `$CXX`) gegen das **Target-Sysroot des SDK** (`/usr/local/oecore-x86_64/sysroots/armv7vehf-neon-oe-linux-gnueabi`): Include-Pfade je Qt-Modul `-I$SDKT/usr/include/QtCore -I…/QtPositioning -I…/QtDBus`, Libs `-lQt6Positioning -lQt6Core -lQt6DBus`. **Nicht** `--sysroot=<recipe-sysroot der App>`: dort gibt es die libstdc++-Header (15.3.0) und `crtbegin.o` an anderen Pfaden als der SDK-gcc (15.2) erwartet → `type_traits`/`crtbegin.o` nicht gefunden. Start auf der Uhr per `systemd-run --user --unit=… --collect /bin/sh -c "prog > /tmp/x.log 2>&1"` (Ausgabe danach lesen; adb-Timeout größer als die Laufzeit wählen — ein abgebrochenes `adb shell` stoppt die Unit nicht).
38. **`sed -i "${N}a …"` mit leerem `$N`** (grep-Muster nicht getroffen, z. B. Tippo `aster-launcher` statt `asteroid-launcher`) fügt nach **jeder** Zeile ein → Datei zerstört (13.12. `yocto/README.md`, per `git checkout` gerettet). Vor solchen Einfügungen `[ -n "$N" ] || exit 1`, oder den Editor mit exaktem Text nehmen und beim „text not found" die Zeile mit `cat -A` vergleichen.

### Pitfalls (1.6.0)
39. **Draft-Meldung nur bei Zustandsübergang ist zu wenig:** `onDirtyChanged: if (dirty) edited(…)` meldet
    nur den ersten geänderten Stand; jede weitere Änderung (dirty bleibt true) ging verloren → „Speichern"
    hätte den ersten Snapshot geschrieben. Meldung je Feld (`onXxxChanged: touch()`), und darin den
    Vergleich **direkt** rechnen (`Prefs.differs(saved, current())`) — das `dirty`-Binding ist beim Lauf des
    Handlers evtl. noch nicht neu bewertet.
40. **Property-Initialwerte feuern Änderungs-Handler schon beim Objektbau:** `onUnitChanged: touch()` lief,
    während die Seite erstellt wurde (alle Properties auf Default), noch vor `Component.onCompleted`
    → der Default-Werte-Satz wurde als Draft gemeldet und von der App zurückgeschrieben, die Seite lud
    ihn statt des eigentlichen Drafts (Wieder-Öffnen zeigte Defaults). `ready`-Flag setzen erst nach dem
    Initialisieren in `Component.onCompleted`.
41. **`enabled: false` auf einem Eltern-Item** (Column) ändert die `enabled`-Property der Kinder **nicht**
    (nur die Wirkung): Tests auf `child.enabled === false` schlagen fehl → `enabled` direkt an die Zeile
    setzen (und Opacity am Block). ListRow-Stubs: Label mit `rowMargin` wie echt verankern, sonst scheitert
    der Geometrie-Check (Label x=0 statt 36).
42. **LayerStack poppt beim Zurück-Wisch selbst** (`swipeAnimation` → `pop(currentLayer)`): eine Seite kann
    das nicht abfangen; „Sind Sie sicher?"-Nachfragen beim Verlassen gehören auf App-Ebene (Seite merkt sich
    nur den Draft; die App reagiert auf das Verschwinden der Seite in `onCurrentLayerChanged`).
43. Build-Log auf Warnungen prüfen: `grep -i warning log.do_compile` matcht die `-Wformat…`-Compiler-Flags
    der Kommandozeilen → `grep -c 'warning:'`.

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