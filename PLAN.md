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
2. **In Teile zerlegen** (`daemon_teile.py`): wie bei der Ritterin Körper, Kopf, Haare (Strähnen als Ketten), Rock/Umhang (Ketten), linke Hand (normal) und Faust (für E), Flügel/Hörner falls vorhanden, Schwert bzw. Waffe. Rückseite und Innenseiten prüfen: Löcher mit Haut oder Stoff schließen (wie bein.py bzw. riemen.py), Werkzeug loecher.py.
3. **Skelett und Gewichte**: dasselbe Skelett wie die Ritterin mit **denselben Knochennamen** (hips, spine, chest, brustL/R, neck, head, clav, upperarm, forearm, hand, faustL, schild, thigh, shin, foot, wingL1/2, wingR1/2, haarN_M, rockN_M). Dann laufen spielerin.gd, fussik.gd, wippe.gd und SpringBoneSimulator ohne Änderung. Knochen auf ihre Proportionen verschieben und die Gewichte automatisch setzen, danach von Hand nachbessern (Achseln, Hüfte, Knie).
4. **Animationen übernehmen**: alle Aktionen der Ritterin (idle, laufen, rennen, springen, fliegen, attack1-3, block, blockhit, hit, spezial, fluegel, Ult usw.) per NLA auf das neue Skelett kopieren. Gleiche Namen, also direkt übertragbar. Prüfen, dass Schwert und Schild in der Hand bleiben.
5. **Schild**: schild.glb einsetzen, auf Ritterin-Schildgröße skalieren, an den Knochen „schild“ hängen wie in bau/schild.py. Neu einfärben:
   - „Matal“ → schwarzviolettes Metall (z. B. Basisfarbe #2a1638, metallic 0,85, rough 0,35) mit dunkelgoldenen Kanten und Verzierungen (#8a6a2e) wie an ihrer Rüstung.
   - „Wood“ → dunkles, fast schwarzes Holz mit violettem Stich (#241a26, rough 0,7).
   - Vorhandene Texturen behalten (Normal/Rauheit) und nur die Farbe umfärben (Farbton verschieben, abdunkeln), damit es zu ihrer Textur passt. Vergleichsbild rendern.
6. **Export** als work/daemon.glb → lost-knight-duell/Spiel/modelle/daemon.glb, dann Godot `--headless --import`.
7. **Im Spiel testen**: im Trainingsmodus eine Auswahl „Ritterin / Dämonin“ (oder Umschalttaste) einbauen, damit der Nutzer sie ausprobieren kann. spielerin.gd lädt bisher fest `res://modelle/ritterin.glb`, das zu einer Variable `modell_pfad` machen. Ult-Körper (UltKoerper/UltRest) gibt es bei ihr noch nicht: ult.gd muss damit klarkommen, also den Wechsel überspringen, wenn die Knoten fehlen. Testbilder vorn, Seite und hinten beim Stehen, Laufen, Hieb, Block, E, Flug.

### Danach (spätere Schritte, Nutzer sagt Details)
8. **Extra-Attacken** für das Duell: Nutzer beschreibt sie später.
9. **Mehrspieler**: „Lobby erstellen“ zeigt einen Code, der andere gibt den Code ein → Match. **5 Runden**, wer mehr Runden gewinnt, gewinnt das Spiel. Gegnerische Lebensleiste rechts im HUD.
   - Übers Internet braucht es einen Vermittler: z. B. Godot WebRTC mit kleinem Signalisierungsserver oder ENet mit Relay. Für einen Code ohne eigenen Server eventuell einen kostenlosen Dienst. Vorher mit dem Nutzer klären (Kosten, ob nur im Heimnetz).
   - Treffer zwischen Spielern: `treffer(aus, schaden)` existiert schon, Hiebe müssen statt der Gruppe „gegner“ auch die andere Spielfigur finden (Gruppe „gegner“ für die Gegnerfigur setzen und `lebt()`/`treffer()` bereitstellen).
   - Ult-Ladung im Duell: durch Schaden statt durch Kills (z. B. 100 Schaden ausgeteilt = voll).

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
