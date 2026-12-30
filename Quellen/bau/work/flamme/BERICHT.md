# Flammenschuetzin – Bericht Blender-Kette (Stand 30.12. 04:15, zweiter Skin ohne Top/Hose)

Ergebnis: `Quellen/bau/work/flamme/flamme.glb` (44,8 MB) und `Quellen/bau/work/flamme/flamme_stoff.json`.
Kette (Quellen/bau, alles neu und nicht committet): flamme_basis -> flamme_mess -> flamme_teile -> flamme_rig -> flamme_aermel -> flamme_bogen -> flamme_anim -> flamme_ult -> flamme_wippe -> flamme_export.
Hilfen: flamme_masse (Masse, wird importiert), flamme_render (Eevee-Ansichten), flamme_tafel, flamme_kontakt, flamme_bild, flamme_raster, flamme_schnitte, flamme_punkte, flamme_glb_pruefen (glb ohne Blender pruefen), flamme_glb_import (Rueckimport).
Wegwerf-Diagnosen liegen in work/flamme/diagnose/ (nicht committen).

## Knoten in der glb
| Knoten | Punkte | Material | Rolle |
|---|---|---|---|
| Flamme | 181795 | tripo_material_889c75c6-2857-4abe-90d7-0b52dd157ced (Color/NormalGL/ORM 2048) | Koerper mit Kimono, Haare, Rock, linke Faust (koerper) |
| AermelR, AermelL | je 5968 | Aermel (Bild Aermel_Stoff) | Unteraermel + Tuch (huelle) |
| HandR | 3009 | tripo | offene rechte Hand, 100 % handR |
| ZugR | 2579 | tripo | Zugfaust, Knochen zugR (Kind von handR, gleiche Ruhelage) |
| Bogen | 3938 | tripo | eigener Bogen (bogen.gd findet "Bogen") |
| Sehne | 152 | Sehne | Enden an bogen_o2/bogen_u2, Mitte am Knochen sehne |
| Pfeil | 84 | Pfeil_Schaft, Pfeil_Feder, Pfeil_Spitze | Knochen pfeil (Kind von handR), 0,85 m |
| UltKoerper | 65193 | Haut_Ult (COLOR_0 = Hautschattierung) | Ult-Koerper, nur Haut (Top, Hose, Knopf entfernt) |
| UltRest | 96673 | tripo | Kopf, Haare mit Schmuck, linke Faust, Armringe, Fuesse mit Geta |

## Skelett (279 Knochen)
root, hips, spine, chest, neck, head, clavR/L, upperarmR/L, forearmR/L, handR/L, thighR/L, shinR/L, footR/L;
zugR + pfeil (Kinder von handR); bogen (Kind von handL) mit bogen_o1/o2, bogen_u1/u2, sehne; brustR/brustL (Kinder von chest, wippe.gd);
wingR1/wingL1 (Kind von upperarm), wingR2/wingL2 (Kind von wing<S>1); Ketten haar (53), rock0..15_0/1 (32), wingR/L<i>_<j> (je 8 x 10, Kinder von root).
Haar-, Rock- und Tuchknochen sind nicht animiert (in allen Animationen Ruhewerte, wie bei der Daemonin).

## Animationen (34, 120 fps gebacken)
idle 3.0 s, bogen_idle 3.0, walk 1.0, run 0.60, air 1.0, fly 1.15, glide 2.4, flug_spannen 0.60, spannen_oben/mitte/unten je 0.60, schuss 0.45, nachlegen 0.25, x_spannen 0.80,
dash_zurueck 0.35, dash_links/rechts/vor je 0.358, dash_salto 0.458, hit 0.417, death 1.7, landung 0.45, sturz 1.6, aufprall 1.0, ult_bogen 5.6, ult 5.6 (= ult_bogen), ult_schuss 0.60,
fluegel 2.0 (nur wing<S>1/2), block 2.0, blockhit 0.417, attack1 0.742, attack2 0.717, attack3 1.0, spezial 2.15.

## Einbindung
FIGUREN-Vorschlag:
    "flamme": {"name": "Flammenschützin", "modell": "res://modelle/flamme.glb", "waffe": "bogen",
        "koerper": "Flamme", "huelle": ["AermelR", "AermelL"], "haut_schatten": true,
        "x": "feuer", "ton": "feuer", "rock_wind": true, "bein_kapsel": 0.085, ... (Farben wie bisher; klinge_* nur falls der Code sie braucht)}
- HandR/ZugR: beim Spannen bzw. solange die Sehne gehalten wird ZugR sichtbar und HandR aus, sonst umgekehrt. Beide bleiben auch in der Ult sichtbar (sie sind ihre rechte Hand).
- Bogen: die Wurfarme biegen sich nur in den Animationen (bogen_o*/u*). Die Stab-Sehnen in bogen.gd (OBEN 0.66/STAND 0.17) passen nicht zu diesem Bogen:
  Kerben im Knochenraum von "bogen" bei (-0.1417, +-0.705, 0.0323), Sehnenmitte in Ruhe (-0.1417, 0, 0.0323), Abstand Griff-Sehne 0.145 m (Standhoehe ab Griffvorderseite 0.136 m).
  Entweder Endpunkte aus dem Knochen bogen rechnen und die Modell-Sehne ausblenden, oder den Knochen sehne auf _sehne setzen (die Modell-Sehne folgt).
- Pfeil: Modellpfeil am Knochen pfeil, Kerbe im Raum von handR bei (-0.057, 0.001, 0.022). Die Animationen blenden ihn per Skalierung 0 aus (fly, glide, fluegel, sturz, nach dem Schuss).
  Zeigt bogen.gd seinen eigenen pfeil_hand, den Modellpfeil ausblenden.
- Aermel: umhang.gd nach flamme_stoff.json (je Seite CU 8 x CV 10, Reihe 0 starr am Knochen in "halt", Laengen je Spalte, kapseln_vorschlag).
  wing<S>1 Skalierung 1 -> 1.3 = Aermel offen (Flug), wing<S>2 Basis.y = d0.
- Ult: ult = ult_bogen (5.6 s, Schuss bei 5.0 s); ult_schuss (0.6 s) fuer einen fruehen Klick direkt anschneiden. Die 0.6 m Steigen kommen aus dem Code (die Animation hat nur die schwebende Beinhaltung).
- Zielen: die Zielanimationen zielen 40 Grad nach links (das Spiel dreht sie beim Zielen 40 Grad nach rechts).
- Ruhelage: Oberkoerper ~18 Grad verdreht (linke Schulter hinten), Huefte 15.9 Grad; die Animationen gleichen das aus.
- Hautglanz wie bei der Daemonin: ORM auf der Haut Rauheit 0.38/Metall 0, Haut_Ult 0.38.

## Offene Punkte
- HandR hat ueber dem Handgelenk eine aufgeweitete Manschette (im Kimono im Aermel verborgen, in der Ult sichtbar). Saubere Loesung im Rig-Schritt (HandR/ZugR kuerzen), danach Kette neu.
- Linke Faust: Manschette jetzt hautfarben, die Form (aufgeweitetes Aermelende) bleibt; am Handgelenk kleine Reste.
- Hals in der Ult: Die Farbstufe ist geglaettet. Die Form bleibt: Der MakeHuman-Hals ist hinten und seitlich 1-3 cm dicker als ihr Hals (leichter Kragenwulst),
  und ihre untere Halskante bleibt ausgefranst. Abhilfe waere, den MH-Hals an ihren Hals anzupassen, sauber zu schneiden und die Gewichte zu uebergeben (groesserer Aufwand).
- Nacken in starken Ult-Posen (ult 268-536, ult_bogen): Hinter dem Hals dehnen sich helle Flaechen faecherartig. Das kommt aus dem Originalmodell:
  Nackenhaut und Kragenreste haengen an den Haarknochen haar8_0 und haar1_0. Nur nah von der Seite oder von hinten sichtbar. Abhilfe waeren neue Nackengewichte im Rig-Schritt.
- Hautberuehrung in Leiste und Innenschenkeln (siehe Abschnitt Zweiter Skin), bei starker Hueftbeugung bis 9 mm.
- ult_aus im FIGUREN-Eintrag entfaellt (die Materialien gibt es nicht mehr; ein alter Eintrag schadet nicht).
- block/blockhit sind Platzhalter (Bogen quer vor dem Gesicht); bogen_idle haelt den Bogen schraeg vor dem Koerper.
- Sehne/Pfeil in bogen.gd (siehe oben).
- Kontrollbilder flamme_bogen_1 und flamme_export_1 aus vorhandenen Renders zusammengesetzt (GPU war durch ein interaktives Blender belegt).
## Kontrollbilder (~/Bilder/Lost-Knight-Duell Bogenschuetzinnen/)
flamme_teile_1_markierung, flamme_rig_1_skelett, flamme_rig_2_ansichten, flamme_rig_3_ohne_textur, flamme_bogen_1_bogen (neu, gebogener Bogen), flamme_bogen_2_haende,
flamme_anim_1_bewegung, flamme_anim_2_zielen, flamme_anim_3_dash_treffer, flamme_anim_4_ult, flamme_export_1_glb_posen (neu: Rueckimport der glb, 120 fps, nur bekleidet).
Veraltet: flamme_ult_1_ansichten, flamme_ult_2_posen, flamme_ult_3_nah und flamme_wippe_1_ausgelenkt zeigen noch den alten Ult-Koerper mit Top und Hose.
Auf Wunsch keine neuen Bilder vom unbekleideten Ult-Koerper.

## Zweiter Skin: Ult-Koerper ohne Top und Hose (30.12., ~04:15)
Geaendert (nur Quellen/bau/flamme_*.py und work/flamme/):
- `flamme_ult.py`, neuer Schalter `OHNE_STOFF=True`: Top, Hose und Knopf werden wie bisher gebaut und nach dem Join ganz aus UltKoerper geloescht
  (22283 Flaechen, Materialien Stoff_Top/Stoff_Hose/Knopf entfernt). UltKoerper hat nur noch Haut_Ult, 65193 Punkte.
  Die Haut darunter war nie veraendert (MIT_KLEIDUNG=False, der Stoff wurde ueber die Haut geschoben, nicht umgekehrt): Lage identisch zur alten Haut (max. Abweichung 0).
  Pruefung: 1 Teil, 5 offene Randschleifen nur an den Naehten (Hals 200, Handgelenke 2 x 104, Knoechel 2 x 96), 0 nicht-mannigfaltige Kanten, 0 lose Punkte/Kanten, 0 entartete Flaechen.
  Hautschattierung (Vertexfarbe Farbe, gleicher Ablauf wie haut_schatten.py) neu gerechnet, Rauheit Haut_Ult 0,38 im Export.
- `flamme_ult.py`, linke Faust (UltRest): die weisse Manschette (130 Punkte, 386 Flaechen) zeigt auf einen Hauttexel der Hand (0,882/0,718/0,671).
- `flamme_ult.py`, Hals: 149 Flaechen ihres Halses mit Kragenschatten in der Textur (dunkelrot/grau) zeigen auf einen Hauttexel des Halses (0,729/0,494/0,451);
  der MakeHuman-Hals nimmt an der Naht ihre Halsfarbe an und laeuft ueber 7 cm aus (nur abdunkeln, bis 35 %). Abweichung der Albedo an der Naht 0,27 -> 0,07.
- `flamme_ult.py`, UltRest: 335 helle Kragensplitter am Hals (in Ult- und Spannposen ueber 1,8-fach gedehnt) und 532 lose Kanten entfernt (gehen ohnehin nicht ins glb). UltRest 82498 Punkte.
- `flamme_render.py`: Haut_Ult zeigt in den Bildern die Vertexfarbe wie im Spiel (Name des Farbattributs wird gesucht, auch fuer den glb-Rueckimport).
- `flamme_wippe.py` und `flamme_export.py` unveraendert, neu gelaufen.
Kette fuer den Ult-Koerper: flamme_anim.blend -> flamme_ult.py -> flamme_ult.blend -> flamme_wippe.py -> flamme_wippe.blend -> flamme_export.py -> flamme.glb.

Export `work/flamme/flamme.glb` (44,8 MB, ueber /tmp/opencode/flamme_tmp.glb und mv -f), geprueft:
- flamme_glb_pruefen.py: 10 Netzknoten mit denselben Namen, 34 Animationen, Koerper (UltKoerper) 65193 Punkte, nur Haut_Ult, COLOR_0; keine Stoff-Materialien mehr.
- Haut_Ult Rauheit 0,38, Metall 0; Haut im ORM wie bisher 0,38.
- Rueckimport (120 fps): in allen Netzen hoechstens 4 Einfluesse je Punkt. Posen glb gegen Quelle (15 Posen, auch ult 0-672): UltKoerper im Mittel <= 0,06 mm
  (einzelne Punkte bis 9 mm, Grenze von 4 Einfluessen), UltRest exakt gleich; Farbe -> COLOR_0 im Mittel 0,0016 Abweichung.
- Kontrollbild nur bekleidet: flamme_export_1_glb_posen (idle, walk, spannen_mitte, fly, dash_salto, death aus dem Rueckimport).

Durchstiche: Stoff gibt es keinen mehr, also kein Durchstechen durch die Hose. Die Haut beruehrt sich selbst nur in Falten. Im frueher bedeckten Bereich sind das
Leiste und Innenschenkel: in Ruhe und idle 1-2 mm tief (hoechstens 4-7 mm), bei starker Hueftbeugung (dash_salto, run) Oberschenkel in den Unterbauch bis 9 mm.
Das ist dieselbe Groessenordnung wie an Stellen, die schon vorher sichtbar waren (Achseln, Ellbogen, Knie, oberes Ende der Pofalte: 4-10 mm).
Die Innenschenkel liegen bis z ~0,86 aneinander.

## Punkt 2 (Brustwarzen, Scham, Pofalte): wo er ansetzt
Nicht gemacht, uebernimmt die Hauptsitzung.
- Skript: neuer Schritt `Quellen/bau/flamme_unterleib.py` zwischen flamme_wippe.py und flamme_export.py. Liest work/flamme/flamme_wippe.blend und schreibt
  work/flamme/flamme_unterleib.blend. In flamme_export.py Zeile 6 dann `flamme_unterleib.blend` statt `flamme_wippe.blend` oeffnen.
  Er muss nach flamme_wippe.py laufen, weil die Brustgruppen brustL/brustR die Warzen finden. Er muss nach flamme_ult.py laufen, weil er die fertige Vertexfarbe Farbe multipliziert.
- Vorlage: daemon_unterleib.py Schritt 0 (Zeilen 82-149: uk_lesen, zentren, kante und Verfeinern, Warzen, Scham) laeuft fast unveraendert auf UltKoerper.
  Pofalte: Die Form ist schon die des Ult-Koerpers (MakeHuman). Hier wird nichts auf eine andere Flaeche projiziert, darum braucht es die SPO-Maske (Zeilen 197-204) nicht.
  Zu uebernehmen ist nur das weiche Mischen der Gewichte beider Backen (Zeilen 247-255). Es laeuft auf den eigenen Gewichten von UltKoerper
  (WM aus den Gruppen, 40 Runden ueber die Kanten von UltKoerper, danach die 4 groessten Gewichte normiert).
  Die Schattierung der Falte (Umgebungsverdeckung, dazu "Gesaess unten waermer") ist schon in flamme_ult.py, Block "Hautschattierung als Vertexfarben", derselbe Code wie haut_schatten.py.
- Flaechen und Material: nur UltKoerper, Material Haut_Ult (Index 0, einziges Material), 65193 Punkte. Farbattribut "Farbe" (Punkt, FLOAT_COLOR): nur multiplizieren, Werte <= 1.
  Im Spiel setzt ult.gd farbe_an = 1 (Albedo = Haut_Ult x Farbe). Kein neues Material.
- Masse (Blender, Blick nach -Y, ihre rechte Seite -X):
  - Brustspitzen (Methode zentren): L Index 9120 bei (0,1532, -0,1338, 1,286), Normale (0,482, -0,871, -0,098); R Index 19830 bei (-0,053, -0,1981, 1,286), Normale (0,097, -0,992, -0,081).
    brust>0,5: 1432 / 1443 Punkte. Kantenlaenge dort 1,35-1,38 mm, also kein Verfeinern noetig (Schwelle 1,9 mm). Der Oberkoerper ist ~18 Grad verdreht (linke Schulter hinten).
  - Schritt (Methode zentren): Index 64450 bei (-0,0012, -0,0427, 0,8626). Kantenlaenge 4,9 mm, die Vorlage verfeinert dort mit 2 Schnitten im Umkreis von 4,2 cm.
  - Becken: thighR (-0,085, -0,070, 0,945), thighL (0,090, -0,020, 0,945), hips (0, -0,045, 1,010). Mitte M0 (0,0025, -0,045), Drehung Y0 15,95 Grad, Breite 0,182 m.
    Daemonin zum Vergleich: Y0 25,11 Grad, Breite 0,1767 m, Hueftgelenk z 0,99.
  - Pofalte-Rahmen umgerechnet: Bei der Daemonin ist PC genau ihre Beckenmitte M0 und PW = -(Y0 - 4,1 Grad) = -21 Grad.
    Fuer die Flammenschuetzin: PC = (0,0025, -0,045), PW = -11,8 Grad, quer x 1,030, Hoehe x 0,9545.
    wW: |u| < 0,0618 (weich 0,031), z 0,745-1,040 (weich 0,038/0,029), v > -0,082 (weich 0,031). Die SPO-Maske waere |u| < 0,0515, z 0,725-1,031, v > -0,021.
    Gemessene Falte: am tiefsten bei z 0,79-0,85 (7-9 cm), oberes Ende bei z ~0,88-0,91. Bei der Daemonin 0,91-0,94, umgerechnet 0,87-0,90.

## Unter dem Rock (30.12. abends, ~18:25)
Der Klumpen unter dem Rock ist ersetzt durch einen natuerlichen Po aus dem Ult-Koerper, ohne Hose. Dazu kommt eine rote Rock-Innenseite.
- Kette: ... -> flamme_unterleib.py -> **flamme_unterrock.py** -> flamme_export.py. Der Export liest jetzt `flamme_unterrock.blend` (Zeile 6).
  Aufruf: `blender -b -Y --python flamme_unterrock.py -- <work/flamme>`; mit `--debug` faerbt er die wegfallenden Flaechen nur ein und speichert nach /tmp/opencode/ur_debug.blend.
- Was wegfaellt: 17257 Flaechen im Netz Flamme.
  - Der "Boden" des Rocks (als Rock markiert, hing an den Rock-Knochen): alles, was mehr als 2,5 cm (am Bund 1,5 cm) innerhalb der Rock-Aussenflaeche liegt.
  - Rumpf unter dem Bund.
  - Beine oberhalb des Strumpfbands. Geschnitten wird je Bein 3 mm unter der Grenze Haut/Band aus der Textur; der weisse Rand und der rote Streifen bleiben ganz.
- Neue Haut (Material Haut_Ult, Etikett lab 14): 10521 Punkte und 10293 Flaechen aus dem UltKoerper mit Punkt 2 (Pofalte, stilisierter Schritt wie im zweiten Skin), z 0,749-1,10.
  - Wo die Oberschenkel in Ruhe zu sehen sind, liegt sie auf der alten Flaeche: 0,8 mm darunter, unter dem Band 1,5 mm.
  - Unter Rock und Obi haelt sie mindestens 6 bzw. 3 mm Abstand. Die dafuer noetige Verschiebung nach innen ist weich (aufgeweitet, geglaettet, klingt ueber einige cm aus).
    Vorher folgte sie Punkt fuer Punkt den Falten von Rock und Obi; die Dellen wirkten im Spiel wie dunkle Flecken, am Bund wie ein Knick.
  - Gewichte vom UltKoerper, am Band und am Obi weich in die des Netzes uebergehend, hoechstens 4 Einfluesse. Rock-Knochen und zweiter Skin sind unveraendert.
- Farbe (30.12. abends korrigiert): genau die Vertexfarbe "Farbe" des UltKoerpers, Material Haut_Ult wie dort (im glb COLOR_0, alte Punkte weiss, also unveraendert).
  Die fruehere Angleichung an die Texturhaut (Grundton 0,61/0,43/0,44 und oertliche Korrektur) wirkte im Spiel orange und fleckig; sie ist entfernt.
  Albedo median 0,847/0,517/0,412, gleich wie am UltKoerper.
- Rock_Innen (Etikett lab 15): umgedrehte Kopie der Rockflaechen 1 mm innen, 23091 Flaechen und 1788 Randflaechen zur Aussenseite. Dieselben Gewichte.
  Rot linear 0,199/0,009/0,016 (Rockrot x 0,95), Rauheit 0,65, Backface Culling, zum Bund hin etwas dunkler.
- Netzgroessen und Export:
  - Flamme: 158889 Punkte und 295397 Flaechen (vorher 143149 und 277081). Materialien tripo / Haut_Ult / Rock_Innen.
  - flamme.glb: 48,3 MB, 34 Animationen, 279 Knochen. Darin Flamme mit 200188 Punkten und COLOR_0.
- Pruefung:
  - Strahltest in Ruhe, alt gegen neu, Rueckseiten wie im Spiel (`diagnose/flamme_ur_d9.py`): Haut sticht durch den Rock bei 0 von 24480 Strahlen (Zwischenstaende vorher 1843 und 5).
  - Kontrollbild `flamme_unterrock_1_wind_hinten.jpg`: Rock 80 Grad hochgeweht, von hinten und schraeg hinten, vorher und nachher.
  - Kontrollbild `flamme_unterrock_2_farbe.jpg`: Farbe wie der zweite Skin, Rock hochgeweht, hinten und schraeg hinten, daneben der UltKoerper zum Vergleich.
  - `flamme_render.py` kann neu: Cycles, Rock-Knochen von Hand (wind/bausch), Teile ausblenden ("maske") und Rueckseiten wie im Spiel.
- Nachbesserung (30.12. ~19:30, Hauptsitzung): Der erste Wurf war im Spiel dellig: an beiden Pobacken Spiral-Dellen und flache Finnen, vorn im Schritt ein haengender Hautlappen, dazu helle Rueschen- und Stoffreste.
  - Ursache: Der alte Schritt 6b schob die Haut entlang der Ult-Normalen mit 10 Durchgaengen und Waermeverteilung. Dabei wurden auch Reste des alten Klumpens und der Rueschen als "Huelle" behandelt; die Verschiebung folgte den Falten und erzeugte Dellen, Spiralen und Finnen (bis ~9 cm).
  - Jetzt: Der helle Rueschenrest (258 Rock-/Rumpf-Flaechen: warme Creme-Bruchstuecke vorn und graue Innenseiten-Reste rechts) faellt mit weg (Etikett lab 14 bleibt unveraendert). Fuer die neue Haut wird nur die von aussen sichtbare Huelle (Rock, Rumpf/Obi) verwendet. Je Hautpunkt ein waagerechter Strahl von aussen zur Hueftachse; liegt die Haut ausserhalb der ersten passenden sichtbaren Flaeche (Normale zur Achse, Tiefe <= 2,2 cm), wird sie nur radial in der XY-Ebene dahinter gezogen: 6 mm hinter Rock, 3,3 mm hinter Rumpf/Obi. Die noetige Tiefe wird mit 24 Glaettungsschritten weich verteilt (max 26,4 mm am Obi, vorn max 22,2 mm, hinten max 11,8 mm); Hoehe und Winkel bleiben, das Strumpfband bleibt fest.
  - Netz Flamme danach: 158604 Punkte, 295008 Flaechen; Rock_Innen 22865 Flaechen. flamme.glb neu exportiert (48,3 MB), Godot-Import und test_flamme.gd gruen.
  - Im Spiel geprueft: sprint_bild.sh flamme (7 Bilder), dash_bild.sh flamme (17), zustand_bild.sh flamme (Eis/Feuer). Pobacken und Hueften sind rund und glatt, keine Dellen/Finnen, kein Lappen, keine hellen Reste; beim Sprinten und in den Dashes kein Durchstich sichtbar.
  - Kontrollbilder: /tmp/opencode/ur_new/m_*.png (Blender), /tmp/opencode/sprint_bild/sprint_flamme.jpg und zooms.
- Offene Punkte:
  1. Erledigt (30.12. ~19:30): weisser Rueschenrest und graue Stoffreste sind entfernt (siehe Nachbesserung).
  2. Innen am linken Oberschenkel ist zwischen Strumpfband-Schnitt und neuer Haut eine kleine Luecke. Von vorn unten sieht man sie als dunklen Schlitz.
  3. Erledigt (30.12. abends): Farbe wie UltKoerper, Dellen unter Rock und Obi geglaettet; Dellen endgueltig weg (Nachbesserung).
  4. Am statischen Rock-Oberteil (Bund) gibt es bei hochgewehtem Rock an der Innenseite zackige, dunkle Raender.
  5. Erledigt (30.12. ~19:30): rechte Seite sauber, die Haut wird dort radial hinter den Rock gezogen; Seitenansicht in Ruhe und Sprint geprueft.
  6. Erledigt (30.12. ~19:30): im Spiel in Sprint (7), Dash (17) und Eis/Feuer-Ult geprueft, kein sichtbarer Durchstich.
