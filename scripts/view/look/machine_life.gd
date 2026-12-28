extends RefCounted
## A machine that works looks like it: smoke from the ovens, sawdust, sparks, drops of water. View only.
## One particle node per machine, switched on and off; none is made for machines far from the hero.
const Fx := preload("res://scripts/view/look/fx.gd")
const NEAR := 24.0
const SMOKE := {"colour": Color(0.80, 0.80, 0.78, 0.55), "amount": 11, "size": 0.40, "speed": 0.9, "life": 2.4, "gravity": Vector3(0.25, 0.25, 0.0), "spread": 10.0, "top": true}
const DARK_SMOKE := {"colour": Color(0.42, 0.41, 0.40, 0.6), "amount": 10, "size": 0.34, "speed": 1.0, "life": 2.6, "gravity": Vector3(0.3, 0.25, 0.0), "spread": 10.0, "top": true}
const CHIPS := {"colour": Color(0.86, 0.68, 0.42, 1.0), "amount": 10, "size": 0.07, "speed": 1.9, "life": 0.7, "gravity": Vector3(0, -4.5, 0), "spread": 50.0, "top": false}
const SPARKS := {"colour": Color(1.0, 0.78, 0.32, 1.0), "amount": 8, "size": 0.05, "speed": 2.3, "life": 0.5, "gravity": Vector3(0, -5.0, 0), "spread": 60.0, "top": false}
const DROPS := {"colour": Color(0.55, 0.80, 0.95, 0.9), "amount": 6, "size": 0.06, "speed": 1.3, "life": 0.7, "gravity": Vector3(0, -4.0, 0), "spread": 40.0, "top": false}
const STONE := {"colour": Color(0.66, 0.65, 0.62, 1.0), "amount": 8, "size": 0.07, "speed": 1.6, "life": 0.7, "gravity": Vector3(0, -4.5, 0), "spread": 50.0, "top": false}
const LEAVES := {"colour": Color(0.62, 0.78, 0.38, 1.0), "amount": 5, "size": 0.07, "speed": 0.9, "life": 1.0, "gravity": Vector3(0, -1.5, 0), "spread": 50.0, "top": false}
const THREAD := {"colour": Color(0.93, 0.89, 0.78, 1.0), "amount": 5, "size": 0.05, "speed": 0.8, "life": 1.0, "gravity": Vector3(0, -1.2, 0), "spread": 60.0, "top": false}
const FUMES := {"colour": Color(0.93, 0.87, 0.45, 0.5), "amount": 9, "size": 0.36, "speed": 0.7, "life": 2.6, "gravity": Vector3(0.2, 0.2, 0.0), "spread": 16.0, "top": true}
const LOOKS := {
	"kiln": DARK_SMOKE, "smelter": DARK_SMOKE, "brickworks": DARK_SMOKE, "bakery": SMOKE,
	"sawmill": CHIPS, "workshop": SPARKS, "gunsmith": SPARKS, "ammo_bench": SPARKS, "electronics_lab": SPARKS,
	"well": DROPS, "quarry": STONE, "farm": LEAVES, "herb_garden": LEAVES, "flax_field": LEAVES,
	"loom": THREAD, "tailor": THREAD, "lumber_yard": CHIPS, "scrap_yard": SPARKS,
	"sulphur_pit": FUMES, "powder_mill": SMOKE, "salt_pan": DROPS, "fish_house": SMOKE,
}

static func update(group: Node, kind: String, rect: Rect2, door: Vector3, height: float, working: bool, hero: Vector3, picture: Array = []) -> void:
	if not LOOKS.has(kind):
		return
	var life := group.get_node_or_null("Life") as CPUParticles3D
	var middle := rect.get_center()
	var on := working and Vector2(hero.x, hero.z).distance_to(middle) <= NEAR and _in_sight(picture, Vector3(middle.x, height * 0.5, middle.y))
	if life == null:
		if not on:
			return
		life = _make(LOOKS[kind])
		group.add_child(life)
		var spot := rect.get_center()
		var model := group.get_node_or_null("Model")
		var exact: Vector3 = model.spot("smoke" if bool(LOOKS[kind]["top"]) else "work") if model != null else Vector3.INF
		if exact.is_finite() and not bool(LOOKS[kind]["top"]):
			var front: Vector3 = model.transform.basis.z.normalized()
			var half := (rect.size.x if absf(front.x) > 0.5 else rect.size.y) * 0.5
			if (door - model.position).dot(front) < half - 0.3:
				exact = Vector3.INF # people came to another side: the work is where they stand
		if exact.is_finite():
			life.position = exact # drawn in code: it knows its chimney and its workbench
		elif not bool(LOOKS[kind]["top"]):
			# Work happens at the wall where the Maker stands.
			var wall := Vector2(door.x, door.z).clamp(rect.position, rect.end)
			life.position = Vector3(wall.x, 0.75, wall.y)
		else:
			life.position = Vector3(spot.x + rect.size.x * 0.22, height, spot.y)
	if life.emitting != on:
		life.emitting = on

## How far outside the picture a machine may stand and still smoke: its smoke drifts, and the hero walks.
const MARGIN := 5.0
## `picture`: the planes of the camera, empty when nobody looks at it (then everything counts as seen).
static func _in_sight(picture: Array, at: Vector3) -> bool:
	for plane in picture:
		if plane.distance_to(at) > MARGIN:
			return false
	return true

static func _make(look: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Life"
	p.emitting = false
	p.amount = int(look["amount"])
	p.lifetime = float(look["life"])
	p.mesh = Fx.box_mesh()
	p.material_override = Fx.material()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.direction = Vector3.UP
	p.spread = float(look["spread"])
	p.initial_velocity_min = float(look["speed"]) * 0.6
	p.initial_velocity_max = float(look["speed"])
	p.gravity = look["gravity"]
	p.scale_amount_min = float(look["size"]) * 0.6
	p.scale_amount_max = float(look["size"])
	if bool(look["top"]):
		# Smoke grows as it rises.
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.45))
		grow.add_point(Vector2(1, 1.0))
		p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, look["colour"])
	ramp.set_color(1, Color(look["colour"], 0.0))
	p.color_ramp = ramp
	return p
