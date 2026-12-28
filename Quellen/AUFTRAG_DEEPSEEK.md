# Arbeitsauftrag für DeepSeek: Dämonenkönigin, Ult ohne Top und Hose

Stand 28.12.2026 (nachts aktualisiert). Alles andere an der Ult ist fertig und läuft im Spiel (Claude): violette Effekte, Risse in der Rüstung, Zerspringen, Rückkehr der Rüstung von unten nach oben, Glanz auf der Haut. Die Fassung **ohne Top und Hose** gibt es inzwischen als Hauptfassung: Der Körper ist nackt, Brüste und Po sind rund und glatt, **ohne Warzen** und **ohne ausgearbeitete Scham** (so vom Nutzer entschieden).
Offen und nur noch optional: die anatomischen Details (Warzenhöfe/Brustwarzen, Schamlippen/Schamspalte) ausarbeiten. Diesen Teil übernimmt Claude nicht (nur für den privaten Gebrauch, Nutzerentscheidung).

## 1. Ausgangslage

| Was | Wo |
|---|---|
| Projekt | `/var/home/cornichon/Downloads/lost-knight-duell` |
| Bauskripte | `Quellen/bau/` (Arbeitsstände in `Quellen/bau/work/`, nicht im git) |
| Ult-Körper bauen | `Quellen/bau/daemon_ult.py` → `work/daemon_ult.blend` |
| Export | `Quellen/bau/daemon_export.py` → `work/daemon.glb` → `Spiel/modelle/daemon.glb` |
| Vorlage (Ritterin, gleiche Technik) | `/var/home/cornichon/Downloads/minigame/Quellen/bau/ult_detail.py`, Abschnitt „Detail direkt in die Koerperhaut modelliert“ (Zeilen 173–231: `glatt`, `nah`, `faerbe`, Vertexfarben) |
| Spiel-Schalter | `Spiel/spielerin.gd`, Konstante `FIGUREN`, Eintrag `"daemon"`, Schlüssel `"ult_aus"` |

Blender (Flatpak, sieht nur freigegebene Ordner, immer absolute Pfade):
```
flatpak run --filesystem=/var/home/cornichon/Downloads --filesystem=/tmp/opencode --env=PYTHONDONTWRITEBYTECODE=1 org.blender.Blender -b --python-exit-code 1 --python <Skript> -- /var/home/cornichon/Downloads/lost-knight-duell/Quellen/bau/work
```

## 2. Inhalt von `work/daemon_ult.blend`

- Koordinaten: Blender, Z oben, Blick nach −Y, Meter, Füße bei z = 0, Scheitel 1,75 m. Ruhehaltung = Haltung des Ausgangsmodells (alle NLA-Spuren stumm schalten, Pose zurücksetzen).
- `Skelett` (Armature): 343 Knochen. Wichtig hier: `hips`, `spine`, `chest`, `neck`, `thighR/L`, `upperarmR/L`. Es gibt **keine** Knochen `brustL/brustR` (bei der Ritterin für `wippe.gd`). Wenn gewünscht, wie in `ult_detail.py` Zeilen 232–249 anlegen; `Spiel/wippe.gd` findet sie dann automatisch.
- `UltKoerper`: ein Mesh, Kind von `Skelett`, Armature-Modifier, Vertex-Gruppen mit denselben Knochennamen. Materialplätze:
  - `Haut_Ult` (Körper, MakeHuman CC0, an ihr Skelett angepasst)
  - `Stoff_Top`, `Stoff_Hose`, `Knopf` (dunkelviolette Kleidung)
- `UltRest`: von ihr übernommen (Kopf, Haare, Hörner, Handschuhe, Stiefel, Schwert). **Nicht ändern.**
- `Daemonin`, `Innenhaut`, `Hueftstoff`, `Schild`, `UmhangR/L`, `HandL`, `FaustL`: normale Figur. **Nicht ändern.**

Wichtig: Mit `MIT_KLEIDUNG=True` (Standard) entfernt `daemon_ult.py` die Haut unter Top und Hose, damit sie nicht durchsticht. Für die Fassung ohne Kleidung muss die Haut vollständig bleiben:
`MIT_KLEIDUNG=False` ist in `daemon_ult.py` inzwischen Standard; **nicht ändern**. Top, Hose, Knopf bleiben als Materialien im Mesh und werden im Spiel per `ult_aus` ausgeblendet. Die Haut ist bereits vollständig und rund (Brüste/Po).

Der aktuelle Stand von `work/daemon_ult.blend` (mit Kleidung) ist in `Quellen/bau/bak/v2/daemon_ult.blend` gesichert. `daemon_ult.py` überschreibt `work/daemon_ult.blend`; für den Rückweg die Sicherung zurückkopieren.

## 2a. Maße der Originalfigur (Vorgabe des Nutzers, Stand 28.12.2026)

Die Fassung ohne Top und Hose soll **Brüste, Po und Scheide** ausgearbeitet haben (soweit in der MakeHuman-Haut nicht vorhanden), und alle Körperteile müssen **dieselben Maße wie die Originalfigur** haben. Grundlage ist `work/daemon_ult.blend`: Der MakeHuman-Körper ist an ihr Skelett angepasst; `BRUST,PO=0.8,0.5`, die Rumpf-Formung (`rumpf`) und die übrigen Werte in `daemon_ult.py` **nicht ändern**, sonst stimmen die Maße nicht mehr.

Gemessen in `work/daemon_ult.blend` (Meter, X links/rechts, Y vorn ist negativ, Z oben):

| Teil | Wert |
|---|---|
| Gesamtfigur `Daemonin` | z 0 bis 1,796 (mit Hörnern), Haltung = Ruhehaltung |
| `UltKoerper` | 70.038 Punkte; z 0,165 bis 1,501; x −0,306 bis 0,251; y −0,370 bis 0,031 |
| `Haut_Ult` | z 0,165 bis 1,501, 46.792 Punkte, 0,873 m² Fläche |
| `Stoff_Top` | z 1,139 bis 1,447, x −0,148 bis 0,200, y −0,325 bis 0,012 (Brust vorn bei y ≈ −0,325, z ≈ 1,29–1,31) |
| `Stoff_Hose` | z 0,779 bis 1,116, x −0,195 bis 0,200, y −0,365 bis 0,031 (Po/Gesäß hinten y ≈ 0,03, Hüfte z ≈ 0,90–0,95) |
| `Knopf` | z 1,074 bis 1,091 |

Prüfung der Maße: Die aktuellen Maße stehen in der Tabelle oben noch vom früheren Stand (mit Kleidung, BRUST 1.8). Maßgeblich ist jetzt `work/daemon_ult.blend` mit `BRUST,PO=0.8,0.5`; vor der Detailarbeit die Maße dort neu messen und nicht verändern, außer den auszuarbeitenden Formen an Brust und Scham.

## 3. Aufgabe

Neues Skript `Quellen/bau/daemon_ult_detail.py`:

1. `work/daemon_ult.blend` öffnen (gebaut mit `MIT_KLEIDUNG=False`).
2. Nur die Flächen von `UltKoerper` mit Material `Haut_Ult` bearbeiten: Brüste (Brustwarzen und Warzenhöfe), Po (Gesäßfalte) und Scheide (Schamlippen, Schamspalte) als Formen in die Haut modellieren, so wie bei der Ritterin (`ult_detail.py` Zeilen 173–231 als Vorlage, dort Schritt für Schritt kommentiert: feinere Auflösung rund um die Stellen, `glatt()`, Verschieben entlang der Normale, Farben über `faerbe()`). Vorher prüfen, was die MakeHuman-Haut an diesen Stellen schon mitbringt, und nur ergänzen, was fehlt. Formen weich mit der Umgebung verschmelzen, keine Löcher, keine doppelten Flächen. **Maße: siehe Abschnitt 2a.**
3. Farben nur über ein Vertexfarben-Attribut (Farbattribut, Punkt-Domäne, wie `faerbe()` in der Vorlage). Hautfarbe sonst Weiß (1,1,1) lassen, denn das Spiel multipliziert die Vertexfarbe mit der Materialfarbe (`farbe_an = 1` für `Haut_Ult` in `Spiel/ult.gd`).
   Wichtig: Am Ende `me.color_attributes.active_color` auf das Farbattribut setzen (z. B. `me.color_attributes.new(name='Farbe', type='FLOAT_COLOR', domain='POINT')`, dann `active_color = ca`), sonst exportiert `export_vertex_color='ACTIVE'` keine Farben.
4. Für alle neuen oder verschobenen Punkte gültige Gewichte setzen (von den nächsten Nachbarn übernehmen, normalisiert, höchstens 4 Knochen je Punkt).
5. Materialnamen, Objektnamen und die Eltern-Beziehung nicht ändern. `UltKoerper` sollte unter 80.000 Punkten bleiben.
6. Wieder als `work/daemon_ult.blend` speichern.

## 4. Einbinden ins Spiel

1. `daemon_export.py` exportiert Vertexfarben schon (`export_vertex_color='ACTIVE'`), dort ist nichts zu ändern.
2. Reihenfolge: `daemon_ult.py` (mit `MIT_KLEIDUNG=False`) → `daemon_ult_detail.py` → `daemon_export.py -- <work> <work>/daemon.glb` → nach `Spiel/modelle/daemon.glb` kopieren.
3. Godot importieren (im Ordner `Spiel`):
   `flatpak run --filesystem=/var/home/cornichon/Downloads/lost-knight-duell org.godotengine.Godot --headless --path . --import`
4. In `Spiel/spielerin.gd` im Eintrag `"daemon"` von `FIGUREN` setzen:
   `"ult_aus"` steht dort bereits auf `["Stoff_Top", "Stoff_Hose", "Knopf"]`. Nichts zu ändern.
5. Export der Spieldatei (im Ordner `Spiel`): `... --headless --export-release "Linux" ../Export/LostKnightDuell.x86_64`

## 5. Prüfen

- Im Spiel: Hauptmenü → „Figur: …“ bis „Dämonenkönigin“, Training, Taste Q. Zwischen 1,0 s und 4,6 s der Ult ist der Ult-Körper zu sehen.
- Keine Lücken am Übergang zu Hals, Handschuhen und Stiefeln (gehören zu `UltRest`). Von vorn, von der Seite und von hinten ansehen.
- Vor Grafiktests mit `nvidia-smi` prüfen, ob der Nutzer gerade spielt (4 GB Grafikspeicher).
- Danach: Backup nach `Quellen/bau/bak/vN`, Notiz in `PLAN.md`.