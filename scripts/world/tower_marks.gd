extends RefCounted
## An empty mark over every tower that cannot shoot now: no ammo, or no fuel for a fire tower.
const Art = preload("res://scripts/ui/art.gd")
const TownNeeds = preload("res://scripts/ui/town_needs.gd")
var _tick := -1000
var _marks := {} # building node name -> Sprite3D

func refresh(world) -> void:
	var now: int = world.sim.clock.ticks
	if now >= _tick and now - _tick < 5:
		return
	_tick = now
	var seen := {}
	for b in world.settlement.buildings:
		var spec: Dictionary = world.settlement.level_spec(b["kind"], int(b.get("level", 1)))
		if not spec.has("range"):
			continue
		var dry := TownNeeds.dry(world.sim, b)
		var id := "%s_%d_%d" % [b["kind"], b["anchor"].x, b["anchor"].y]
		var mark: Sprite3D = _marks[id] if is_instance_valid(_marks.get(id)) else null
		if mark == null and dry == "":
			continue
		if mark == null:
			var group: Node3D = world.building_root.get_node_or_null(id)
			if group == null:
				continue
			mark = Sprite3D.new()
			mark.name = "DryMark"
			mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.no_depth_test = true
			mark.pixel_size = 0.018
			var rect: Rect2 = b["rect"]
			var top := 3.4
			for model in world.building_models:
				if model.get_meta("anchor", Vector2i(-99, -99)) == b["anchor"]:
					top = model.height
			mark.position = Vector3(rect.get_center().x, top + 1.7, rect.get_center().y)
			group.add_child(mark)
			_marks[id] = mark
		mark.visible = dry != ""
		if dry != "" and mark.get_meta("good", "") != dry:
			mark.texture = Art.of("res://assets/ui/icons/facts/no_%s.svg" % dry)
			mark.set_meta("good", dry)
