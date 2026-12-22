extends RefCounted
## GUNSMITH: a round-backed metal workshop with a rust band, a forge under a big square hood with a tall pipe, an
## anvil, and barrels standing in a rack.  L1 the forge on posts beside a canvas wagon-top.  L2 plank walls and the
## dark metal vault under a rifle sign.  L3 stone walls, steel roof trims, a taller pipe, a rust collar and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var rust: Color = Pal.color("rust")
	var stone: Color = Pal.color("concrete").darkened(0.24)
	var metal: Color = Pal.color("concrete_dark").darkened(0.22)
	var steel: Color = Pal.color("storage_bluegrey").darkened(0.12)
	var ink: Color = Pal.color("ink")
	k.block(Vector3(0, 0.05, 0), Vector3(size.x - 0.1, 0.1, size.y - 0.1), stone.lightened(0.05) if level >= 3 else Color("#6f5a45"))
	# The workshop: ridge front to back, its round end to the street.
	var r := 1.05
	var deep := 2.35
	var room := Vector3(hx - r - 0.08, 0.1, -hz + deep * 0.5 + 0.1)
	var wall := 1.05
	if level == 1:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				k.block(room + Vector3(sx * (r - 0.08), wall * 0.5, sz * (deep * 0.5 - 0.1)), Vector3(0.12, wall, 0.12), light)
			k.block(room + Vector3(sx * (r - 0.08), wall - 0.04, 0), Vector3(0.1, 0.1, deep - 0.1), light)
		k.block(room + Vector3(0, 0.55, -deep * 0.5 + 0.1), Vector3(r * 2.0 - 0.25, 0.9, 0.07), wood)
	else:
		var skin := wood.lightened(0.05) if level == 2 else Pal.color("concrete_light").darkened(0.36)
		k.block(room + Vector3(0, wall * 0.5, 0), Vector3(r * 2.0 - 0.1, wall, deep - 0.16), skin)
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), room + Vector3(0, wall - 0.02, 0)), r - 0.04, r - 0.04, deep - 0.2, skin, 14)
		k.block(room + Vector3(0, 0.2, 0), Vector3(r * 2.0 - 0.02, 0.4, deep - 0.08), stone if level >= 3 else dark)
		# Wide door and a window beside it.
		var front := room.z + deep * 0.5 - 0.08
		k.block(Vector3(room.x - 0.42, 0.75, front), Vector3(0.8, 1.3, 0.1), dark)
		k.block(Vector3(room.x - 0.42, 0.72, front + 0.03), Vector3(0.62, 1.16, 0.08), metal)
		k.block(Vector3(room.x + 0.5, 1.02, front), Vector3(0.74, 0.62, 0.08), dark)
		panes.block(Vector3(room.x + 0.5, 1.02, front + 0.04), Vector3(0.6, 0.48, 0.04), Color.WHITE)
		k.block(room + Vector3(0, 1.0, -deep * 0.5 + 0.08), Vector3(0.9, 0.6, 0.08), dark)
		panes.block(room + Vector3(0, 1.0, -deep * 0.5 + 0.04), Vector3(0.74, 0.44, 0.04), Color.WHITE)
	var skin_roof := metal if level >= 2 else Color("#c9b27c").darkened(0.05)
	_vault(k, room + Vector3(0, wall, 0), r, deep, 0.08, skin_roof, 0.05 if level == 1 else 0.12)
	if level == 1:
		for sz in [-1.0, 0.0, 1.0]:
			_vault(k, room + Vector3(0, wall, sz * (deep * 0.5 - 0.06)), r + 0.03, 0.08, 0.08, light, 0.0, 5)
	else:
		_vault(k, room + Vector3(0, wall, -0.3), r + 0.035, 0.5, 0.08, rust, 0.0)
		if level >= 3:
			for sz in [-1.0, 1.0]:
				_vault(k, room + Vector3(0, wall, sz * (deep * 0.5 - 0.02)), r + 0.05, 0.1, 0.1, steel, 0.0)
	# The forge, left: hearth, embers, hood and pipe.
	var fire := Vector3(-hx + 0.72, 0.1, -0.62)
	k.block(fire + Vector3(0, 0.36, 0), Vector3(1.16, 0.72, 1.2), stone.darkened(0.08) if level >= 2 else Pal.color("housing_red").darkened(0.35))
	k.block(fire + Vector3(0, 0.76, 0), Vector3(1.24, 0.1, 1.28), ink)
	for i in 5: # embers heaped between black coals
		var turn := TAU * i / 5.0
		glow.block(fire + Vector3(cos(turn) * 0.27, 0.86, 0.12 + sin(turn) * 0.27), Vector3(0.3, 0.12 + 0.03 * (i % 3), 0.26), Color("#ff8a2e") if i % 2 == 0 else Color("#e8501c"), turn)
	glow.block(fire + Vector3(0, 0.9, 0.12), Vector3(0.28, 0.18, 0.28), Color("#ffd76a"), 0.4)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.block(fire + Vector3(sx * 0.54, 1.2, sz * 0.56), Vector3(0.09, 0.9, 0.09), ink if level >= 2 else light)
	var hood := metal.lightened(0.1)
	var square := Basis(Vector3.UP, PI * 0.25)
	k.block(fire + Vector3(0, 1.7, 0), Vector3(1.24, 0.14, 1.28), rust if level >= 3 else hood.darkened(0.15))
	k.cylinder(Transform3D(square, fire + Vector3(0, 2.12, 0)), 0.86, 0.3, 0.7, hood, 4)
	var top: float = [3.0, 3.5, 4.1][level - 1]
	k.post(fire + Vector3(0, 2.4, 0), 0.19, top - 2.4, hood.darkened(0.05), 6)
	k.post(fire + Vector3(0, top - 0.32, 0), 0.24, 0.1, rust, 6)
	k.cylinder(Transform3D(Basis(), fire + Vector3(0, top + 0.09, 0)), 0.34, 0.05, 0.2, ink, 6)
	# Anvil on a stump, in front of the fire.
	var anvil := Vector3(-hx + 0.72, 0.1, hz - 0.95)
	k.post(anvil, 0.24, 0.42, dark, 7)
	k.block(anvil + Vector3(0, 0.49, 0), Vector3(0.26, 0.14, 0.2), ink)
	k.block(anvil + Vector3(0, 0.63, 0), Vector3(0.56, 0.16, 0.26), steel)
	k.cylinder(Transform3D(Basis(Vector3.BACK, PI * 0.5), anvil + Vector3(-0.4, 0.64, 0)), 0.09, 0.02, 0.26, steel, 6)
	# The rack: barrels upright, muzzles up.
	var rack := Vector3(hx - 0.85, 0.1, hz - 0.4)
	k.block(rack + Vector3(0, 0.1, 0), Vector3(1.4, 0.2, 0.42), wood)
	k.block(rack + Vector3(0, 0.72, -0.1), Vector3(1.4, 0.1, 0.1), light)
	for sx in [-0.62, 0.62]:
		k.block(rack + Vector3(sx, 0.45, -0.1), Vector3(0.1, 0.7, 0.12), light)
	var many := mini(3 + level, 5)
	for i in many:
		var x := -0.5 + 1.0 * i / (many - 1.0)
		var tall := 1.05 + 0.14 * (i % 3)
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, -0.16), rack + Vector3(x, 0.18 + tall * 0.5, 0.0)), 0.075, 0.055, tall, steel if i % 2 == 0 else metal, 6)
	if level >= 2:
		# The sign over the door: a long rifle on two brackets, seen from the whole street.
		var gun := Vector3(room.x + 0.05, 2.55, room.z + deep * 0.5 - 0.35)
		var tip := Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, 0.1), gun)
		for sx in [-0.3, 0.42]:
			k.block(gun + Vector3(sx, -0.28, -0.05), Vector3(0.07, 0.5, 0.07), ink)
		k.box(tip * Transform3D(Basis(Vector3.BACK, 0.2), Vector3(-0.72, -0.07, 0)), Vector3(0.52, 0.27, 0.13), light)
		k.box(tip * Transform3D(Basis(), Vector3(-0.2, 0.0, 0)), Vector3(0.62, 0.22, 0.16), light.darkened(0.12))
		k.box(tip * Transform3D(Basis(), Vector3(0.44, 0.035, 0)), Vector3(1.0, 0.11, 0.11), steel.lightened(0.3))
		k.box(tip * Transform3D(Basis(), Vector3(-0.1, 0.19, 0)), Vector3(0.42, 0.09, 0.1), ink)
		k.box(tip * Transform3D(Basis(Vector3.BACK, -0.25), Vector3(-0.28, -0.18, 0)), Vector3(0.1, 0.2, 0.09), rust)
	if level >= 3:
		glow.block(Vector3(room.x + 0.06, 1.4, room.z + deep * 0.5 + 0.04), Vector3(0.14, 0.2, 0.12), Pal.color("lamp_yellow"))
	return {"height": top + 0.25, "smoke": fire + Vector3(0, top + 0.3, 0), "work": anvil + Vector3(0, 0.8, 0)}

## A half-round roof along Z made of flat staves; alternate staves are shaded so the ribs read.
static func _vault(k: MeshKit, at: Vector3, radius: float, deep: float, thick: float, color: Color, shade: float, staves: int = 7) -> void:
	var step := PI / staves
	var wide := 2.0 * (radius + thick * 0.5) * tan(step * 0.5)
	for i in staves:
		var b := Basis(Vector3.BACK, -PI * 0.5 + step * (i + 0.5))
		k.box(Transform3D(b, at + b * Vector3(0, radius, 0)), Vector3(wide, thick, deep), color.darkened(shade * (i % 2)))
