extends Node
## Stage 2 (one combat): the view glue for nest clearings, moved out of bootstrap_world.gd.
## Owns the valley nest views (debris ring, sign, infected bound to sim enemies), the nest card
## (scripts/ui/nest_card.gd), the goal row and toasts of a clearing, and the Auto / Retreat /
## knocked-out glue. The rule itself lives in scripts/sim/sim_clearing.gd; nothing here changes
## sim state except through sim commands.
const Walker = preload("res://scripts/actors/walker.gd")
const NestCard = preload("res://scripts/ui/nest_card.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Pal = preload("res://scripts/view/outpost_palette.gd")
## The road line shows only when clearing a nest makes a route at least this much shorter.
const ROAD_SECONDS := 5.0
## A nest is tapped within this distance of its centre.
const TAP_RADIUS := 3.0

var world
var nest_root: Node3D
## The infected views. Each costs 4 ms to make, so they are made one per frame after the start, or at once when
## their nest comes out of the fog; asking for the list makes the rest.
var _walkers: Array = []
var _to_make: Array = [] # [nest root, enemy]
var nest_walkers: Array:
	get:
		while make_next_walker():
			pass
		return _walkers
## Guards the nest card would take (-1 = as many as can go).
var card_guards := -1
var _road_cache := {}

func setup(owner_world) -> void:
	world = owner_world
	name = "WorldCombat"

var sim:
	get: return world.sim

# --- nest views ----------------------------------------------------------------------------
## Each valley nest is a ring of debris with its infected (walker views bound to the sim's nest
## enemies). Hidden under the fog; the nest marks go when it is cleared.
func build_nest_views() -> void:
	if nest_root != null:
		remove_child(nest_root)
		nest_root.queue_free()
	_walkers = []
	_to_make = []
	_road_cache = {}
	nest_root = Node3D.new()
	nest_root.name = "ValleyNests"
	add_child(nest_root)
	for nest in sim.nests.nests:
		var root := Node3D.new()
		root.name = "Nest_%d" % int(nest["id"])
		root.set_meta("nest", int(nest["id"]))
		nest_root.add_child(root)
		var marks := Node3D.new()
		marks.name = "Marks"
		root.add_child(marks)
		var c: Vector3 = nest["center"]
		world._box(marks, "NestGround", Vector3(5.0, 0.03, 5.0), c + Vector3(0, 0.02, 0), Pal.color("concrete_dark_dk"))
		for k in range(6):
			var a := TAU * float(k) / 6.0
			world._box(marks, "Debris", Vector3(0.7, 0.5 + 0.2 * float(k % 3), 0.6), c + Vector3(cos(a) * 2.6, 0.3, sin(a) * 2.6), Color("#5b4636"))
		var sign := Label3D.new()
		sign.text = str(nest["name"]).to_upper() + "\nINFECTED · tap to see the nest"
		sign.position = c + Vector3(0, 2.6, 0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test = true
		sign.font_size = 36
		sign.outline_size = 8
		sign.pixel_size = 0.012
		sign.modulate = Color("#ffb59a")
		# Stage 0: on Relaxed the nest reads as a danger icon bubble (label_bubbles.gd).
		sign.add_to_group("look_bubble_labels")
		marks.add_child(sign)
		for e in nest["enemies"]:
			_to_make.append([root, e])
	refresh_nest_views()

func make_next_walker(only: Node = null) -> bool:
	for i in _to_make.size():
		if only == null or _to_make[i][0] == only:
			var row: Array = _to_make.pop_at(i)
			var walker := Walker.new()
			walker.name = "NestWalker%d" % row[1].id
			walker.bind(row[1])
			row[0].add_child(walker)
			_walkers.append(walker)
			return true
	return false

func refresh_nest_views() -> void:
	if nest_root == null:
		return
	for root in nest_root.get_children():
		var index := int(root.get_meta("nest"))
		var nest: Dictionary = sim.nests.nests[index] if index < sim.nests.nests.size() else {}
		root.visible = not nest.is_empty() and world.settlement.is_revealed(nest["section"])
		if root.visible:
			while make_next_walker(root):
				pass
		# Nobody sees them: their animations stand still.
		root.process_mode = Node.PROCESS_MODE_INHERIT if root.visible and not nest["cleared"] else Node.PROCESS_MODE_DISABLED
		if root.has_node("Marks"):
			root.get_node("Marks").visible = not nest.is_empty() and not nest["cleared"]

func sync_walkers() -> void:
	for walker in _walkers:
		walker._sync()

# --- selection and the nest card ------------------------------------------------------------
## A revealed nest under the tapped point ({} when none).
func select_at(point: Vector3) -> Dictionary:
	for nest in sim.nests.nests:
		if not world.settlement.is_revealed(nest["section"]):
			continue
		var c: Vector3 = nest["center"]
		if Vector2(point.x - c.x, point.z - c.z).length() <= TAP_RADIUS:
			return {"type": "nest", "id": int(nest["id"])}
	return {}

func _default_guards() -> int:
	return mini(int(sim.clearing.cfg["max_guards"]), int(sim.guards_snapshot()["total"]))

func guards_for_card() -> int:
	return _default_guards() if card_guards < 0 else mini(card_guards, _default_guards())

func card_model(id: int) -> Dictionary:
	return NestCard.model(world, id, guards_for_card(), road_line(id))

## "The road to Timberhold gets 12 s shorter." when clearing this nest shortens a worker's route
## from HQ to a found village by at least ROAD_SECONDS (real routes; cached per layout revision).
func road_line(id: int) -> String:
	var key := "%d:%d" % [id, world.settlement.revision]
	if _road_cache.has(key):
		return _road_cache[key]
	var line := ""
	var nest: Dictionary = sim.nests.nests[id] if id >= 0 and id < sim.nests.nests.size() else {}
	if not nest.is_empty() and not nest["cleared"]:
		var speed := float(sim.config["workers"].get("speed", 3.5))
		var best := 0.0
		var best_name := ""
		for vid in sim.neighbors.order:
			if not sim.neighbors.found(vid):
				continue
			var goal: Vector3 = sim.neighbors.post(vid)
			var around: Array = world.settlement.worker_path(Settlement.HQ, goal)
			var straight: Array = world.settlement.clearing_path(Settlement.HQ, goal)
			if around.is_empty() or straight.is_empty():
				continue
			var saved := (_length(Settlement.HQ, around) - _length(Settlement.HQ, straight)) / speed
			if saved > best:
				best = saved
				best_name = str(sim.neighbors.def(vid)["name"])
		if best >= ROAD_SECONDS:
			line = "The road to %s gets %d s shorter." % [best_name, int(round(best))]
	_road_cache[key] = line
	return line

static func _length(from: Vector3, route: Array) -> float:
	var total := 0.0
	var at := from
	for p in route:
		total += Vector2(p.x - at.x, p.z - at.z).length()
		at = p
	return total

## Card buttons: [Lead a clearing] / [Leave it], the Guards stepper, and Auto / Retreat mid-fight.
func card_action(action: String) -> void:
	var id := int(world.selection.get("id", -1))
	match action:
		"nest_guards_up":
			card_guards = mini(guards_for_card() + 1, _default_guards())
		"nest_guards_down":
			card_guards = maxi(0, guards_for_card() - 1)
		"nest_lead":
			lead(id, guards_for_card())
		"nest_leave":
			world.selection = {}
		"nest_auto":
			toggle_auto()
		"nest_retreat":
			retreat()
	world._refresh_selection()
	world._update_hud()

func lead(id: int, guards: int) -> bool:
	if world.paused_game:
		return false
	var result: Dictionary = world._run_command({"cmd": "clearing", "action": "lead", "nest": id, "guards": guards})
	world.notice = str(result.get("reason", ""))
	if result.get("ok", false):
		if world.management_open:
			world.set_management(false)
		world.gather_elapsed = 0.0
	return bool(result.get("ok", false))

func toggle_auto() -> bool:
	var result: Dictionary = world._run_command({"cmd": "clearing", "action": "auto"})
	world.notice = str(result.get("reason", ""))
	return bool(result.get("ok", false))

## Retreat ends the fight now and keeps its walk home (the hero is walked along a real route).
func retreat() -> bool:
	if not sim.clearing.active():
		return false
	var result: Dictionary = world._run_command({"cmd": "clearing", "action": "retreat"})
	world.notice = str(result.get("reason", ""))
	if result.get("ok", false):
		world._guide_home()
	return bool(result.get("ok", false))

# --- goal row, toasts ------------------------------------------------------------------------
## The goal row while a clearing runs ("" when none).
func goal_line() -> String:
	var c = sim.clearing
	if not c.active():
		return ""
	var nest: Dictionary = sim.nests.nests[c.nest_id]
	if c.state == "gathering":
		var walking := 0
		for gid in c.chosen:
			if not c._guard_here(gid):
				walking += 1
		return "Guards on the way · %d" % walking
	return "Clearing %s · %d infected left" % [str(nest["name"]), sim.nests.alive(nest)]

## Turn clearing facts into text, sound and effects. Returns true when the event was handled.
func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"clearing_started":
			world.sound.feedback("deposit")
			world.notice = goal_line()
			if world.world_map.map_open(world):
				world.world_map.set_overview(world, false, true)
		"clearing_fight":
			world.notice = goal_line()
		"infected_hit":
			world.field_feedback.show_value("-%d" % int(event["damage"]), event["position"], Color("#f2ce8a"))
			world.sound.feedback("hit")
		"hero_swing":
			world.player.swing_tool()
		"nest_cleared":
			var nest: Dictionary = sim.nests.nests[int(event["id"])]
			world.hud.toast.push("%s cleared. %s can be claimed." % [str(event["name"]), Settlement.region_info(nest["section"])[0]], "✦")
			world.notice = "%s cleared." % str(event["name"])
			world.sound.feedback("complete")
			refresh_nest_views()
		"nest_damaged":
			world.hud.toast.push("%s lost %d points. It never grows back." % [str(event["name"]), int(event["lost"])], "⚔")
		"clearing_done":
			if bool(event.get("retreat", false)):
				world.notice = "Retreat · everyone heads home."
			card_guards = -1
			world._save_if_enabled()
		"clearing_reward":
			var parts: PackedStringArray = []
			for good in event["goods"]:
				var g: Dictionary = event["goods"][good]
				parts.append("+%d %s" % [int(g["stored"]) + int(g["carried"]) + int(g["cached"]), str(good)])
			world.notice = "Found " + ", ".join(parts) + "."
		"worker_injured":
			if bool(event.get("clearing", false)):
				world.hud.toast.push("%s is hurt and walks home. Back to work after a night in bed." % sim.workers[int(event["id"])].person_name, "✚")
		"hero_retreat":
			world.hud.toast.push("You are knocked out and wake up at HQ.", "✚")
			world.guided_return = false
			world.player.reset_position()
			world.player.place(sim.hero.position)
			world._update_camera()
			world.notice = "You are knocked out and wake up at HQ."
		_:
			return false
	return true
