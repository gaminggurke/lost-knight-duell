# Plan: Zwei Bogenschützinnen für Lost Knight Duell

Stand: 29.12.2026 spät abends. **Der Nutzer hat den Plan freigegeben** („das passt so, lege jetzt mit dem großen Projekt los“). Der Bau läuft, Arbeitsstand siehe Abschnitt 13. Diese Datei ist die Übergabe: nach einem Limit oder einer neuen Sitzung hier weitermachen.

## 1. Die beiden Figuren

| | **Frostschützin** (intern `frost`) | **Flammenschützin** (intern `flamme`) |
|---|---|---|
| Quelle (nur lesen, nie ändern) | `~/Downloads/Figur Bogen1/source/w2-01_sf.glb` | `~/Downloads/Figur Bogen2/source/w3-09_sf.glb` |
| Aussehen (laut Textur) | weiße Seide mit Gold-Wolken, hellblaue durchscheinende Seide, schwebende Seidenbänder, Goldschmuck im Haar mit roten Quasten, violette Augen | weißes Oberteil mit weiten Ärmeln und roten Kanten, schwarzes Mieder mit Gold-Kirschblüten, roter Faltenrock, schwarzes Haar, rote Augen |
| Eigene Farbe (Effekte, Orbs) | Eisblau | Feuerrot |
| X | Eispfeil (friert ein) | Feuerpfeil (brennt 10 s) |
| Fliegt mit | Seidenbändern und Ärmeln, Arme ausgebreitet | weiten Ärmeln und roten Bändern, Arme ausgebreitet |

- Beide Dateien: ein einziges Netz (522.133 bzw. 532.449 Punkte, ca. 1 Mio. Dreiecke), **kein Skelett, keine Animation**. Es sind Tripo-KI-Modelle wie Ritterin und Dämonin. Texturen: Color, NormalGL, ORM, je 2048².
- Um beide Figuren schweben viele lose Teile (Blütenblätter, Bänder). Diese werden entfernt und im Spiel als Teilcheneffekt ersetzt.
- Beide sind erwachsene Frauen. Proportionen bleiben erwachsen.
- Namen sind ein Vorschlag (Nutzer kann sie ändern).

## 2. Entwürfe (Bilder)
Nutzer-Entscheidung 29.12.: **Weg 3, keine Bilder vom Bilddienst.** Stattdessen macht der erste Bauschritt (basis) echte Bilder beider Modelle (vorn, seitlich, hinten), nur wenn der Nutzer gerade nicht spielt. Der Nutzer gibt sie frei. Erst danach geht es bei den Modellen mit Teilen, Skelett usw. weiter. Der Spielcode (Abschnitt 7) läuft unabhängig davon weiter.
Die alten Aufträge stehen noch in `bild_auftraege.json`, falls später doch Bilder gewünscht sind.
## 3. Steuerung

| Taste | Schwertkämpferinnen (bleibt) | Bogenschützinnen (neu) |
|---|---|---|
| Linksklick | Hieb, in der Luft Sturzhieb | halten = Bogen spannen, loslassen = Schuss (auch im Flug) |
| Rechtsklick | Schild | Zielen: Kamera über die rechte Schulter, engerer Blick, langsames Gehen. Kein Schild. |
| E | Vorstoß und Drehung | Dash weg, dreimal hintereinander |
| Q | Ult Pfeilregen | Ult Goldpfeil (zweiter Skin) |
| X | Power-up bzw. unsichtbar | Eispfeil bzw. Feuerpfeil |
| Leertaste | springen, fliegen mit Flügeln | springen, fliegen mit dem Gewand |
| F / Y | Adler holen / angreifen lassen | gleich |

Fadenkreuz: nur bei den Bogenschützinnen, in der Bildmitte. Der Pfeil fliegt von der Sehne genau zu dem Punkt, auf den die Bildmitte zeigt (`_kamera_ziel()` gibt es schon).

## 4. Fähigkeiten im Detail

### 4.1 Normale Pfeile (Linksklick)
- Spannen bis 0,6 s. Kurz geklickt = schwacher, langsamer Pfeil. Voll gespannt = stark und schnell. Dazwischen stufenlos.
- Nach jedem Schuss 0,25 s Nachlegen: ein neuer Pfeil entsteht aus Licht in ihrer Hand (kein Köcher nötig).
- Flug: voll 55 m/s, schwach 30 m/s, leichte Schwerkraft (Bogen erst auf große Entfernung sichtbar), nach 90 m weg.
- **Kopftreffer**: eigene Trefferkugel am Knochen `head`. Goldenes Trefferzeichen im Fadenkreuz und eigener Ton. Körpertreffer: weißes Trefferzeichen.
- Pfeile bleiben 8 s in Wänden und Boden stecken, 3 s an der Getroffenen (am Knochen).
- Jeder Treffer lädt X (wie die Hiebe bei den Schwertkämpferinnen).

### 4.2 E: Dash
- E drücken = Dash 1. Innerhalb von 3 s gehen noch Dash 2 und 3. Danach (oder nach den 3 s) lädt E wieder 25 s, genau wie bei den Schwertkämpferinnen.
- Richtung: die gedrückte Laufrichtung (WASD, zur Kamera), ohne Taste nach hinten. Weite 5,5 m in 0,2 s. Wände bremsen. In der Luft waagerecht, kostet keine Flugzeit.
- Während jedes Dashes 0,25 s unverwundbar (auch gegen Adler und E).
- Animation: tief über den Boden gleiten (zurück), Seitwärtsdreher (links/rechts), Gleitsprung (vor). Der dritte Dash nach hinten ist ein Salto rückwärts. Dabei durchscheinende Nachbilder in ihrer Farbe. Frostschützin: Frostglitzer und Schneeflocken. Flammenschützin: Glut und Kirschblütenblätter. Stoff und Haare wehen nach.
- HUD: drei Punkte im E-Feld.

### 4.3 Q: Goldpfeil (Ult, zweiter Skin)
Lädt sich wie bisher mit 5 Orbs der eigenen Farbe.
1. 0,0–0,5 s: Sie schwebt 0,6 m nach oben und hält den Bogen vor sich.
2. 0,5–1,1 s: Die Kleidung zerspringt (Frostschützin: blaue Seidenfetzen und Eiskristalle, Flammenschützin: rote Blütenblätter und Glut). Darunter der zweite Skin. Die schwebenden Bänder bleiben.
3. 1,1–2,6 s: Goldener Staub strömt aus ihrer Brust (von `brustL`/`brustR`) in den Pfeil. Die Aura des Pfeils wird immer größer und heller, der Ton schwillt an.
4. 2,6–5,0 s: Zielen. Das Fadenkreuz wird zu einem goldenen Ring, der auf die Gegnerin einrastet, wenn sie frei zu sehen ist (bis 60 m). Linksklick = Schuss. Ohne Klick geht der Pfeil bei 5,0 s von selbst los.
5. Danach 0,6 s Nachleuchten. Die Kleidung setzt sich aus Licht wieder zusammen, sie landet.

- Während der ganzen Ult ist sie angreifbar (kein Schutz, kein Block, kein Dash). Stirbt sie vorher, verfällt der Pfeil.
- Goldpfeil: 40 m/s, folgt der Gegnerin, kann **nicht geblockt** werden, 100 Schaden.
- Er geht **nicht durch Wände**. Ist die Gegnerin hinter einer Mauer oder einem Haus (auch fliegend dahinter), bleibt er dort stecken (goldene Funken, Risse). Er lenkt nur auf direktem Weg und fliegt nicht um Ecken.
- Unsichtbare Gegnerinnen (Dämonin X) kann der Ring nicht einrasten. Dann fliegt er geradeaus dorthin, wohin sie zielt.

### 4.4 X: Eispfeil und Feuerpfeil
- Laden: 200 Schaden mit Pfeilen (Kopftreffer zählen voll), keine Abklingzeit, wie bei den Schwertkämpferinnen.
- X drücken: Der nächste Pfeil auf dem Bogen wird zum Eis- bzw. Feuerpfeil (leuchtet). Schuss wie immer mit Linksklick. Geht er daneben, ist die Ladung verbraucht.
- Der Schild blockt beide von vorn (dann keine Wirkung, Ladung weg).
- Wirkt auf alle vier Figuren (auch Spiegelduell). Alle haben einen zweiten Skin (Ult-Körper).

**Eispfeil (Frostschützin), vom Nutzer so gewünscht:**
1. Treffer (20 Schaden): Blaues Eis wächst in etwa 0,6 s **von unten nach oben** über den Körper, dazu Knister- und Knackgeräusche. Wo das Eis ist, verschwindet die Kleidung: Unter dem durchscheinenden blauen Eis sieht man den zweiten Skin. Eiskristalle ragen aus der Eisschicht.
2. 3 s eingefroren: Bewegung und Animation stehen still. Sie kann nicht laufen, schlagen, blocken, fliegen oder E benutzen. Treffer gehen normal durch (Kopftreffer sind jetzt leicht). **Wer in der Luft ist, hängt eingefroren in der Luft.**
3. Das Eis zerspringt (Splitter, Glasklang). Flügel, Umhang bzw. Stoffbahnen zerspringen mit.
4. **Nachwachsen:** Die Kleidung wächst in etwa 4 s von unten nach oben wieder nach, mit leuchtender Naht in der Farbe der Getroffenen. Flügel bzw. Umhang kommen ganz zum Schluss. Bis dahin **kann sie nicht fliegen**. Wer in der Luft eingefroren war, fällt nach dem Zerspringen herunter, über dem Abgrund also in den Tod.
5. Die E-Rettung über dem Abgrund (Sturz-E der Schwertkämpferinnen) funktioniert dabei weiter, wenn E bereit ist.

**Feuerpfeil (Flammenschützin), vom Nutzer bestätigt:**
1. Einschlag 15 Schaden, danach 10 s brennen mit 8 Schaden pro Sekunde (zusammen 95). Ein neuer Feuerpfeil startet die 10 s neu.
2. Die Kleidung brennt von der Trefferstelle aus in etwa 2 s weg (glühende Ränder wie bei brennendem Papier, Asche und Glut). Darunter der zweite Skin, dazu Flammen auf dem Körper. Flügel, Umhang bzw. Stoffbahnen verbrennen mit.
3. Während sie brennt, **kann sie nicht fliegen**. Wer gerade fliegt, stürzt ab. Laufen, schlagen und blocken gehen normal.
4. Nach den 10 s wächst die Kleidung wie beim Eis in etwa 4 s von unten nach oben nach, Flügel zuletzt.
### 4.5 Orbs
- Farben: Ritterin Gold, Dämonin Violett, Frostschützin Eisblau, Flammenschützin Feuerrot. In jedem Duell gibt es nur die beiden Farben der zwei Kämpferinnen (je 4). Spielen beide dieselbe Figur, gibt es 8 Orbs dieser Farbe.
- Schwertkämpferinnen sammeln wie bisher durch Hindurchlaufen (fremde Farbe = 15 Schaden).
- Bogenschützinnen sammeln, indem sie einen Orb der eigenen Farbe **abschießen** (lädt Q wie sonst).
- Kommt eine Bogenschützin näher als 6 m, verblassen alle Orbs (nur auf ihrem Bildschirm) und sie kann sie nicht berühren, also auch keinen Schaden durch fremde Orbs. Geht sie zurück, tauchen sie wieder auf.
- Pfeile fliegen durch Orbs der fremden Farbe hindurch.

### 4.6 Fliegen
- Gleiche Regeln wie bisher: 10 s Flug, danach 10 s Pause, gleiche Geschwindigkeit.
- Wie die Dämonin mit ihrem Umhang (umhang.gd), nur mit Bändern und Ärmeln: Die Stoffbahnen hängen an Ober- und Unterarm. Im Flug breitet sie die Arme weit aus, die Stoffe spannen sich wie Flügel und schlagen mit. Beim Gleiten sind die Arme halb offen.
- Spannt sie im Flug, nimmt sie die Arme zum Bogen. Dann schwebt sie und sinkt langsam (0,5 m/s), der Stoff flattert. Nach dem Schuss breitet sie die Arme wieder aus.
- HUD: Das Flugfeld zeigt ein Band statt Flügeln.

### 4.7 Ausgleich gegen die Schwertkämpferinnen
- Der Schild blockt normale Pfeile, Eis- und Feuerpfeile von vorn. Den Goldpfeil nicht.
- Bogenschützinnen können nicht blocken. Dafür haben sie Abstand, Dash und Kopftreffer.
- Ein angreifender Adler kann mit einem Pfeil abgeschossen werden (ein Treffer reicht), oder man dasht weg.
- Finisher: Besiegt eine Schwertkämpferin eine Bogenschützin mit dem Schwert, läuft der normale Finisher (Kleidung wird aufgeschlitzt, darunter der zweite Skin). Ein Sieg durch Pfeile ist wie ein Sieg durch Fähigkeiten (kein Finisher).

## 5. Schadenswerte (erste Werte, nach dem Spielen anpassen)

| Was | Schaden |
|---|---|
| Pfeil voll gespannt, Körper / Kopf | 10 / 25 |
| Pfeil kurz geklickt, Körper / Kopf | 4 / 10 |
| Goldpfeil (Q) | 100, nicht blockbar |
| Eispfeil (X) | 20 + 3 s eingefroren |
| Feuerpfeil (X) | 15 + 10 s × 8 = 95 |
| zum Vergleich: Hieb / E / Ult der Schwertkämpferinnen | 8 / 50 / bis 100 |

Leben bleibt 1000. Schusstakt voll gespannt etwa 1 Pfeil pro 0,85 s: Körpertreffer etwa 12 Schaden pro Sekunde, Kopftreffer etwa 29. Eine Hiebfolge macht etwa 20 pro Sekunde, kann aber Pfeile blocken.

## 6. Aussehen, Animationen, Physik

### 6.1 Modell aufbereiten (je Figur, Blender, gleiche Kette wie die Dämonin)
basis → netz → teile → rig → bogen → anim → ult → rock/wippe → export
1. **basis**: laden, drehen (Blick −Y), Scheitel auf 1,75 m wie Ritterin und Dämonin, Füße auf z = 0, auf ca. 160 Tsd. Punkte reduzieren, lose schwebende Teile entfernen. Kontrollbilder vorn, Seite, hinten.
2. **teile**: Kopf, Haare (Strähnen als Ketten), Rumpf, Arme, Hände, Beine/Stiefel, Rock (Ketten), Stoffbahnen (Bänder/Ärmel als eigene Tücher wie UmhangL/R der Dämonin), Bogen. Löcher mit Haut oder Stoff schließen.
3. **rig**: dasselbe Skelett wie Ritterin und Dämonin, **gleiche Knochennamen** (hips, spine, chest, brustL/R, neck, head, clav, upperarm, forearm, hand, thigh, shin, foot, haarN_M, rockN_M, Stoffpunkte `wing<S><i>_<j>` wie bei der Dämonin). Neu: `bogen` (an der linken Hand), `sehne` (Mitte der Sehne), `pfeil` (rechte Hand). Kein Schild-Knochen nötig.
4. **anim**: siehe 6.3.
5. **ult**: zweiter Skin, siehe 6.4.
6. **rock/wippe**: siehe 6.5.
7. **export**: work/<figur>.glb → Spiel/modelle/frost.glb bzw. flamme.glb, gleiche Import-Einstellungen wie daemon.glb.

### 6.2 Bogen, Sehne, Pfeile
- Steckt der Bogen im Modell, wird er herausgelöst und gesäubert. Sonst baue ich ihn neu im Stil der Figur. Frostschützin: weiß-goldener Reflexbogen mit blauen Seidenquasten. Flammenschützin: hoher schwarzer Lackbogen mit Gold-Kirschblüten und roter Quaste.
- Neue Sehne: dünn, ihre Mitte folgt beim Spannen der rechten Hand. Die Wurfarme biegen sich leicht mit.
- Pfeile: normal (Frost weiß mit blauer Befiederung, Flamme schwarz mit roter), Goldpfeil, Eispfeil (Kristallspitze, Frostnebel), Feuerpfeil (brennend, Glutspur).

### 6.3 Animationen
Übernommen von der Ritterin (Beine und Rumpf gleich, Arme neu für den Bogen): idle, walk, run, air, hit, death, Landung, Opfer-Teil im Finisher.
Neu (Namen gelten für Blender und Spiel):
- `bogen_idle` – Bogen locker in der linken Hand
- `spannen_oben`, `spannen_mitte`, `spannen_unten` – Zielen, im Spiel nach Kamerablick gemischt
- `schuss` – Sehne schnellt vor, Arm federt zurück; `nachlegen` – Pfeil entsteht in der Hand
- `dash_zurueck`, `dash_links`, `dash_rechts`, `dash_vor`, `dash_salto`
- `fly` und `glide` mit ausgebreiteten Armen (Stoff über `wgr`/`flug` wie bei der Dämonin), `flug_spannen`
- `ult_bogen` – aufsteigen, Verwandlung (Arme öffnen, Kopf zurück), Staub ziehen (Bogen vor der Brust), halten, Schuss, Nachleuchten
- `x_spannen` – Eiskristalle bzw. Flamme wachsen am Pfeil
- Eingefroren (alle vier Figuren): die laufende Animation bleibt stehen, dazu die Eishülle. Keine eigene Animation nötig.
Prüfen mit Kontaktbogen (bogen.py) und kurzen Videos (video.sh), so wenig Läufe wie möglich.

### 6.4 Zweiter Skin
- Wie bei der Dämonin (daemon_ult.py): MakeHuman-Körper (CC0) an ihr Skelett angepasst, Hautfarbe aus ihrer Textur, Glanz-Shader und Hautschattierung (haut_schatten.py). Gleiche Detailstufe wie der Ult-Körper der Dämonin (stilisiert).
- **Nur für eindeutig erwachsen wirkende Figuren.** Wirkt eine Figur auf den Kontrollbildern jünger, wird kein zweiter Skin gebaut, sondern mit dem Nutzer eine andere Lösung abgesprochen.
- Sichtbar bleiben (UltRest): Kopf, Haare, Haarschmuck, Armreifen, Stiefel, Bogen und die schwebenden Bänder.
- Kommt bei Q (Ult) und als Opfer im Finisher (`huelle`, `ult_aus`, `koerper` in FIGUREN).

### 6.5 Wippen, Rock, Haare, Stoff
- Wipp-Physik: Brustknochen brustL/R (wie daemon_wippe.py), gleiche wippe.gd.
- Rock: Rockketten mit Federphysik, `rock_wind` (weht beim Sprinten gegen die Bewegung hoch), `ROCK_BAUSCH` (bauscht sich beim Fallen auf), Oberschenkel-Kapseln gegen Durchstechen.
- Haare als Ketten, Stoffbahnen über umhang.gd.

### 6.6 Effekte und Töne
- Effektfarbe je Figur: farbe.gd kann bisher nur Gold oder Violett. Neu: eine Farbe je Figur (Gold, Violett, Eisblau, Feuerrot), je Instanz (online zwei Figuren). Der Goldpfeil bleibt für beide golden.
- Töne nur aus echten Aufnahmen (CC0): Sehne spannen, Abschuss, Pfeilflug, Einschlag (Holz, Stein, Körper), Kopftreffer-Klang, Dash, Eis (Kristall, Glas), Feuer (Brennen, Zischen), Goldstaub. Feuer, Glas und Wusch-Klänge liegen schon in minigame/Quellen/ton/roh. Bogengeräusche suche ich in denselben freien Sammlungen.
- Eis: Knistern beim Wachsen von unten nach oben, Knacken, Zerspringen (Glasaufnahmen liegen schon in minigame/Quellen/ton/roh). Feuer: Entzünden, Brennen als Schleife, Zischen. Nachwachsen: leiser Schimmer.
- Stimme: dieselben Aufnahmen wie bisher, je Figur etwas anders gemischt.

## 7. Technik im Spiel (Dateien)
- spielerin.gd: FIGUREN `frost` und `flamme` mit `waffe: "bogen"`, `farbe`, `x: "eis"/"feuer"`, `koerper`, `huelle`, `ult_aus`, `rock_wind`, `bein_kapsel`. Eingaben je nach Waffe umleiten (Linksklick, Rechtsklick, E, Q, X). Dash hier.
- Neu: bogen.gd (Zielen, Spannen, Schuss, Sehne, Trefferzeichen), pfeil.gd (Flug, Kopf/Körper, Stecken, Orbs), bogen_ult.gd (Goldpfeil-Ablauf, nutzt die Verwandlung aus ult.gd), zustand.gd (Eis und Feuer auf der Getroffenen, für alle vier Figuren).
- zustand.gd im Einzelnen: Kleidung (`huelle`) bekommt eine Höhen-Schnittkante im Shader wie das Aufreißen in power.gd: unterhalb weg (Eis) bzw. Brandkante mit Rauschen ab der Trefferstelle (Feuer), beim Nachwachsen von unten nach oben zurück mit leuchtender Naht. Darunter der Ult-Körper (UltKoerper/UltRest). Eishülle = leicht aufgeblähte Kopie der sichtbaren Netze mit Eis-Shader (blau, durchscheinend, Fresnel, Risse) plus Eiskristalle (MultiMesh) auf der Oberfläche, wachsen mit derselben Kante. Flügel (Ritterin), Umhang (Dämonin) bzw. Stoffbahnen (Bogenschützinnen) aus, bis das Nachwachsen fertig ist; so lange ist Fliegen gesperrt. Eingefroren: Animation und Physik angehalten, in der Luft keine Schwerkraft. Online: Ereignisse eis/feuer mit Zeit und Trefferstelle.
- farbe.gd: Farbe je Figur statt nur violett.
- orbs.gd: Farben je Duell, Abschießen, Verblassen unter 6 m.
- hud.gd: Fadenkreuz, Trefferzeichen, E mit 3 Punkten, Q-Goldpfeil, X Eis/Feuer, Flugfeld Band.
- menue.gd und main.gd: Figurknopf mit 4 Figuren, Lobby mit 4 Figuren, im Training ein Knopf „Gegner: …“.
- sync.gd und netz.gd: neue Ereignisse (Schuss, Dash, Goldpfeil, X-Pfeil, Eis, Feuer), Netz-VERSION 4 (beide brauchen die neue Fassung).
- adler.gd: Bogenschützinnen können ihn holen, Pfeile schießen ihn ab.
- finisher.gd: mit Bogenschützinnen als Opfer prüfen.
- Trainingsgegner als Bogenschützin: hält 10–20 m Abstand, schießt mit etwas Streuung (selten Kopf), dasht weg, wenn man näher als 4 m kommt, fliegt mit, nutzt X und Q.

## 8. Bauablauf (erst nach „durchführen“)
**Phase 0:** Sicherung (Git-Tag und Ordnerkopie wie vor der zweiten Karte).

**Phase 1 (gleichzeitig):**
- Agent „Frostschützin“: Blender-Kette 6.1 für Bogen1, eigene Skripte `frost_*.py`, Arbeitsordner work/frost/.
- Agent „Flammenschützin“: dieselbe Kette für Bogen2, `flamme_*.py`, work/flamme/.
- Zuerst (schnell): Treffer-Laut-Commit 2a471d7 pushen und die neue Windows-Datei hochladen (auf GitHub liegt bei Windows noch der Stand von 17:31 mit dem alten Laut).
- Nach den Kontrollbildern aus basis warten beide Agenten auf die Freigabe des Nutzers (Abschnitt 2).
- Ich: Spielcode aus Abschnitt 7, zuerst mit einem Platzhalter (Ritterin mit einfachem Bogen), damit Schießen, Dash, Ult und X schon getestet werden können, bevor die Modelle fertig sind.

**Phase 2:** Modelle einsetzen, Animationen im Spiel feinstellen (Bogen in der Hand, Sehne, Stoff im Flug, Rock, Wippen), Ult-Verwandlung und Finisher mit beiden.

**Phase 3:** Kurze Tests (Abschnitt 9), Bilder und ein kurzes Video je Figur, Export Linux und Windows, Commit und Push, Upload (hochladen.sh).

**Phase 4 (am Ende, der Nutzer):** siehe Abschnitt 12.

Regeln beim Bau:
- Vor jedem GPU-Lauf prüfen, ob der Nutzer spielt (`pgrep -af "steam_app|LostKnight"`). Wenn ja, warten.
- **Immer nur ein GPU-Lauf gleichzeitig** (RTX 3050 Ti, 4 GB; ein paralleler Render hat einmal den Treiber aufgehängt): jeder Blender-Render und jeder gamescope-Test läuft über `flock /tmp/opencode/gpu.lock <befehl>`. Vorher `nvidia-smi` (fremder GPU-Prozess, z. B. ein offenes Blender des Nutzers: warten).
- RAM 16 GB: vor jedem Blender-Lauf `free -m`, mindestens 4 GB frei, sonst kurz warten.
- Figuren-Agenten ändern nichts in Spiel/ und machen keine Git-Änderungen. Sie liefern work/<figur>/<figur>.glb; einsetzen, committen und pushen macht die Hauptsitzung.
- Ist das Nutzungslimit erreicht: warten, danach dort weitermachen, wo der Stand in diesem Plan steht.
- Originale im Download-Ordner nicht ändern. Python mit `-I`, Pfade als Argumente.
- Tests kurz halten, nur das Neue prüfen.
- Ritterin, Dämonin, Karten und bisherige Fähigkeiten bleiben unverändert.

## 9. Tests (kurz, nur das Neue)
- test_bogen.gd (ohne Bild): Körper- und Kopfschaden, Spannstufen, Dash 3× mit 25 s Laden und Unverwundbarkeit, Goldpfeil trifft im Freien und steckt hinter einer Mauer, Eis stoppt 3 s und hält in der Luft, danach Fall ohne Flügel und Nachwachsen in 4 s, Feuer macht 95 in 10 s und sperrt das Fliegen, Orbs verblassen unter 6 m und lassen sich abschießen, Schild blockt Pfeile von vorn, Adler abschießen.
- Online: zwei Instanzen über 127.0.0.1 (online.sh): Schuss, Treffer, Dash, Ult, Eis, Feuer auf beiden Seiten gleich.
- Bilder/Video (GPU, nur wenn der Nutzer nicht spielt): Stand, Laufen, Sprint (Rock), Fallen, Spannen, Schuss, Dash, Flug, Ult-Ablauf, Eis, Feuer.

## 10. Risiken
- Die KI-Modelle haben lose Teile und verwachsene Stellen (Bogen in der Hand, Bänder am Körper). Das kostet Handarbeit. Wo es nicht sauber geht, baue ich das Teil neu (wie den Umhang der Dämonin).
- Steht eine Figur im Modell nicht gerade (z. B. schon in Schusshaltung), ist das Skelett aufwendiger.
- Leistung: Stoff, Rock und Haare von zwei Figuren gleichzeitig, dazu Pfeile. Wird gemessen, bei Bedarf weniger Rechenschritte.
- Online brauchen beide die neue Fassung (VERSION 4).
- Die Spieldateien werden größer (pro Figur etwa 30 MB).
- Die Schadenswerte sind erste Schätzungen.

## 11. Antworten des Nutzers (29.12. abends)
1. Bilder: Weg 3 (echte Bilder der Modelle im ersten Bauschritt, dann Freigabe).
2. Namen „Frostschützin“ und „Flammenschützin“: passen.
3. E: dreimal hintereinander, danach 25 s Laden: passt.
4. Eingefroren in der Luft: hängen bleiben. Dazu Eis von unten nach oben über dem zweiten Skin, danach Nachwachsen der Kleidung ohne Flügel (siehe 4.4).
5. Schadenswerte: passen.

6. Feuerpfeil wie in 4.4: bestätigt.
## 12. Am Ende vom Nutzer gebraucht
- Credits der beiden Modelle (wer hat sie gemacht, woher, welche Lizenz), wie bei Ritterin und Dämonin.
- Selbst spielen und sagen, was sich falsch anfühlt (Werte, Animationen).
- Der Freund braucht für Online die neue Fassung.
- Optional: genauere Details am zweiten Skin wären wieder ein Auftrag für DeepSeek, wie bei der Dämonin.

## 13. Arbeitsstand
- 29.12. spät abends: Sicherung: Git-Tag `backup-vor-bogen-2026-12-29`, Ordnerkopie `~/Downloads/lost-knight-duell-backup-vor-bogen` (btrfs-Reflink, kostet kaum Platz).
- Figuren-Agenten (Phase 1, Schritt basis + Kontrollbilder, danach Freigabe durch den Nutzer): siehe Sitzungs-IDs unten. Skripte Quellen/bau/frost_*.py bzw. flamme_*.py, Zwischenstände Quellen/bau/work/frost bzw. work/flamme, Kontrollbilder für den Nutzer in ~/Bilder/Lost-Knight-Duell Bogenschuetzinnen/.
- Hauptsitzung: Spielcode (Abschnitt 7) mit Platzhalter-Figuren.
- Agent Frostschützin: Sitzung ses_d3c142bb1ffew07358z0ZuIT0U. Agent Flammenschützin: Sitzung ses_d3c13db60ffepD8xQu7kWQ2P8A (Folgeaufträge an dieselbe Sitzung schicken).
- 30.12. früh: Schritt basis bei beiden fertig (Kontrollbilder frost_0_uebersicht.jpg, flamme_0_uebersicht.jpg). Beide wirken klar erwachsen, beide Netze sind ein Stück ohne lose Teile.
- **Frostschützin = Ganyu (Genshin Impact)**, laut Nutzer Sketchfab „Blue-Haired Qilin Archer“ (CC-BY, aus einem Bild erzeugt). CC-BY deckt nur das Netz, nicht die Figur. Nutzer-Entscheidung: **umbauen**, so dass sie keine Ganyu mehr ist (Hörner, Ahoge, Glocke, Blume, rote Quasten weg; Haare silberweiß, Augen eisblau; Gewand eisblau/silbern mit Eisblumen statt schwarz-gold mit Goldwolken; neuer eigener Bogen). Agent macht Schritt „umbau“, danach neue Kontrollbilder (frost_umbau_0_uebersicht.jpg) und erneute Freigabe.
- **Flammenschützin freigegeben**, fliegt **mit den weiten Ärmeln** (kein rotes Zusatztuch). Agent baut teile → rig → bogen → anim → ult → wippe/rock/haare → export (work/flamme/flamme.glb), dazu work/flamme/flamme_stoff.json für umhang.gd (Ärmel hängen an upperarm und forearm).
- Credits Frost (Sketchfab-API): {"name":"Blue-Haired Qilin Archer - Image to 3D","user":{"username":"jaraahmed","displayName":"Jara Ahmed","profileUrl":"https://sketchfab.com/jaraahmed"},"license":{"label":"CC Attribution","slug":"by"},"viewer":"https://sketchfab.com/3d-models/blue-haired-qilin-archer-image-to-3d-430f772cf58142b292ea13ade508b1ac"}
- 30.12. Stufe A (Kern) fertig und getestet, mit Platzhaltern (frost = ritterin.glb, flamme = daemon.glb; deren Schwert bleibt sichtbar, es gehört zur Hauptfläche):
  - Arme beim Spannen (bogen.gd vor_ik/nach_ik): Ankerpunkt rechts unter dem Kinn, Pfeillinie vom Anker zum Ziel, Bogenhand dort, wo der fast gestreckte linke Arm (Länge aus dem Skelett) die Linie erreicht. Nach der IK zeigen beide Fäuste in Schussrichtung. Gemessen: beide Fäuste 0 mm vom Soll, gerade/oben 30°/unten 20°.
  - blick.gd: beim Spannen drehen sich die Schultern 0,45 rad weiter seitlich, Hals und Kopf drehen zurück zum Ziel (gemessen 0–3° daneben).
  - Dash-Nachbilder: nur Skelett und sichtbare Körpernetze in der fertigen Haltung (nach_ik hält sie fest). Vorher kopierte jedes Nachbild das ganze Modell mit Partikeln und Lichtern; ein Figurwechsel währenddessen gab „material is null“.
  - Pfeile fliegen durch geschützte Gegnerinnen (Startschutz, Dash-Schutz, tot, Finisher) hindurch und bleiben nicht stecken.
  - Tests: Quellen/bau/test_bogen.gd (Schaden, Schild, X, Dash, Orbs, Übungsgegner), test_bogen_arme.gd (Hände), test_bogen_bild.gd + bogen_bild.sh (Bilder, GPU), test_laden.gd (alle Skripte laden).
- 30.12. Stufe B (Eis- und Feuerpfeil, Spiel/zustand.gd, für alle vier Figuren) fertig und getestet:
  - Eis: wächst in 0,6 s von unten nach oben, darunter verschwindet die Kleidung (zweiter Skin unter einer Eishülle mit Rissen, dazu Kristalle). 3 s eingefroren ab dem Treffer: Haltung und Animation stehen still (letzter Skelett-Modifier hält alle Knochen), in der Luft hängt sie fest. Dann zerspringt das Eis (Splitter) mit Flügeln bzw. Umhang, die Kleidung wächst in 4 s von unten mit leuchtender Naht in ihrer Farbe nach, Flügel bzw. Umhang zuletzt (0,45 s). Bis dahin kein Fliegen, aus der Luft fällt sie.
  - Feuer: 15 + 8 je Sekunde für 10 s (genau 10 Schläge = 95), ein neuer Feuerpfeil fängt die 10 s neu an. Die Kleidung brennt in 2 s von der Trefferstelle aus weg (verkohlte, glühende Ränder, Asche, Glut, Flammen an den Knochen), Flügel bzw. Umhang verbrennen mit. Fliegt sie, fällt sie; Laufen, Hiebe und Block gehen weiter. Danach Nachwachsen wie beim Eis.
  - Schild von vorn blockt beides. Eis sperrt Hiebe, E, Q, X, Bogen und Adler. Ult und Power-up (X der Ritterin) beenden Eis und Feuer (sie brauchen dieselben Netze). Tod im Eis: es zerspringt noch.
  - Online: Die Getroffene entscheidet und meldet „zustand“, die andere Seite zeigt nur die Bilder. Brandschaden zählt nur bei der Getroffenen (Leben kommt über sync.gd).
  - HUD: Flügelfeld blau (Eis) bzw. orange (Feuer) mit Strich, solange der Flug gesperrt ist.
  - Gefunden: Wurde eine Figur mitten im Eis entfernt (Menü, Figurwechsel), hingen eigene Materialien an Netzen, die gleich mit freigegeben wurden („material is null“ im Headless-Test). zustand.gd setzt jetzt beim Verlassen der Szene alles zurück.
  - Feuer war anfangs ein weißer Fleck (Licht saß im Körper, Flammen zu hell): Licht jetzt 0,7 m vor ihr, Flammen wie die des Adlers.
  - Vorwärmen: ein gemeinsames Shader-Objekt je Art für alle Figuren. Erster Eistreffer 30 ms (vorher 43 ms, ohne Vorwärmen 60 ms), Feuer ohne Ruckler.
  - Tests: Quellen/bau/test_zustand.gd (headless), test_zustand_bild.gd + zustand_bild.sh (Bilder, GPU), test_ruckler.gd mit den Aktionen eis,feuer, test_online.gd (Host Eis, Gast Feuer). Bilder: ~/Bilder/Lost-Knight-Duell Bogenschuetzinnen/spiel_stufeB_*.jpg.
- Als Nächstes: Stufe C (Goldpfeil-Q, bogen_ult.gd).
- 30.12. Stufe C (Goldpfeil auf Q, Spiel/bogen_ult.gd) fertig und getestet, noch mit den Platzhalter-Modellen:
  - Ablauf: 0–0,5 s sie schwebt 0,6 m hoch (Bogen vor sich), ab 0,15 s Risse in der Kleidung, bei 0,62 s zerspringt sie (Frostschützin: blaue Seidenfetzen und Eiskristalle, Flammenschützin: rote Blütenblätter und Glut), darunter der zweite Skin. 1,1–2,6 s goldener Staub aus beiden Brüsten (Knochen brustL/brustR) in den Pfeil, der Goldpfeil wird dabei gespannt, Aura und Licht wachsen. Ab 2,6 s zielen (Kamera über die Schulter): goldener Ring rastet auf die Gegnerin ein (bis 60 m, freie Sicht vom Bogen, nicht bei Unsichtbarkeit), Linksklick = Schuss, sonst von selbst bei 5,0 s. Danach 0,9 s: Nachleuchten, Kleidung wächst von unten mit leuchtender Naht in ihrer Farbe nach (Verwandlung aus ult.gd), sie landet.
  - Pfeil: 40 m/s, ohne Schwerkraft, lenkt 3,2 rad/s zur eingerasteten Gegnerin, nur bei freier Sicht (nicht um Ecken), nicht blockbar, 100 Schaden, lädt X nicht, sammelt keine Orbs. In Wand und Boden: goldene Funken, Risse, Licht. Wird die Gegnerin unsichtbar, fliegt er geradeaus weiter.
  - Sie ist die ganze Zeit angreifbar (kein Dash, kein Block). Stirbt sie vorher, verfällt der Pfeil und die Kleidung ist sofort wieder da. Eis und Feuer starten während der Ult nicht (wie bei der Ritterin).
  - Online: „q“ startet die Bilder, der Ablauf folgt ult_zeit aus dem Netz, „q_schuss“ bringt den Pfeil zum Ansehen (lenkt zur eigenen Figur, wenn er eingerastet war). Den Schaden entscheidet wie immer die Getroffene.
  - Übungsgegnerin (Bogen): nutzt Q bei freier Sicht auf 6–45 m und schießt 0,35–1,3 s nach Beginn des Zielens, wenn eingerastet.
  - HUD: Q-Feld mit einem großen Goldpfeil, beim Staub füllt sich ein goldener Kreis, beim Zielen vier Ringstücke, die einrasten und der Gegnerin folgen, außen die Restzeit bis zum Selbstschuss, kurz „Linksklick: Schuss“.
  - Gefunden: Das Aufleuchten bei Treffern legte sich auch über Effekt-Flächen an der Figur (hätte am Goldpfeil ein Viereck gezeigt). Jetzt nur noch Körper und was sie trägt.
  - Bekannt: Im Test ohne Grafikkarte meldet Godot „material is null“, wenn das Programm direkt nach einem Tod in einer Ult endet. Das passiert genauso bei der Ritterin und betrifft nur den Test-Renderer.
  - Ruckeln: Flammenschützin höchstens 32 ms (beim Zerspringen), sonst ruhig. Die Messung bei der Frostschützin war durch ein offenes Blender gestört.
  - Tests: Quellen/bau/test_goldpfeil.gd (headless; mit „-- puppe“ die Übungsgegnerin), test_goldpfeil_bild.gd + goldpfeil_bild.sh (Bilder, GPU), test_online_q.gd (bash Quellen/bau/online.sh test_online_q.gd), test_ruckler.gd mit „q“. Bilder: ~/Bilder/Lost-Knight-Duell Bogenschuetzinnen/spiel_stufeC_goldpfeil_*.jpg.
- 30.12. ~03:00: Agent Flammenschützin meldet die Kette als fertig: work/flamme/flamme.glb (46,5 MB) mit eigenem Bogen, Sehne, Pfeil, HandR/ZugR, Ärmeln (AermelR/L, flamme_stoff.json), 34 Animationen inkl. ult_bogen, Bericht work/flamme/BERICHT.md. Agent Frostschützin: letzter Lauf des Umbaus, danach Freigabe durch den Nutzer.
- Als Nächstes: Stufe D (Adler abschießbar, CC0-Töne für Bogen, Eis, Feuer, Dash, Vorwärmen mit allen vier Figuren) und Einbau von flamme.glb (Stufe E).
- 30.12. Stufe D, Teil 1 (Adler abschießbar, Spiel/adler.gd, pfeil.gd): Jeder echte Pfeil, der nicht von der Besitzerin kommt, trifft einen angreifenden Adler (Radius 0,55 m). Normale Pfeile verschwinden dabei, der Goldpfeil fliegt weiter. Der Adler stürzt trudelnd zu Boden und ist für die Runde weg. Online meldet die angegriffene Seite „ab“ (sync.adler_urteil). Die Übungsgegnerin bemerkt ihn in der Hälfte der Fälle und schießt mit Vorhalt (Streuung ±0,6 m, 0,25–0,4 s Spannen). Test: Quellen/bau/test_adler_pfeil.gd.
- 30.12. Stufe E, Flammenschützin mit echtem Modell (Spiel/modelle/flamme.glb, 46,5 MB, Texturen flamme_*.png, Import mit 120 fps):
  - Eigener Bogen: Die IK bleibt. Sehne und Pfeil des Modells sind aus, die Sehne läuft von den Kerben (aus dem Sehnen-Netz gemessen) zur Zugfaust. Der Knochen „bogen“ dreht sich beim Spannen in die Schussrichtung, die Wurfarme biegen sich (0,10/0,08 rad). Hält sie die Sehne, ist ZugR sichtbar, sonst HandR. Im Flug steht der Bogen senkrecht in der Hand (die Flug-Animationen hielten ihn quer über dem Kopf).
  - Ärmel als Flügel: umhang.gd hat einen Ärmel-Modus, die Daten stehen in Spiel/stoff_daten.gd (erzeugt mit Quellen/bau/stoff_daten.py aus work/<figur>/<figur>_stoff.json). In Ruhe hängen sie wie im Modell, im Flug unter dem ausgestreckten Arm nach unten und hinten.
  - Eigene Dash-Bewegungen (dash_zurueck, _links, _rechts, _vor, _salto) statt der gerechneten Drehung. Goldpfeil mit der schwebenden Haltung ult_bogen; bei frühem Klick schneidet sie in ult_schuss.
  - Zweiter Skin: Top, Hose und Knopf sind im Spiel aus (ult_aus). Der Agent entfernt sie ganz aus dem Ult-Körper und ergänzt Details wie bei der Dämonin (Wunsch des Nutzers).
  - Tests: Quellen/bau/test_flamme.gd (Kerben, Ärmel, Spannen, Hände, zweiter Skin, früher Klick), test_bogen.gd und test_goldpfeil.gd mit „flamme“, test_finisher.gd mit „opfer=flamme“. Bilder (GPU): flug_bild.sh, dash_bild.sh, goldpfeil_bild.sh flamme, zustand_bild.sh flamme.
- 30.12. Stufe D, Teil 2 (Töne, alle echte CC0-Aufnahmen aus den USC-Bibliotheken „SSE Library“ und „Red Library“ auf archive.org, Quellen in Spiel/ton/QUELLEN.txt): bogen_spannen (Holzknarren), bogen_schuss (echter Bogenschuss, gezupfte Sehne, kurzes Zischen), pfeil_wand, pfeil_koerper, pfeil_kopf, pfeil_vorbei (fremder Pfeil fliegt dicht an der Kamera vorbei), eis_wachsen, eis_bersten, feuer_an, feuer_knistern (je Brandsekunde ein Stück), dash_wusch (nur Bogenschützinnen), goldstaub. Bau: Quellen/ton/roh_laden.sh (Rohdateien, nicht im Repo), Quellen/ton/bogen_bauen.sh mit bogen_toene.py (Blenders Python wegen numpy). Ich kann die Töne nicht hören: Schnitte und Einsätze sind über Spektrogramme und Hüllkurven geprüft (Abschuss-Knall in den ersten 20 ms, Vorbeiflug-Spitze bei 0,14 s).
- 30.12. Übungsgegnerin (Bogen) lädt ihr Q selbst: Ab und zu (meist wenn die Spielerin weiter als 12 m weg ist) schießt sie einen Orb ihrer Farbe ab, voll gespannt, bis 30 m bei freier Sicht (orbs.gd naechster/pfeil). Test Quellen/bau/test_puppe_orbs.gd: nach 10 s 4 Orbs, Q nach etwa 15 s (Flamme und Frost).
- 30.12. Online mit der Flammenschützin (Quellen/bau/test_online_flamme.gd, bash Quellen/bau/online.sh test_online_flamme.gd): Der Gast sieht an der Netz-Kopie die eigene Dash-Animation, die Goldpfeil-Haltung, den Schnitt in ult_schuss beim frühen Klick und die gerechneten Ärmel (0,27 ms). Leben des Gasts 1000 → 990 (Pfeil) → 890 (Goldpfeil).
- Nutzer (30.12.): Der Flammen-Agent lehnt Brustwarzen, Scham und Pofalte am Ult-Körper sowie die Bilder davon ab. Die Hauptsitzung macht das am Ende selbst (dezent, stilisiert, wie bei der Dämonin, daemon_unterleib.py und haut_schatten.py), ebenso bei der Frostschützin, falls ihr Agent ablehnt. Vorher alles andere.
- 30.12. Neuer Ult-Körper der Flammenschützin vom Agenten (8e91184): Top, Hose und Knopf sind ganz aus dem Netz, linke Faust und Hals hautfarben, Splitter am Hals entfernt. ult_aus entfällt.
- 30.12. Punkt 2 bei der Flammenschützin (c9bd04c, Hauptsitzung): neuer Schritt Quellen/bau/flamme_unterleib.py zwischen flamme_wippe.py und flamme_export.py. Kleine Brustwarzen und eine dezente Andeutung der Scham mit denselben Maßen wie bei der Dämonin (Form und Vertexfarbe). In der Pofalte werden die Gewichte beider Backen weich gemischt, der Rahmen ist von der Dämonin auf ihr Becken umgerechnet (Mitte = Beckenmitte, Winkel −11,85°, quer ×1,03, Höhe ×0,9545). Die Form der Pofalte hatte der Ult-Körper schon. Tests grün. Kontrollbild flamme_ult_1_ansichten.jpg (neu). Offen, schon vom Agenten gemeldet: Die Halskante ist leicht ausgefranst.
- 30.12. Vorstellungsvideo je Bogenschützin: bash Quellen/bau/video_bogen.sh <frost|flamme> (Quellen/bau/test_video_bogen.gd). Zu sehen sind Spannen und Schuss, Kopftreffer, drei Dashes, Flug mit Schuss, Goldpfeil und X-Pfeil auf die Übungsgegnerin. Das Video wird ab dem Start geschnitten, ohne Menü. Gefunden: Der stehen gebliebene goldene Bannkreis im ersten Video war die E-Attacke der Übungsgegnerin, angehalten vom Testskript. Das Skript hält sie jetzt sofort an. Kein Spielfehler.
- 30.12. Steuerungshinweis zu Spielbeginn (main.gd _hinweis) passt jetzt zur Figur: Bogenschützinnen sehen „Linksklick halten: spannen, loslassen: Schuss / Rechtsklick: zielen / E: Dash / X: Eis- bzw. Feuerpfeil (200 Pfeil-Schaden)“. Der Text steht auf zwei Zeilen, vorher war er bei 1280 px abgeschnitten (57ef896). Video: ~/Videos/Lost-Knight-Duell Tests/Flammenschuetzin_Vorstellung.mp4.
- 30.12. Stufe F, Frostschützin mit echtem Modell (eb0d2ab). Der Agent hat ihre ganze Kette gebaut (Quellen/bau/frost_*.py, work/frost/BERICHT.md), Punkt 2 inklusive (frost_unterleib.py, Kopie von flamme_unterleib.py). Nach dem Umbau ist sie keine Ganyu mehr: silberweiße Haare, dunkelblauer Anzug mit Eisblau und Weiß, eigener weiß-silberner Recurve-Bogen mit blauen Quasten.
  - bogen.gd: Recurve erkannt. Die Knie sind die äußersten Punkte der Modell-Sehne auf der Geraden durch die Sehnenmitte. Von der Kerbe bis zum Knie liegt ein fester Stab auf dem Ohr, ab dem Knie läuft die Sehne gerade zur Mitte bzw. zur Zugfaust. Beim geraden Bogen der Flamme gibt es keine Ohren, alles bleibt wie bisher.
  - FIGUREN frost: modell frost.glb, koerper Frost, huelle Ärmel, rock_wind, bein_kapsel 0,085; platzhalter und ult_aus sind weg. stoff_daten.gd hat jetzt auch frost.
  - Credits in den Einstellungen: Frostschützin „Blue-Haired Qilin Archer - Image to 3D“ von Jara Ahmed (sketchfab.com/jaraahmed), CC BY 4.0, stark verändert.
  - Tests mit frost grün: test_flamme.gd -- frost (Test gilt jetzt für beide), test_bogen, test_goldpfeil, test_finisher opfer=frost, test_puppe_orbs (Q nach 13,8 s), online (bash Quellen/bau/online.sh test_online_flamme.gd frost). Ruckler: alle Aktionen unter 27 ms. Bilder: bogen_bild, flug_bild, goldpfeil_bild, zustand_bild, dash_bild.
- 30.12. Phase 3:
  - Vorstellungsvideos beider Bogenschützinnen in ~/Videos/Lost-Knight-Duell Tests (Flammenschuetzin_Vorstellung.mp4, Frostschuetzin_Vorstellung.mp4). Aktuelle Spielbilder beider Figuren (Bogen, Flug, Dash, Goldpfeil, Eis/Feuer) in ~/Bilder/Lost-Knight-Duell Bogenschuetzinnen/spiel_<figur>_*.jpg.
  - Credits vollständig (dac0f3a), in den Einstellungen und in der README. Die Quellen wurden über die öffentliche Sketchfab-Suche gefunden und über die genaue Dreieckszahl bestätigt: Dämonin „Demon Lord Queen - Image to STL - Snapshapy“ von Ines Hart, Flammenschützin „Shrine Maiden Archer - Image to 3D - Snapshapy“ von Yara Visser, Adler „Golden_eagle_rigged_flying“ von iRahulRajput, Karte „Whitechapel city“ von munwar3d. Der Schild „Schild“ von eucocker steht in der glb selbst. Alle sind CC BY 4.0.
  - Bild-Skripte: Die Prüfung „Spiel läuft“ hielt Zip und Upload für das Spiel. Sie lautet jetzt grep -v -E "pgrep|gh release|zip -q".
  - Export und Upload ins Release v0.1 (hochladen.sh, ohne Lücke): Linux- und Windows-Zip mit beiden Bogenschützinnen, danach noch einmal mit den Credits.
- 30.12. abends, Nutzerwünsche:
  - Adler-Warnung: Greift der Adler eine Bogenschützin an (die andere drückt Y), sieht sie die Warnung sofort und hört die Flügel („Goldener Adler greift an! Abschießen oder mit E ausweichen!“), nicht erst 0,5 s vor dem Aufprall. Ritterin und Dämonin wie bisher (adler.gd _warnen). Bild: bash Quellen/bau/adler_warnung.sh.
  - Online bis zu 4 Spielerinnen (Netz-Fassung 5): Lobby für 4 (Steam und Direkt), alle Nachrichten laufen über den Host (sync.gd _an/_an_alle, je Mitspielerin ein eigener Puffer). Zu zweit wie bisher. Ab drei jede gegen jede: Wer besiegt ist, schaut zu (Kamera hinter einer Lebenden, Linksklick wechselt), die Runde endet, wenn höchstens eine lebt; wer zuerst 3 Runden gewinnt, beendet das Spiel. Am Ende Rangliste Platz 1–4 nach Kills (dann Rundensiege). Kill = wer zuletzt getroffen hat (auch Adler, Brand, Sturz bis 15 s danach). Rechts oben kleine Leisten der anderen mit Kills, Kill-Meldungen, Startpunkte 3 und 4 seitlich der Mitte. Finisher bei mehr als zwei nur beim letzten Kill der Runde. Verlässt eine das Spiel, geht es mit den anderen weiter. Tests: bash Quellen/bau/online4.sh (4 headless), bash Quellen/bau/vier_bild.sh (Bilder), online.sh wie bisher.
- 30.12. ~19:30 Flammenschützin nachgebessert (Hauptsitzung, kein Agent): Der Po unter dem Rock hatte im Spiel Dellen/Spiralen/Finnen und helle Rüschen-/Stoffreste. flamme_unterrock.py entfernt jetzt die hellen Reste (258 Flächen) und zieht die neue Haut nur noch radial in der XY-Ebene hinter die von außen sichtbare Rock-/Obi-Hülle (weich verteilt, max 26 mm, Strumpfband fest). Neues flamme.glb (48,3 MB) eingebaut, Godot-Import und test_flamme.gd grün; im Spiel mit sprint_bild.sh, dash_bild.sh und zustand_bild.sh geprüft (glatt, keine Reste, kein Durchstich). Details work/flamme/BERICHT.md.
- 30.12. abends, Nutzerwünsche nach dem Release:
  - Goldpfeil-Kamera (33499c0): Während der Staub in den Pfeil strömt, schwenkt sie 130° zur Seite, nach vorn links. Man sieht Bogen, Pfeil und Aura. Zum Zielen schwenkt sie zurück hinter die Schulter. Zielen, Blick und Einrasten rechnen ohne den Schwenk (spielerin.kamera_strahl). Der HUD-Ladering ist ausgeblendet, solange die Kamera seitlich steht.
  - Po beim Sprinten: Unter dem Rock war nur ein Klumpen aus dem Bild-zu-3D-Modell. Jetzt sitzt dort ein Po aus dem UltKoerper (frost_unterrock.py, flamme_unterrock.py). Frost trägt Leggings darüber, die Flamme laut Nutzerwunsch nichts, ihre Haut ist wie Haut_Ult. Die Rock-Innenseite ist jetzt Stoff. Offene Kleinigkeiten stehen in work/<figur>/BERICHT.md.
