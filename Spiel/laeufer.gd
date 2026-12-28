extends CharacterBody3D
## Gemeinsame Grundlage fuer alle, die laufen: Der Koerper schwebt knapp ueber dem
## Boden und tastet ihn mit Strahlen ab. So bleibt an Treppenkanten nichts haengen.

const TRITT := 0.44 # so hohe Stufen werden einfach ueberstiegen
const TASTER := [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]

var boden := false
var boden_y := 0.0
var absprung := 0.0
var folge := 16.0 # wie schnell der Koerper der Bodenhoehe folgt
var schwerkraft: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _form(radius: float, hoehe: float, unten: float = TRITT) -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	var k := CapsuleShape3D.new()
	k.radius = radius
	k.height = hoehe - unten
	var f := CollisionShape3D.new()
	f.shape = k
	f.position.y = (hoehe + unten) * 0.5
	add_child(f)

func strahl(von: Vector3, nach: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(von, nach, 1))

func boden_tasten(delta: float) -> void:
	absprung = maxf(0.0, absprung - delta)
	if absprung > 0.0 or (not boden and velocity.y > 0.1):
		boden = false
		return
	# In der Luft zaehlt nur echter Kontakt, am Boden folgt der Koerper auch Stufen abwaerts
	var tief := TRITT + 0.04 if boden else maxf(0.03, -velocity.y * delta + 0.01)
	var summe := 0.0
	var n := 0
	var p := global_position
	for t: Vector2 in TASTER:
		var o := p + Vector3(t.x, 0, t.y) * 0.2
		var h := strahl(o + Vector3.UP * 0.75, o + Vector3.DOWN * tief)
		if h and h.normal.y > 0.5 and h.position.y < p.y + TRITT:
			summe += h.position.y
			n += 1
	boden = n > 0
	if boden:
		boden_y = summe / n

## Nach dem Setzen von velocity.x/z aufrufen
func laufen(delta: float) -> void:
	boden_tasten(delta)
	if boden:
		velocity.y = clampf((boden_y - global_position.y) * folge, -folge * 0.44, folge * 0.44)
	move_and_slide()
