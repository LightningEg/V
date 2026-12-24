extends RefCounted
## Powder on the screen: shells in the air, what is left where they burst, the mines before your land. It reads
## sim.blasts and knows no rule. Mines are one mesh drawn many times, made anew only when their number changes.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const FIRE := Color(1.0, 0.55, 0.16)
var world
var combat # world_combat.gd
var _mines: MultiMeshInstance3D
var _shown := Vector2i(-1, -1)
var _flicker := 0.0

func _init(owner_world, owner_combat) -> void:
	world = owner_world
	combat = owner_combat

func forget() -> void:
	_shown = Vector2i(-1, -1)

func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"shell_out":
			_out(event)
		"blast":
			_burst(event)
		_:
			return false
	return true

func _out(event: Dictionary) -> void:
	var from: Vector3 = event["from"] + Vector3(0, 0.9, 0)
	if event["look"] == "grenade":
		from = world.player.muzzle()
		world.sound.feedback("shot", event["from"])
	elif event["anchor"] is Vector2i and combat._towers.has(event["anchor"]):
		var row: Dictionary = combat._towers[event["anchor"]]
		from = row["middle"] + row["at"] + Vector3(0, float(row["long"]), 0)
		world.sound.feedback("cannon", event["from"])
	combat.arms_fx.lob(from, event["to"] + Vector3(0, 0.1, 0), float(event["time"]), event["look"] != "grenade")

func _burst(event: Dictionary) -> void:
	combat.arms_fx.burst(event["at"], float(event["radius"]), event["look"] == "mine")
	combat._shell_landed(event["at"])

## Once a frame, from world_combat.
func frame(delta: float) -> void:
	var blasts = world.sim.blasts
	for f in blasts.fires:
		combat.foe_fx.embers(f["at"], float(f["blast"]), float(f["left"]))
	if not blasts.fires.is_empty():
		_flicker -= delta
		if _flicker <= 0.0:
			_flicker = 0.09
			var f: Dictionary = blasts.fires[randi() % blasts.fires.size()]
			var a := randf() * TAU
			var out := sqrt(randf()) * float(f["blast"]) * 0.8
			combat.fx.chips(f["at"] + Vector3(cos(a) * out, 0.15, sin(a) * out), FIRE, 3, 0.12, 1.6, 0.5)
	var now := Vector2i(blasts.mines, world.settlement.owned.size())
	if now != _shown:
		_shown = now
		_lay_out(blasts.spots())

func _lay_out(spots: Array) -> void:
	if _mines == null:
		if spots.is_empty():
			return
		_mines = MultiMeshInstance3D.new()
		_mines.name = "Mines"
		_mines.multimesh = MultiMesh.new()
		_mines.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_mines.multimesh.mesh = _mine()
		_mines.material_override = MeshKit.material()
		world.add_child(_mines)
	_mines.multimesh.instance_count = spots.size()
	for i in spots.size():
		_mines.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.9), spots[i]))

static func _mine() -> Mesh:
	var k := MeshKit.new()
	Round.pile(k, Vector3.ZERO, Vector2(0.62, 0.58), 0.16, Round.paint("#8a7350"), Round.paint("#a58c62"), 2.0, 0.2, 12, 4)
	Things.drum(k, Vector3(0, 0.1, 0), 0.3, 0.27, 0.14, Round.paint("#4f5862"), 12, 0.03)
	Things.drum(k, Vector3(0, 0.22, 0), 0.12, 0.1, 0.07, Round.paint("#e8c53a"), 8, 0.02)
	return k.commit()
