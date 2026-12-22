extends RefCounted
## FEAST TABLE: a long trestle table with two benches between two end posts. What lies on it, and the bunting and
## lanterns of a feast, are drawn by feast_look.gd. The table runs along Z (the plot is 1 cell wide, 2 deep).
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const TOP := 0.78
const POST := 2.15

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, _level: int, size: Vector2) -> Dictionary:
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var long := size.y - 0.75
	# Trodden ground.
	k.block(Vector3(0, 0.02, 0), Vector3(size.x - 0.05, 0.04, size.y - 0.05), Color("#b09a6a"))
	for i in 3:
		k.block(Vector3(-0.24 + 0.24 * i, TOP - 0.04, 0), Vector3(0.225, 0.08, long), light.darkened(0.07 * (i % 2)))
	for z in [-long * 0.36, long * 0.36]:
		for lean in [-1.0, 1.0]:
			k.box(Transform3D(Basis(Vector3.BACK, 0.32 * lean), Vector3(0.16 * lean, 0.37, z)), Vector3(0.08, 0.76, 0.1), wood)
		k.block(Vector3(0, TOP - 0.12, z), Vector3(0.66, 0.08, 0.1), dark)
	for side in [-1.0, 1.0]:
		k.block(Vector3(side * 0.65, 0.42, 0), Vector3(0.26, 0.07, long - 0.2), wood)
		for z in [-long * 0.34, long * 0.34]:
			k.block(Vector3(side * 0.65, 0.2, z), Vector3(0.2, 0.38, 0.09), dark)
	for z in [-size.y * 0.5 + 0.14, size.y * 0.5 - 0.14]:
		k.post(Vector3(0, 0, z), 0.07, POST, dark)
		k.block(Vector3(0, POST + 0.05, z), Vector3(0.2, 0.1, 0.2), Pal.color("rust"))
	return {"height": POST + 0.1, "work": Vector3(0, TOP, long * 0.4)}
