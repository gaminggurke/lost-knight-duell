extends RefCounted
## Grafikqualitaet: 0 niedrig, 1 mittel, 2 hoch, 3 ultra (Standard)
## Ultra und Hoch: Lichtschaechte (volumetrischer Nebel). Spiegelungen kommen aus der Reflexionssonde,
## Bildschirm-Spiegelungen (SSR) kosten viel und bringen auf den matten Ruinen fast nichts.

const DATEI := "user://einstellungen.cfg"
const NAMEN := ["Niedrig", "Mittel", "Hoch", "Ultra"]
const STUFEN := [
	{"bild": 0.67, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "ssao": false, "schatten": 0, "weich": 0, "glanz": true, "lod": 4.0, "ssr": false, "ssil": false, "nebel": false},
	{"bild": 0.85, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "ssao": false, "schatten": 2048, "weich": 1, "glanz": true, "lod": 2.0, "ssr": false, "ssil": false, "nebel": false},
	{"bild": 1.0, "msaa": Viewport.MSAA_2X, "fxaa": false, "ssao": true, "schatten": 4096, "weich": 2, "glanz": true, "lod": 1.0, "ssr": false, "ssil": false, "nebel": true},
	{"bild": 1.0, "msaa": Viewport.MSAA_4X, "fxaa": false, "ssao": true, "schatten": 4096, "weich": 3, "glanz": true, "lod": 1.0, "ssr": false, "ssil": false, "nebel": true},
]

static var stufe := 3
static var umwelt: Environment
static var sonne: DirectionalLight3D
static var fenster: Viewport
static var karte: Node3D # gesetzt in main.gd: auf Ultra bekommt die Karte ihre alten, unkomprimierten Texturen
static var _karten_alt := {} # Material -> {Texturplatz: komprimierte Textur}
static var _ultra_cache := {}
static var schatten_stufen := 4 # hoechstens so viele Mond-/Sonnenschatten-Stufen (Whitechapel: 2, die Gassen sind eng)

static func einrichten(f: Viewport, e: Environment, s: DirectionalLight3D) -> void:
	fenster = f
	umwelt = e
	sonne = s
	var c := ConfigFile.new()
	if c.load(DATEI) == OK:
		stufe = clampi(int(c.get_value("grafik", "stufe", 3)), 0, 3)
	anwenden()

static func setzen(n: int) -> void:
	stufe = clampi(n, 0, 3)
	anwenden()
	var c := ConfigFile.new()
	c.load(DATEI)
	c.set_value("grafik", "stufe", stufe)
	c.save(DATEI)

static func anwenden() -> void:
	var s: Dictionary = STUFEN[stufe]
	karten_texturen()
	fenster.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s.bild < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	fenster.scaling_3d_scale = s.bild
	fenster.msaa_3d = s.msaa
	fenster.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if s.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	fenster.mesh_lod_threshold = s.lod
	umwelt.ssao_enabled = s.ssao
	umwelt.glow_enabled = s.glanz
	umwelt.ssr_enabled = s.ssr
	umwelt.ssr_max_steps = 48
	umwelt.ssr_fade_in = 0.2
	umwelt.ssr_fade_out = 2.5
	umwelt.ssil_enabled = s.ssil
	umwelt.ssil_intensity = 0.7
	umwelt.volumetric_fog_enabled = s.nebel
	if s.ssao:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if stufe == 3 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	sonne.shadow_enabled = s.schatten > 0
	if s.schatten > 0:
		RenderingServer.directional_shadow_atlas_set_size(s.schatten, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(s.weich)
		# Weniger Schattenstufen auf Mittel: die Karte muss dann nur zweimal statt viermal fuer Schatten gezeichnet werden
		sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if stufe <= 1 or schatten_stufen <= 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
## Kartenwechsel: die alte Karte loslassen (sonst blieben ihre Materialien und Texturen im Speicher)
static func karte_weg() -> void:
	karte = null
	schatten_stufen = 4
	_karten_alt.clear()
	_ultra_cache.clear()

## Karten-Texturen: unter Ultra komprimiert (spart viel Grafikspeicher), auf Ultra die alten Originale
## aus res://modelle/ultra/ (gleiche Dateien mit den alten Importeinstellungen, ohne Komprimierung).
static func karten_texturen() -> void:
	if not is_instance_valid(karte):
		return
	var ultra := stufe == 3
	if _karten_alt.is_empty():
		for x: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
			if x.mesh == null:
				continue
			for i in x.mesh.get_surface_count():
				for m in [x.mesh.surface_get_material(i), x.get_surface_override_material(i)]:
					var b := m as BaseMaterial3D
					if b == null or _karten_alt.has(b):
						continue
					var plaetze := {}
					for t in BaseMaterial3D.TEXTURE_MAX:
						var tex := b.get_texture(t)
						if tex and tex.resource_path.begins_with("res://modelle/karte_") and ResourceLoader.exists(tex.resource_path.replace("res://modelle/", "res://modelle/ultra/")):
							plaetze[t] = tex
					_karten_alt[b] = plaetze
	for b in _karten_alt:
		var plaetze: Dictionary = _karten_alt[b]
		for t in plaetze:
			var tex: Texture2D = plaetze[t]
			if ultra:
				var p := tex.resource_path.replace("res://modelle/", "res://modelle/ultra/")
				if not _ultra_cache.has(p):
					_ultra_cache[p] = load(p)
				b.set_texture(t, _ultra_cache[p])
			else:
				b.set_texture(t, tex)
	if not ultra:
		_ultra_cache.clear() # Originale wieder freigeben
