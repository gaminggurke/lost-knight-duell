extends RefCounted
## Grafikqualitaet: 0 niedrig, 1 mittel, 2 hoch, 3 ultra (Standard)

const DATEI := "user://einstellungen.cfg"
const NAMEN := ["Niedrig", "Mittel", "Hoch", "Ultra"]
const STUFEN := [
	{"bild": 0.67, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "ssao": false, "schatten": 0, "weich": 0, "glanz": true, "lod": 4.0, "ssr": false, "ssil": false},
	{"bild": 0.85, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "ssao": false, "schatten": 2048, "weich": 1, "glanz": true, "lod": 2.0, "ssr": false, "ssil": false},
	{"bild": 1.0, "msaa": Viewport.MSAA_2X, "fxaa": false, "ssao": true, "schatten": 4096, "weich": 2, "glanz": true, "lod": 1.0, "ssr": false, "ssil": false},
	{"bild": 1.0, "msaa": Viewport.MSAA_4X, "fxaa": false, "ssao": true, "schatten": 8192, "weich": 4, "glanz": true, "lod": 0.5, "ssr": true, "ssil": false},
]

static var stufe := 3
static var umwelt: Environment
static var sonne: DirectionalLight3D
static var fenster: Viewport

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
	if s.ssao:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if stufe == 3 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	sonne.shadow_enabled = s.schatten > 0
	if s.schatten > 0:
		RenderingServer.directional_shadow_atlas_set_size(s.schatten, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(s.weich)
