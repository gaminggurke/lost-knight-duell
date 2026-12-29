# Plan: Lost Knight Duell – zweite Kämpferin „Dämonenkönigin“

Stand: 28.12.2026. Dieses Dokument ist die Übergabe an eine neue Sitzung.
Der Nutzer schreibt Deutsch und ist kein Entwickler. Er will fertige Ergebnisse, kurze und einfache Antworten und möglichst wenige Testläufe.

## 1. Überblick über die Projekte

| Was | Ort |
|---|---|
| Original-Spiel (fertig, nicht mehr ändern außer auf Wunsch) | /var/home/cornichon/Downloads/minigame (GitHub privat: gaminggurke/lost-knight) |
| Duell-Spiel (wird jetzt weitergebaut) | /var/home/cornichon/Downloads/lost-knight-duell |
| Godot-Projekt Duell | lost-knight-duell/Spiel |
| Fertige Spieldatei Duell | lost-knight-duell/Export/LostKnightDuell.x86_64 |
| Neues Modell (Dämonenkönigin) | /var/home/cornichon/Downloads/demon-lord-queen-image-to-stl-snapshapy/source/w3-20_sf.glb |
| Texturen dazu | …/demon-lord-queen-image-to-stl-snapshapy/textures/ (Color, NormalGL, ORM, 2048²) |
| Neues Schild | /var/home/cornichon/Downloads/schild.glb |
| Projektnotizen | ~/.local/share/opencode/files/memory/projects/minigame/notes.md |

Das Duell-Spiel hat ein eigenes lokales git-Repo (1 Commit), aber noch **kein GitHub-Repo**. Vor dem Anlegen fragen.

## 2. Stand des Duell-Spiels (erledigt)
- Kopie des Originals ohne Zombies, Wellen, Herzen und Laufnetz. Entfernt wurden gegner.gd, wellen.gd, herz.gd und loch.gd.
- Leben: MAX_LEBEN = 100. Schaden über `treffer(aus, schaden := 10)` in spielerin.gd.
- HUD (hud.gd): Lebensleiste `_leiste(pos, name, anteil, rechts)` oben links. Die rechte Seite für die Gegnerin ist vorbereitet.
- Menü: Knopf „Training“ (allein auf der Karte, Ult sofort voll). `ende_zeigen(titel, text)`.
- Getestet: laufen, springen, Treffer, Ult, Export startet.

## 3. Nächste Aufgabe (vom Nutzer angefordert)
„Die Dämonenkönigin wieder **komplett animiert und in Teile** zerlegt, mit dem **Schild aus schild.glb**. Farbe und Textur des Schildes sollen zu ihrem Aussehen passen.“

### Was über die Dateien bekannt ist
- **w3-20_sf.glb**: ein einziges Netz mit 536.044 Punkten, **kein Skelett, keine Animation**, ein Material (tripo_material_…). Es ist ein KI-Modell (Tripo, „image to stl“), genau wie damals die Ritterin (w3-12_sf.glb). Größe ±0,27 × ±0,5 × ±0,39, die Achsen müssen also wahrscheinlich gedreht und auf 1,72 m skaliert werden.
- Aussehen laut Textur: dunkles Violett und Schwarz, dunkle Gold- bzw. Bronze-Details, helle Haut.
- **schild.glb**: zwei Netze, Object_0 (Material „Matal“, 6.926 Punkte) und Object_1 (Material „Wood“, 3.611 Punkte). Durchmesser rund 440 Einheiten, muss also stark verkleinert werden (Ritterin-Schild als Maßstab). 6 Bilder.
- **Lizenz/Credits des Modells klären** (Herkunft „snapshapy“): Nutzer fragen, wer es gemacht hat, für die Credits im Menü und in der README.

### Vorgehen (gleiche Kette wie bei der Ritterin)
Die Ritterin wurde so gebaut, die Skripte liegen in minigame/Quellen und minigame/Quellen/bau:
`base.py → seg.py (Teile) → rig.py (Skelett, Gewichte) → anim.py`, danach `bau/schild.py → riemen.py → bein.py → bein_links.py → bau/anim_neu.py`, dann `ult_detail.py` (Ult-Körper, Brustknochen) → work/ritterin_detail.glb → Spiel/modelle/ritterin.glb → Godot `--import`.
**Wichtig:** Quellen/rig.py ist überschrieben und nicht mehr das Original. Als Vorlage für Knochen, Gewichte und Animationen dient deshalb **minigame/Quellen/bau/work/ritterin_anim.blend** bzw. **work/ritterin_basis.blend** (fertiges Skelett „Skelett“ mit allen Aktionen und NLA-Spuren).

Neuer Arbeitsordner: lost-knight-duell/Quellen/bau (Skripte) und …/work (Zwischenstände). Originale im Download-Ordner **nicht verändern**.

1. **Vorbereiten** (`daemon_basis.py`): w3-20_sf.glb laden, richtig drehen (Blick −Y in Blender wie die Ritterin), auf 1,72 m skalieren, Füße auf z = 0, Netz bereinigen (doppelte Punkte, auf ca. 150–200 Tsd. Punkte reduzieren). Bilder von vorn, Seite und hinten zur Kontrolle.
   **Erledigt 28.12.** → work/daemon_basis.blend (Objekt „Daemonin“, 164.846 Punkte, 330.000 Dreiecke, ein geschlossenes Stück ohne offene Kanten).
   - Skaliert nach Kopfhöhe statt Gesamthöhe: Scheitel 1,75 m wie die Ritterin, Hörner bis 1,80 m.
   - Gesehen: Hörner mit Anhängern (an „head“), Schwert in der rechten Hand (Spitze am Boden), linke Hand offen (Faust muss neu gebaut werden), sehr langes offenes Haar, Federn an den Schultern, vorderes Rockteil, bodenlanger Umhang plus zwei zerfetzte Seitenbahnen. Keine Flügel, sie fliegt mit dem Umhang (siehe 3.).
2. **In Teile zerlegen** (`daemon_teile.py`): wie bei der Ritterin Körper, Kopf, Haare (Strähnen als Ketten), Rock/Umhang (Ketten), linke Hand (normal) und Faust (für E), Flügel/Hörner falls vorhanden, Schwert bzw. Waffe. Rückseite und Innenseiten prüfen: Löcher mit Haut oder Stoff schließen (wie bein.py bzw. riemen.py), Werkzeug loecher.py.
   **Erledigt 28.12.** (daemon_masse.py = Gelenkpunkte, daemon_teile.py → work/teile.npz). 12 Teile: Kopf, Haare, Rumpf, Arme, Schwert, Schleppe (am Gürtel), Schurz, Beine, umhangR/umhangL (hängen an den Oberarmen). Offen: eigene linke Hand + Faust (für E) zusammen mit dem Schild.
3. **Skelett und Gewichte**: dasselbe Skelett wie die Ritterin mit **denselben Knochennamen** (hips, spine, chest, brustL/R, neck, head, clav, upperarm, forearm, hand, faustL, schild, thigh, shin, foot, wingL1/2, wingR1/2, haarN_M, rockN_M). Dann laufen spielerin.gd, fussik.gd, wippe.gd und SpringBoneSimulator ohne Änderung. Knochen auf ihre Proportionen verschieben und die Gewichte automatisch setzen, danach von Hand nachbessern (Achseln, Hüfte, Knie).
   **Erledigt 28.12.** (daemon_rig.py → work/daemon_rig.blend, 341 Knochen). Vorlage war das alte rig.py der Ritterin, wiedergefunden und gesichert als work/rig_ritterin_original.txt.
   - **Umhang neu (28.12., Wunsch des Nutzers: keine Lücken, nicht starr, begleitet sie natürlich in der Luft).** Die alten zerfetzten Hälften sind entfernt. Neu: zwei geschlossene Tücher (Objekte UmhangR/UmhangL, eigene Textur „Umhang_Stoff“), oben an den Oberarmen fest, je 8 × 10 Stoffpunkte = Knochen `wing<S><i>_<j>` (Eltern root). Objekt „Hueftstoff“ schließt die Lücken unter dem Gürtel.
   - Schleppe und Schurz: 18 Ketten rock0–17, bis zu 9 Glieder (die der Ritterin höchstens 5).
   - Bewegung kommt **nicht** aus festen Animationen, sondern aus der Stoffberechnung daemon_tuch.py (Schwerkraft, Fahrtwind, Böen, Körper als Kapseln). Die Animation gibt nur die Leitkante vor: Richtung von `wing<S>2`, Größe von `wing<S>1` (1 = hängt, 1,3 = ganz offen). work/umhang.json = Befestigungspunkte.
4. **Animationen übernehmen**: alle Aktionen der Ritterin (idle, laufen, rennen, springen, fliegen, attack1-3, block, blockhit, hit, spezial, fluegel, Ult usw.) per NLA auf das neue Skelett kopieren. Gleiche Namen, also direkt übertragbar. Prüfen, dass Schwert und Schild in der Hand bleiben.
   **Erledigt 28.12.** (daemon_anim.py → work/daemon_anim.blend): idle, walk, run, air, fly, glide, attack1-3, fluegel, hit, death, block, blockhit, spezial, sturz, aufprall, ult.
   - Umhang: `wgr` steuert, wie weit er sich öffnet (1,12 = hängt, 1,55 = offen), `flug` den Schlag. fly dauert 1,15 s.
   - Prüfen mit daemon_film.py (rechnet den Stoff, Film Quellen/umhang_flug_2.mp4; 4. Angabe = Nahaufnahmen Bild:Grad:Abstand:Höhe). daemon_bild.py zeigt den Umhang ungerechnet.
   - Fürs Spiel: daemon_tuch.py nach GDScript übertragen (SkeletonModifier3D), dafür weniger Rechenschritte nehmen und die Leistung messen; bei Bedarf zweiter Thread. Bis dahin ist der Umhang im Spiel nicht nutzbar.
   - Offen: Haarspitzen stechen im Flug stellenweise durch den Umhang. Kleine Lücke rechte Hüfte/Oberschenkel prüfen.
5. **Schild**: schild.glb einsetzen, auf Ritterin-Schildgröße skalieren, an den Knochen „schild“ hängen wie in bau/schild.py. Neu einfärben:
   - „Matal“ → schwarzviolettes Metall (z. B. Basisfarbe #2a1638, metallic 0,85, rough 0,35) mit dunkelgoldenen Kanten und Verzierungen (#8a6a2e) wie an ihrer Rüstung.
   - „Wood“ → dunkles, fast schwarzes Holz mit violettem Stich (#241a26, rough 0,7).
   - Vorhandene Texturen behalten (Normal/Rauheit) und nur die Farbe umfärben (Farbton verschieben, abdunkeln), damit es zu ihrer Textur passt. Vergleichsbild rendern.
   **Erledigt 28.12.** (daemon_schild.py `<schild.glb> <work>` → work/daemon_schild.blend, work/zweihand.json).
   - Bemalung dunkelviolett, Muster/Nieten/Buckelring dunkelgold, Holz fast schwarz, Durchmesser 0,53 m, Knochen `schild`.
   - Linke Hand als Objekte HandL und FaustL (gespiegelte rechte Faust), FaustL nur bei E sichtbar.
   - Objekt „Innenhaut“ (daemon_rig.py) schließt Löcher an Nacken, Schultern und Oberarmen beim Blocken. Ganz nah sieht man dort noch zackige Stoffkanten.
   - Kette: daemon_basis → daemon_netz → daemon_teile → daemon_rig → daemon_schild → daemon_anim → daemon_film (letzte Angabe `kampf` = Quellen/schild_kampf.mp4).
6. **Export** als work/daemon.glb → lost-knight-duell/Spiel/modelle/daemon.glb, dann Godot `--headless --import`.
7. **Im Spiel testen**: im Trainingsmodus eine Auswahl „Ritterin / Dämonin“ (oder Umschalttaste) einbauen, damit der Nutzer sie ausprobieren kann. spielerin.gd lädt bisher fest `res://modelle/ritterin.glb`, das zu einer Variable `modell_pfad` machen. Ult-Körper (UltKoerper/UltRest) gibt es bei ihr noch nicht: ult.gd muss damit klarkommen, also den Wechsel überspringen, wenn die Knoten fehlen. Testbilder vorn, Seite und hinten beim Stehen, Laufen, Hieb, Block, E, Flug.

   **Schritte 6 und 7 erledigt 28.12.**
   - `daemon_export.py -- <work> <ziel.glb>` → work/daemon.glb → Spiel/modelle/daemon.glb (.import mit denselben Werten wie ritterin.glb, animation/fps=120).
   - Auswahl: Hauptmenü, Knopf „Figur: …“ (menue.gd → main.gd `_figur_wechseln()` baut $Spielerin neu auf). `FIGUREN` in spielerin.gd: Name, Modell, Klingenpunkte.
   - Spiel/umhang.gd = daemon_tuch.py in GDScript, 4 Netze (2 Umhang, Schurz, Schleppe) in 3 Hintergrund-Aufgaben, alles relativ zur Figur, Ergebnis einen Physikschritt später. Kosten: ca. 0,3 ms im Hauptprogramm, ca. 1 ms je Aufgabe. Ketten rock1–15 rechnet dieses Skript, Haare und rock0/16/17 die Federphysik.
   - ult.gd: `verwandlung` = false bei ihr, sie behält Rüstung und Schild. Effekte noch in Gold und Blau.
   - Karte: Kachel-Karte und Verdecker (`_verdecker()`, Occlusion Culling) aus minigame übernommen. Gezeichnete Kartendreiecke je nach Blick bis 80 % weniger, Grafikzeit auf Ultra aber nur ca. 5–10 % weniger (Bremse sind dort Schatten und Bildeffekte).
   - Backup vor dem Umbau: Quellen/bau/bak/v1.
   - Offen: nach der letzten Änderung (Stiefel gegen Schleppe) kein voller Grafiktest mehr, weil der Nutzer gerade spielte (Grafikspeicher voll). Beim nächsten Mal kurz nachholen.

   **Ult und E violett, Ult-Verwandlung (28.12. abends)**
   - Spiel/farbe.gd: `FARBE.violett` (aus `FIGUREN[figur].violett`) färbt Shader (`FARBE.code`) und Farben (`FARBE.c`) in spezial.gd, ult.gd und effekte.gd `_shader` um. Gold → Violett, Blau → Blauviolett. Die Ritterin bleibt gold.
   - daemon_ult.py (Vorlage: minigame ult_kleid.py): MakeHuman-Körper (CC0, Quellen/bau/mh) an ihr Skelett angepasst, `BRUST,PO=0.8,0.5`. UltRest = Kopf, Haare, Handschuhe, Stiefel (dunkle Abschnitte am Schienbein), Schwert. Kette: daemon_anim → daemon_ult → daemon_export (lädt daemon_ult.blend).
   - **Ult ohne Top und Hose (28.12. nachts):** `MIT_KLEIDUNG=False`: die Haut unter Top/Hose bleibt vollständig. Top, Hose und Knopf sind noch im Mesh, werden aber in der Ult über `ult_aus` ausgeblendet. Brüste und Po rund und glatt (MakeHuman-Ziele `brust`/`po`), Warzen wegglättet, Scham glatt ohne Details (so vom Nutzer entschieden: „die Scheide erstmal“ weglassen). `rumpf` interpoliert jetzt weich mit PCHIP (`kurve`), sonst entstehen Ringe/Knicke quer über den nackten Körper.
   - **Glanz-Shader:** RUESTUNG-Shader in ult.gd hat Clearcoat für `haut` (`CLEARCOAT = 0.65 * haut`, `CLEARCOAT_ROUGHNESS`), für `Haut_Ult` `rau=0.30`, `haut=1.0`, `farbe_an=1.0`.
   - ult.gd: `huelle` = Daemonin + Innenhaut + Hueftstoff zerspringen und kehren zurück. Schild wie bei der Ritterin, Umhang bleibt. `FIGUREN.*.ult_aus` = Materialien, die in der Ult unsichtbar sind (Ritterin: Top, Hose, Knopf; Dämonin: Top, Hose, Knopf).
   - Ausgearbeitete anatomische Details (Warzenhöfe, Schamlippen) bleiben optional bei DeepSeek: Auftrag in **Quellen/AUFTRAG_DEEPSEEK.md** (Stand: Hauptfassung ohne diese Details ist fertig).
   - daemon_ult_nah.py = Nahaufnahmen des Ult-Körpers.
   - Bildtest im Spiel und Export der Spieldatei (28.12. 18:12) fertig. Backup: Quellen/bau/bak/v2; Fassung ohne Kleidung + Glanz: Quellen/bau/bak/v3.

   **Hautschattierung und Orbs (28.12. abends)**
   - Ult-Haut beider Figuren schattiert: Vertexfarben aus Quellen/bau/haut_schatten.py (Umgebungsverdeckung per Strahlen, waermere Gelenke, Rand zu UltRest weiss). Dämonin: in daemon_ult.py eingebaut. Ritterin: Quellen/bau/ritterin_schatten.py liest minigame work/ult_detail.blend (unverändert) und exportiert nach work/ritterin.glb → Spiel/modelle/ritterin.glb (alte Datei in bak/v4/ritterin_vorher.glb).
   - ult.gd-Shader: `tiefe` (leichte Unebenheit, SSS, BACKLIGHT mit `durchlicht`), gesetzt bei `FIGUREN.*.haut_schatten`. Farbe als Uniform, weil FARBE.code vec3-Zahlen umfärbt.
   - **Orbs** (Spiel/orbs.gd, Knoten „Orbs“ in main.gd): je 4 goldene und violette Orbs auf zufälligem Boden (Strahl von oben in FELD_MIN/MAX), Lichtsäule. Eigene Farbe (`orb_farbe()`: Ritterin gold, Dämonin violett) lädt die Ult (`ULT_ORBS = 5`, `orb()`), fremde Farbe = `treffer(…, 15)`. Neu nach 6 s. HUD: 5 Punkte im Q-Feld. E lädt weiter mit der Zeit (25 s). Training startet mit leerer Ult.
   - Mehrspieler später: Orbs vom Host verteilen lassen.
   - Backup: Quellen/bau/bak/v4.

   **Duell-Grundlagen (28.12. abends)**
   - spielerin.gd: `art` = Figur der Instanz (statisch `figur` = Auswahl im Menü), `puppe` = Übungsgegner (keine Kamera/Steuerung, `_puppe_weg` läuft um den Startpunkt, Gruppe „gegner“, Töne über TON.ort via `_ton`). main.gd `_puppe_neu/_puppe_weg/_puppe_besiegt` (andere Figur, 3 s nach dem Besiegen zurück). HUD: Leiste rechts (`hud.gegner`).
   - Schaden: Hieb 8 (`getroffen` → `treffer(…, 8, 0.35)`), E 30 im schmalen Strahl (`E_BREITE 0.5`, nur Höhen-Zielhilfe bei <10° Abweichung), Drehung 10 bis 2,2 m (spezial.gd RADIUS 2.2, Bahn schmaler), Sturz-E 30 bis 1,6 m. `treffer(aus, schaden, schutzzeit)`.
   - Q (ult.gd): alle 0,2 s ein gezielter Pfeil aus dem Himmelskreis in einer Bezierkurve zum Gegner (folgt bis zur Hälfte, fliegt durch Ruinen bis zum Zielpunkt), je 5, höchstens 45 inkl. Finale. Test: stehend 45, rennend ~15. Lichtregen im Kreis nur Optik.
   - X (`FIGUREN.*.x`): Dämonin `unsichtbar` 3 s, Abklingzeit 15 s; Angriff oder Treffer beendet es. GeometryInstance3D.transparency (Gegner 1.0, sich selbst 0.85), Schatten aus, Zielhilfen/Q ignorieren Unsichtbare (`sichtbar()`). HUD-Feld X (Auge). Ritterin X: Nutzer sagt es noch.
   - Mehrspieler später: FARBE.violett ist noch global (statisch), für zwei Spieler je Figur machen.
   - Backup vorher: bak/v5, nachher: bak/v6.

   **Kollision, 1000 Leben, X der Ritterin (28.12. abends)**
   - Kämpferinnen kollidieren miteinander (`collision_mask = 1 | 2` in spielerin.gd, Ebene 2). strahl() und Orb-Strahlen sehen nur die Karte (Maske 1).
   - `MAX_LEBEN = 1000`. Schadenswerte noch unverändert (Hieb 8, E 30, Q bis 45, Orb 15, Stachel 3). Mit dem Nutzer abstimmen, ob sie mitwachsen sollen.
   - Ritterin X = `power`: 6 s im Ult-Körper (ult.gd `power(an)`: Hülle/Schild weg, UltKoerper/UltRest an, Splitter), alle 0,2 s ein goldener Stachel abwechselnd von den Knochen brustL/brustR in Blickrichtung (32 m/s, 3 Schaden, Wände stoppen ihn). Abklingzeit 20 s, kein Schild währenddessen, Q oder Neustart beenden es. HUD-Feld X mit goldenen Stacheln.
   - Backup: bak/v7.

   **Vier Agenten (28.12. abends): Power-up-Effekt, X-Ladung, Q auf den Gegner, Adler, Karte/Leistung**
   - power.gd: Power-up der Ritterin reißt die Rüstung der oberen Hälfte entlang einer goldenen Naht zur Seite auf (eigene Shader-Kopien von RUESTUNG, stellt die Ult-Materialien exakt wieder her). Aufrufe aus spielerin.gd: an/aus/sofort_aus.
   - X ohne Abklingzeit: `x_ladung` bis `X_LADUNG = 200`, nur durch Hiebtreffer und Sturzhieb. Stacheln = helle Lichtstäbe (10 Schaden, 22 m/s). blick.gd neigt den Oberkörper mit der Kamera, Figur schaut beim Power-up in Kamerarichtung, Kamera 0,6 m über die rechte Schulter.
   - Q: Kreis Radius 4,5 um den nächsten Gegner, folgt ihm bis HAGEL; Salve 5×5 sicher, danach Regen nur im Kreis, max 45. Steckende Lichtpfeile versinken nach 5–8 s (nur Optik).
   - adler.gd: ein Adler pro Runde (zufällig, auch obere Ebenen), F rekrutieren, folgt, Y = Angriff in Kurve von hinten, MAX_LEBEN/3 Schaden, Blocken zerschellt ihn. Modell modelle/adler.glb (Quelle unbekannt, Tripo/Sketchfab? Credits offen).
   - karte.gd/hintergrund.gd: Abendsonne, Himmel-Shader mit Bergen, Dunst im Abgrund, 4 Fackeln, Glut. Leistung: Reflexionsatlas 4 Sonden, Texturen VRAM-komprimiert, Ultra-Schatten 4096, SSR aus. VRAM ~2 GB → ~1 GB, FPS +30 %. RAM unverändert ~3 GB (Treiber).
   - Nachbesserung: Sonnenschatten ohne light_angular_distance (verrutschte beim Drehen), blend_splits. Karten-Texturen auf Ultra wieder die alten unkomprimierten (Kopien in modelle/ultra/ mit alten Importeinstellungen, Tausch in GRAFIK.karten_texturen()), unter Ultra komprimiert.
   - Nutzerwunsch: Power-up-Stäbe fliegen in IHRE Blickrichtung (Modell vorn, waagerecht), Kamera frei, kein Mitdrehen/Mitneigen (blick.gd aus), keine Schulterverschiebung. Adler kleiner (GROESSE 1.05, kreist niedrig), erscheint nur in 7 m am Kartenrand, bevorzugt Stellen mit vielen Mauern (versteckt).
   - Gesamttest beider Figuren ok (X, Adler 333, Q), Export 28.12. abends. Backup: bak/v8 (vorher), bak/v9 (nachher).

   **Mehrspieler (28.12. abends, Agenten N1 + N2)**
   - Steam über GodotSteam 4.24 (Export-Vorlagen mit Modul in Quellen/godotsteam/, App-ID 480 per steam_appid.txt). netz.gd (Autoload Netz): Steam-Lobby mit 6-Zeichen-Code + Kennzeichen, Einladen, Beitreten per Code/Einladung/+connect_lobby, Direkt per IP (ENet, Port 24680), Ping, Figurwahl, Start → Main.duell_beginnen. menue.gd: „Online-Duell“, Lobby-Seite.
   - sync.gd (Main/Sync): eigene Figur lokal, Zustand 60 Hz unreliable mit Zeitstempel, Interpolationspuffer 55–160 ms; Ereignisse reliable; Treffer „Schützin hat recht“, Opfer entscheidet Block; Host verteilt Orbs/Adler; Best of 5. Farben je Instanz. halt() online nur leicht.
   - Schaden: E 50, Q bis 100 (Pfeil 10, Finale 20).
   - Export: Linux + Windows (Export/Windows), Zips für den Mitspieler. Getestet nur über ENet lokal; echte Steam-Lobby erstellt/gefunden. Problem: SLSsteam beim Nutzer meldet AppID 2386720 statt 480 → Code-Suche mit Freund evtl. nicht möglich.
   - Backup: bak/v10 (vorher), bak/v11.

### Danach (spätere Schritte, Nutzer sagt Details)
8. **Spezialattacken mit X** für das Duell: Nutzer beschreibt sie als Nächstes.
9. **Mehrspieler**: „Lobby erstellen“ zeigt einen Code, der andere gibt den Code ein → Match. **5 Runden**, wer mehr Runden gewinnt, gewinnt das Spiel. Gegnerische Lebensleiste rechts im HUD.
   - Übers Internet braucht es einen Vermittler: z. B. Godot WebRTC mit kleinem Signalisierungsserver oder ENet mit Relay. Für einen Code ohne eigenen Server eventuell einen kostenlosen Dienst. Vorher mit dem Nutzer klären (Kosten, ob nur im Heimnetz).
   - Treffer zwischen Spielern: `treffer(aus, schaden)` existiert schon, Hiebe müssen statt der Gruppe „gegner“ auch die andere Spielfigur finden (Gruppe „gegner“ für die Gegnerfigur setzen und `lebt()`/`treffer()` bereitstellen).
   - Ult-Ladung: über Orbs (erledigt, orbs.gd).

## 4. Werkzeuge und Befehle
- **Godot 4.8 Flatpak** für das Duell: `flatpak run --filesystem=/var/home/cornichon/Downloads/lost-knight-duell org.godotengine.Godot --headless --path . --import` (im Ordner Spiel). Für Ritterin-Dateien zusätzlich `--filesystem=/var/home/cornichon/Downloads/minigame`.
- **Blender Flatpak**: `flatpak run --filesystem=/var/home/cornichon/Downloads --filesystem=/tmp/opencode org.blender.Blender -b --python <absoluter Pfad>`. Es sieht nur freigegebene Ordner, deshalb immer absolute Pfade verwenden.
- **Bildtest unsichtbar**: `gamescope --backend headless -W 1280 -H 720 -r 120 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=<ordner> org.godotengine.Godot --display-driver x11 --path . -s <test.gd>`. Testskript: `extends SceneTree`, in `_initialize()` `change_scene_to_file("res://main.tscn")`, dann warten und `m.menue._los()` aufrufen. Bilder per `root.get_texture().get_image().save_png()`.
- **Export**: im Ordner Spiel `--headless --export-release "Linux" ../Export/LostKnightDuell.x86_64`.
- Arbeitsbilder und Testskripte danach löschen. Nicht in /tmp arbeiten (wird geleert), außer /tmp/opencode für Kleinkram.
- Nutzer spielt manchmal GPU-lastige Spiele. Vor langen Render- oder Testläufen kurz Bescheid geben.

## 5. Regeln vom Nutzer
- Aussehen der Ritterin nicht ändern. Karte bleibt wie sie ist.
- Töne nur aus echten Aufnahmen. Musik Kevin MacLeod (CC BY 4.0) mit Nennung im Menü.
- Credits: Ritterin „Angel Paladin“ von Sara Yilmaz (CC BY 4.0, verändert). Für die Dämonin und das Schild die Credits erfragen und eintragen.
- Nach jeder größeren Änderung: Backup (Quellen/bau/bak/vN), Notizen in notes.md ergänzen, neu exportieren.

## 7. Stand 28.12. (spaet)
- Adler: _innen() in adler.gd prueft, ob ein Platz in einem geschlossenen Kartenblock liegt (Rueckseiten-Treffer).
- Wandabstand: spielerin.gd _wand_abstand() schiebt Koerper, Fluegel, Schild und (in Ruhe) Schwert sanft von Waenden weg; Schalter wand_abstand_an.
- Dämonin: Brustknochen brustL/brustR (Quellen/bau/daemon_wippe.py) fuer dieselbe Wipp-Physik wie die Ritterin. Mantel-Mitte durch den Rock der Ritterin ersetzt: lila mit Goldkanten, laengere Seitenteile, gleiche Rockketten und Federphysik (Quellen/bau/daemon_rock.py, Sicherung bak/v13). Rock weht bei beiden beim Sprinten hoch (rock_hoch in _rock()).
- Finisher (Spiel/finisher.gd): nur bei Tod durch Schwert-Hieb. Siegerin tritt vor, zwei Hiebe schlitzen die Kleidung auf (Stuecke fallen und bleiben liegen), darunter die Ult-Variante, Kamera faehrt einmal herum; Dauer 4,6 s, online auf beiden Seiten, Host verzoegert die naechste Runde. Tod durch Faehigkeiten/Absturz wie bisher.
- Online-Steuerung: der eigene Koerper ist weiterhin das eigene Geraet; gespielt wurde zuletzt per Tailscale + Direkt per IP. Steam: netsock-Patch wird bei SLSsteam automatisch geladen (noch nicht mit dem Freund bestaetigt).

## 8. Stand 29.12. (frueh)
- Daemonin-Rock komplett neu (Quellen/bau/daemon_rock3.py): drei Rueschenlagen rundum, gleichmaessiger Saum, Goldborte, 18 Federketten je 2 Glieder. Vorn und seitlich haengt die oberste Lage bis 1,005 m an der Haut (sonst drueckt das angehobene Bein durch), Ketten liegen auf dem Stoff.
- Im Spiel (spielerin.gd): eigener Traegheitspunkt fuer den Rock (ROCK_FOLGEN), Fahrtwind statt Hochklappen (ROCK_WIND, ROCK_AUFTRIEB, ROCK_BAUSCH), vordere Rockketten steifer (ROCK_VORN_STEIF 4.0), Oberschenkel-Kapseln der Daemonin 10 cm (FIGUREN bein_kapsel; Ritterin unveraendert 7,5 cm).
- Daemonin-Stiefel (Quellen/bau/daemon_stiefel.py): der ausgefranste obere Rand mit Loechern und hautfarbenen Resten ist ersetzt durch einen glatten Lederschaft mit Goldriemen unten, Goldborte oben und Wulst zur Haut, in der normalen Figur und in der Ult. Kette: ... -> daemon_unterleib.py -> daemon_rock3.py -> daemon_stiefel.py -> daemon_export.py.
- Pruefwerkzeuge: Quellen/bau/video.sh (Sprint-/Fall-Video, Optionen klar, fall, tief), fotos.sh (rundum), nah.sh (Nahaufnahmen nach Liste), test_finisher.gd, bogen.py (Kontaktbogen).
- Ritterin geprueft: keine Loecher (die Linie unter dem Po ist die Falte und der Schatten unter dem Rock), nichts geaendert.
- Sicherung vor der zweiten Karte: Git-Tag backup-vor-map2-2026-12-29 und Ordnerkopie ../lost-knight-duell-backup-2026-12-29/.

## 9. Stand 29.12. (vormittags): zweite Karte „Whitechapel“
- Quelle: ~/Downloads/zweite map (source/Whitechapel.blend, textures/), nur lesend; Blender immer mit -Y. Neu bauen: `bash Quellen/bau/karte2.sh` (roh -> bau -> jpeg -> kopieren -> Import-Einstellungen -> Bilder importieren -> Szene NACH den Bildern neu importieren -> Pruefung). Das Gesamtskript ist nur stueckweise erprobt (die Schritte einzeln liefen).
- Wichtig beim Import: Godots JPEG-Lader scheitert an Blenders ICC-Block (karte2_jpeg.py entfernt ihn). Fehlgeschlagene Bilder bekommen valid=false (karte2_zurueck.py). Wird die Szene importiert, bevor die Bilder fertig sind, fehlen ihr die Farbtexturen (alles weiss) -> .godot/imported/karte2.gltf-*.md5 loeschen und neu importieren.
- Kartenwahl: Spiel/karten.gd (REIHE, daten(), aktiv, fest fuer Tests). Je Karte: modell, licht (karte.gd/karte2.gd), start, startpunkte, puppe, feld (Rechteck) oder rand (Vieleck aus karte2_feld.gd), decke, orb_hoehe, adler_hoehe, ohne_kollision. Helfer im_feld, zum_rand, zufall, grenze.
- Grenze am Vieleck: draussen wird nur die Geschwindigkeit nach draussen gekappt; wer mehr als 1 m draussen landet, kommt auf einen freien Platz knapp innen (Kapsel-Abfrage). Kein Hineinschieben in Mauern mehr.
- Wechsel: Menue-Knopf „Karte: …“ (main.karte_waehlen, laedt im Hintergrund, eigene Wahl wird gespeichert). Online bestimmt der Host (Lobby-Knoepfe, netz.karte_waehlen, rpc _karte, _starten mit Karte, VERSION 2); beim Gast wird die Host-Karte nicht gespeichert. Alte Texturen werden etwa 3 s nach dem Wechsel freigegeben (kein Leck).
- Licht Whitechapel (Spiel/karte2.gd): Winternacht, Mond mit 2 Schattenstufen (GRAFIK.schatten_stufen), 22 Gaslaternen (nur die naechsten 1-2 mit Schatten, Dual-Paraboloid), volumetrischer Nebel ab Hoch, Schneefall, nasses Pflaster, 3 Reflexionssonden. Glow-up: Fenster-Shader (dunkle glatte Scheiben ab 2,4 m leuchten warm, verteilt per weichem Rauschen), 3 Wandlaternen (Durchgang, Hof), ferne Stadt im Nebel (MultiMesh-Bloecke mit Daechern, Kirchtuerme mit Helm, einzelne Fenster), Zeppelin mit Positionslichtern zieht langsam seine Bahn.
- Leistung (Ultra, 1280x720, dieser PC): Whitechapel 3-8 ms GPU, Ruinen 2,5-5 ms. Grafikspeicher ca. 870 MB. Export-Zips ca. 450 MB (Karte 2 bringt ca. 190 MB).
- Tests: Quellen/bau/karte.sh <karte> <name> (Bilder + Messwerte), wechsel.sh (Kartenwechsel), online.sh (zwei Instanzen ueber 127.0.0.1), test_grenze.gd, test_lobby.gd, test_finisher.gd -- whitechapel. Alte Tests laufen fest auf den Ruinen.
- Hochladen ohne Luecke: Quellen/bau/hochladen.sh (Zwischenname _neu.zip, dann alte loeschen und umbenennen), Leitung schafft nur ca. 40-60 KB/s.
- Rundflug-Video: `bash Quellen/bau/rundflug.sh <karte> <name>` (Bahn in test_rundflug.gd) -> ~/Videos/Lost-Knight-Duell Tests/<name>.mp4.

## 10. Stand 29.12. (nachmittags): Daecher und Schlucht in Whitechapel
- Wunsch: man soll auf die Haeuser und dort kaempfen koennen, hinter den Haeusern abstuerzen und sterben.
- Hochebene: karte2_bau.py rechnet (Raster 0,5 m, Strahl von oben auf alle Teile ausser Aussenboden/Zeppelin/Laub) das Vieleck PLATEAU in karte2_feld.gd (Strasse, Haeuser, Daecher, Hoefe). Nur Feld neu: Blender mit `karte2_bau.py -- work Spiel nur_feld`.
- Grenze (karten.gd): grenze_rand = PLATEAU + grenze_weite (5 m), also in der Luft ueber der Schlucht. RAND (Strasse) bleibt fuer Orbs, Adler, Puppe.
- Schlucht (karte2.gd _abgrund): Stuetzmauer (bis -5,4 m) und Fels bis -70 m entlang PLATEAU + 0,35 m, Gegenseite = konvexe Huelle + 26 m, Grund bei -70, Ring-Boden jenseits (Material des Aussenbodens, der Aussenboden selbst ist ausgeblendet). Shader FELS_SHADER (Weltraum, Quader, Fels, Russ, Moos, Relief per Ableitung). Kollision: Klippe und Deckel der Hochebene bei -0,12 m. Ferne Stadt nur jenseits der Gegenseite.
- Absturz: unter -7 m wie auf den Ruinen (spielerin._grenzen). E-Rettung ueber dem Abgrund: KARTEN.rettungspunkte -> erster frei sichtbarer Punkt auf der Hochebene, der nicht hoeher liegt (Dach, Strasse, Streifen hinter den Haeusern).
- Netz VERSION 3 (beide brauchen die neue Fassung). Test: Quellen/bau/test_dach.gd (headless), Bilder dach_west/dach_kampf/schlucht/rand_aussen/ost_aussen in karte.sh.

## 11. Stand 29.12. (spaet nachmittags): Trainingsgegner kaempft
- Uebungspuppe (spielerin.gd, _puppe_kampf): sieht die Spielerin bis 30 m (nicht unsichtbar, nur wenn steuerbar), schaut zu ihr (kamera_yaw), verfolgt sie (rennt ab 3,5 m), Hiebfolgen von 1-3 Hieben mit Pausen, E-Attacke aus 3-9 m (normale Abklingzeit), Block auf etwa 60 % der Hiebe und E-Attacken mit 0,06-0,14 s Reaktionszeit (bricht dafuer ihr Ausholen ab; Block-Abklingzeit wie bei der Spielerin).
- Bewegung: Wandpruefung mit Schulterbreite, an Kanten nur hinunter, wenn unten Boden ist und die Spielerin tiefer steht. Kommt sie 1 s nicht naeher: seitlich herum oder Sprung (wenn dahinter Boden). Fliegt aufs Dach, wenn die Spielerin dort steht (nicht einer Fliegenden hinterher), unter Dachvorspruengen erst zurueck.
- gegner_liste() der Puppe ist die Spielerin; sie kann die Spielerin mit dem Schwert besiegen (dann ihr Finisher). Test: Quellen/bau/test_puppe.gd -- <karte> [dach] (headless).

## 12. Stand 29.12. (abends): E-Attacke trifft sicherer
- Problem: Stand der Gegner neben der Stossbahn, stiess sie bis zu 8,5 m an ihm vorbei und drehte sich dort, die Drehung (Kreis) traf nie.
- Jetzt (spielerin._spezial_takt): Steht ein Gegner beim Stoss-Beginn vorn oder seitlich (e_vorn), haelt sie an, sobald sie auf seiner Hoehe ist und er in Reichweite der Drehung liegt (E_KREIS 2,55 m = Ring 2,2 m + Koerper). Die Drehung trifft jeden in E_KREIS, wenn die Klinge vorbeistreicht; prallt der Treffer an kurzem Schutz ab, versucht sie es bis 0,3 s nach der Drehung weiter. Schaden unveraendert: Stoss 50, Drehung 10.
- Sturz-E aus der Luft: steht ein Gegner unten im Umkreis von 5 m (sichtbar, freie Bahn), landet sie 0,9 m neben ihm (Aufprall 50).
- Test: Quellen/bau/test_e.gd (headless; Physik laeuft mit 120 Takten/s, Bildzahlen in Tests entsprechend).

## 13. Stand 29.12. (spaet abends): Vorwaermen gegen Ruckler
- Problem: beim ersten Q/E/X/Adler nach dem Start hing das Spiel kurz (Shader und Grafik-Pipelines werden erst beim ersten Zeichnen uebersetzt; ohne Cache bis 6 s bei der Tarnung).
- Spiel/vorwaermen.gd (Aufruf aus main.gd vor dem ersten Menuebild): je eine unsichtbare Probe-Figur (Ritterin gold, Daemonin violett) mit allen Effekten, ca. 200 winzige Kopien fuer 3 Bilder, Schatten/indirektes Licht aus. finisher._vorwaermen bleibt.
- Messung (Quellen/bau/test_ruckler.gd, Option ohne = ohne Vorwaermen): erstes Q/E/X/Adler jetzt 13-24 ms statt bis 0,5-6 s. Start mit Cache ca. 0,9 s laenger, allererster Start ohne Cache ca. 47 s statt 25 s. Pixelvergleich im Menue: Quellen/bau/test_vorwaermen_bild.gd.
- Shader Baker (Export-Option) nicht eingeschaltet: Nutzen nicht nachgewiesen, Datei +11 MB.
