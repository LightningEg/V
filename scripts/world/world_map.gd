extends RefCounted
## Stage 2 (one map): camera, overview and map glue moved out of bootstrap_world.gd. The master 6.11
## overview is the town map: a tap on the mini map opens it (internal key "valley"), a map layer (scripts/ui/map_layer.gd) draws sections, nests,
## villages, finds and storage with a legend, and a tap opens the Card for what is there: a section
## (with [Claim this land]), a village (read-only) or a nest. Tapping the small map button again, pinching in, moving the
## hero or tapping the hero leaves it. View and input glue only: every change is a sim command.
const MapLayer = preload("res://scripts/ui/map_layer.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const MAP_CARDS := ["section", "village", "nest", "goal", "no_room", "road", "squad"]
const RoadCard = preload("res://scripts/ui/road_card.gd")
## How near (m) a tap must be to the line of a trade road.
const ROAD_REACH := 3.5
const NoRoom = preload("res://scripts/ui/no_room.gd")
## How near (m) a tap must be to a nest's centre or a village's post to pick it.
const PICK_RADIUS := 4.0
## The Map never opens narrower than this (m), and leaves this much of the screen (px) to the bars above and below.
const WIDE := 46.0
const MAP_TOP := 130.0
const MAP_BOTTOM := 260.0

func setup(world) -> void:
	var layer := MapLayer.new()
	world.hud.add_child(layer)
	# Behind every HUD panel: map glyphs (＋, ☠, names) must never draw over the top panel or the bottom bar.
	world.hud.move_child(layer, 0)
	world.map_layer = layer
	# The frontier ring (Explore's map) joins the Map once its release opens: zoom out to it.
	if ReleaseGate.open("frontier"):
		world.overview.extra_max_size = 6.0 * Valley.SECTION_SIZE

## The Map is the overview outside build mode (build mode uses the overview camera for placing).
func map_open(world) -> bool:
	return world.overview.active and not (world.build_mode != null and world.build_mode.active)

## The mini map button: open the map as wide as it goes (closing any sheet), or leave it.
func toggle(world) -> void:
	if world.build_mode != null and world.build_mode.active:
		return # placing already uses the wide view
	if map_open(world):
		set_overview(world, false, true)
	else:
		if world.paused_game and not world._planning_available():
			return
		if world.hud.menu.visible:
			world.hud.close_menu()
		if world.management_open:
			world.set_management(false)
		set_overview(world, true, true)
		_show_known(world)
	world._update_hud()

## The Map opens on the land you have seen with one land more around it, so the signs are as big as they can be;
## fingers together shows the whole valley.
func _show_known(world) -> void:
	if not world.overview.active:
		return
	var seen: Rect2 = Valley.section_rect(Vector2i(1, 1))
	for s in Valley.all_sections():
		if world.settlement.is_revealed(s):
			seen = seen.merge(Valley.section_rect(s))
	seen = seen.grow(Valley.SECTION_SIZE)
	var screen: Vector2 = world.get_viewport().get_visible_rect().size
	var high: float = maxf(screen.y - MAP_TOP - MAP_BOTTOM, 200.0) / screen.x
	world.overview.size = clampf(maxf(seen.size.x, seen.size.y / high) + 4.0, WIDE, world.overview.max_size())
	var middle := seen.get_center()
	world.overview.focus = Vector3(middle.x, 0.0, middle.y + (MAP_BOTTOM - MAP_TOP) * 0.5 * world.overview.size / screen.x)

## delta < 0 settles the camera at once (loads, teleports, build mode); per-frame calls ease.
func update_camera(world, delta: float = -1.0) -> void:
	# Follow uses the hero's drawn (interpolated) position; the lead uses the sim velocity.
	world.camera_rig.step(delta, world.sim.hero.velocity, world.overview.active, world.overview.focus, world.overview.view_size())
	world.camera_rig.apply(world.camera, world.player.global_position)
	world.camera_offset = world.camera_rig.follow_offset(world.camera_rig.view_distance)
	world.overview.follow_size = world.camera_rig.follow_width()

## Free overview map (optional). The follow-cam on the hero is always the default.
func overview_unlocked(world) -> bool:
	return world.overview.unlocked(world.sim.clock.seconds())

## smooth: ease the camera between the follow view and the map (player input); otherwise settle at once.
func set_overview(world, on: bool, smooth: bool = false) -> bool:
	if on:
		if not overview_unlocked(world) or world.overview.active:
			return world.overview.active
		world.overview.enter(world.sim.hero.position)
	elif world.overview.active:
		world.overview.leave()
		if str(world.selection.get("type", "")) in MAP_CARDS and str(world.selection.get("type", "")) != "goal":
			world.selection = {}
			world._refresh_selection()
	if not smooth:
		update_camera(world)
	return world.overview.active

## One zoom step from a pinch, magnify gesture or wheel (factor > 1 zooms in). In follow mode it
## changes the follow distance; pushing out past the farthest distance opens the overview map,
## and pinching in past the map's smallest size comes back to the hero at the farthest distance.
func camera_zoom(world, factor: float) -> void:
	if factor <= 0.0 or is_equal_approx(factor, 1.0):
		return
	if not world.overview.active:
		if world.camera_rig.zoom(factor) and overview_unlocked(world):
			set_overview(world, true, true)
		return
	world.overview.zoom(factor)
	if not world.overview.active:
		# The map left by itself (pinched in past its minimum): ease back down to the hero.
		world.camera_rig.distance = world.camera_rig.distance_max

## Two-finger pinch: fingers together zoom out (enters the Map), apart zoom in.
func input(world, event: InputEvent) -> void:
	var factor: float = world.overview.touch_event(event)
	if world.overview.pinching():
		world.finger_moved = true # two fingers are no tap
	if factor != 1.0 and world.player.touch_intent.length_squared() <= 0.001 and not world.touch_attack:
		camera_zoom(world, factor)
	if event is InputEventMagnifyGesture:
		camera_zoom(world, event.factor)

## Wheel zoom and dragging the map. Returns true when the event was used here.
func unhandled_mouse(world, event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			camera_zoom(world, 1.0 / 1.12)
			return true
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			camera_zoom(world, 1.12)
			return true
		return false
	if event is InputEventMouseMotion and world.overview.active and not (world.build_mode.active and world._build_drag) and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and not world.overview.pinching():
		if not world.finger_moved and event.position.distance_to(world._press_position) < world.TAP_SLOP:
			return true # a tap that trembles does not move the map
		world.finger_moved = true
		# Exact for any projection: the ground under the previous finger point moves to the new one.
		var before: Variant = world._ground_point(event.position - event.relative)
		var after: Variant = world._ground_point(event.position)
		if before != null and after != null:
			world.overview.pan((before as Vector3) - (after as Vector3))
		return true
	return false

## A tap on the ground. On the Map: the hero leaves it; a worker, building or site keeps its card;
## otherwise a nest, a village, then the section under the finger.
func select_at_screen(world, screen: Vector2) -> bool:
	var hit: Variant = world._ground_point(screen)
	if hit == null:
		return false
	var point: Vector3 = hit
	var on_map := map_open(world)
	if not world.paused_game and world.overview.active and Rules.planar_delta(point, world.sim.hero.position).length() <= 1.5:
		set_overview(world, false, true)
		return true
	var picked: Dictionary = map_pick(world, point) if on_map else world.select_at_point(point)
	# A tap beside an open card puts it away (owner, 2026-12-24: "when I click on a land or a popup it is hard to make it
	# go away"). Every spot of the Map is some land and half the village is trees: those do not open a new card then.
	if not world.selection.is_empty() and str(picked.get("type", "")) in ["section", "node"]:
		picked = {}
	if world._pin_person >= 0 and str(picked.get("type", "")) == "building":
		world._pin_to_building(int(picked["id"]))
		return true
	world._pin_person = -1
	world.selection = picked
	world._refresh_selection()
	return not world.selection.is_empty()

## What a Map tap picks (see select_at_screen). Fields (single trees) are not picked on the Map.
func map_pick(world, point: Vector3) -> Dictionary:
	var squad: Dictionary = world.world_squads.pick(point)
	if not squad.is_empty():
		return squad
	var picked: Dictionary = world.select_at_point(point)
	if not picked.is_empty() and str(picked["type"]) != "node":
		return picked
	var town = world.settlement
	var sim = world.sim
	for i in range(sim.nests.nests.size()):
		var nest: Dictionary = sim.nests.nests[i]
		if not nest["cleared"] and (town.is_revealed(nest["section"]) or nest.has("pass")) and Rules.planar_delta(point, nest["center"]).length() <= PICK_RADIUS:
			return {"type": "nest", "id": i}
	var nb = sim.neighbors
	for id in nb.order:
		if nb.places.has(id) and nb.found(id) and Rules.planar_delta(point, nb.post(id)).length() <= PICK_RADIUS:
			return {"type": "village", "id": id}
	var road: String = sim.roads.at_point(point, ROAD_REACH)
	if road != "":
		return {"type": "road", "id": road}
	var s: Vector2i = Valley.section_at(point)
	if not Valley.valid_section(s):
		return {}
	# The walk to the nearest hub and back (M4-12: workers' walk times; the card shows it outside every ring).
	if not world.settlement.is_revealed(s):
		return {"type": "section", "id": s, "round_trip": -1.0}
	return {"type": "section", "id": s, "round_trip": Hubs.round_trip(sim, Valley.section_center(s))}

## Card models for the Map's selections and the goal card ({} for anything else).
func card_model(world) -> Dictionary:
	var sel: Dictionary = world.selection
	match str(sel.get("type", "")):
		"section":
			var land: Dictionary = CardData.section(world, sel["id"], float(sel.get("round_trip", -1.0)))
			world.world_squads.add_to(land, sel["id"])
			world.world_cities.add_to(land, sel["id"])
			world.world_out.add_to(land, sel["id"])
			return land
		"squad":
			return world.world_squads.card_model(int(sel["id"]))
		"village":
			return CardData.village(world, str(sel["id"]))
		"road":
			return RoadCard.model(world, str(sel["id"]))
		"nest":
			return world.combat.card_model(int(sel["id"]))
		"goal":
			return CardData.goal(world)
		"no_room":
			return NoRoom.model(world, str(sel["kind"]))
	return {}

## A Card button on a Map card. Returns true when it was one (claim goes through the strategy command,
## exactly like the old Build > Land button).
func card_action(world, id: String) -> bool:
	if world.world_squads.card_action(id) or world.world_out.card_action(id) or world.world_cities.card_action(id):
		return true
	var sel: Dictionary = world.selection
	# Nest buttons (Lead / Guards / Auto / Retreat) belong to world_combat.gd.
	if not str(sel.get("type", "")) in MAP_CARDS or str(sel["type"]) == "nest":
		return false
	if str(sel["type"]) == "no_room":
		NoRoom.press(world, id)
		return true
	if str(sel["type"]) == "section" and id == "claim":
		world.strategy_command("claim", str(sel.get("job", "claim")), sel["id"])
		world._refresh_selection()
	if str(sel["type"]) == "section" and id.begins_with("job:"):
		if world.settlement.owned.has(sel["id"]):
			var given: Dictionary = world._run_command({"cmd": "land_job", "cell": sel["id"], "job": id.trim_prefix("job:")})
			world.hud.toast.push(str(given["reason"]))
			if given["ok"]:
				world._save_if_enabled()
		else: # nothing is bought yet: the choice waits for the claim
			sel["job"] = id.trim_prefix("job:")
		world._refresh_selection()
	if str(sel["type"]) == "village" and id == "swap":
		var made: Dictionary = world._run_command({"cmd": "deal", "action": "swap", "id": str(sel["id"])})
		world.hud.toast.push(str(made["reason"]) if not made["ok"] else "Your traders swap here now")
		if made["ok"]:
			world._save_if_enabled()
		world._refresh_selection()
	if id in ["road_up", "road_down"]:
		var now: int = world.sim.roads.on_road(str(sel["id"])).size()
		var sent: Dictionary = world._run_command({"cmd": "road", "id": str(sel["id"]), "guards": now + (1 if id == "road_up" else -1)})
		if not bool(sent["ok"]):
			world.notice = str(sent["reason"])
		world._save_if_enabled()
		world._refresh_selection()
	if str(sel["type"]) == "road" and id == "hire":
		world.set_management(true, "gear")
	if str(sel["type"]) in ["village", "road"] and id == "trade":
		world.set_management(true, "routes")
	# Stage 3 (M5-01): the goal card's Swap buttons (any ambition, any time).
	if str(sel["type"]) == "goal" and id.begins_with("ambition_swap_"):
		var swapped: Dictionary = world._run_command({"cmd": "ambitions", "action": "swap", "slot": int(id.trim_prefix("ambition_swap_"))})
		world.notice = str(swapped["reason"])
		if bool(swapped["ok"]):
			world._save_if_enabled()
		world._refresh_selection()
	return true

var _legend_seen := false

## Per HUD tick: the map layer, the mini map button, trader routes, and the bottom third kept clear
## (joystick, context buttons and the interaction pill hide while the Map is open).
func refresh(world) -> void:
	var open := map_open(world)
	world.hud.map_open = open
	world.hud.mini_map.set_open(open)
	world.map_layer.refresh(world, open, world.hud.navigation_height())
	if open:
		_legend_seen = true
	elif _legend_seen:
		# The signs are explained the first time; after that they wait behind "?".
		_legend_seen = false
		world.ui_progress.revealed["map_legend"] = true
		world.map_layer.legend_folded = true
	if not open and not _legend_seen and world.ui_progress.has("map_legend"):
		world.map_layer.legend_folded = true
	world.mobile.joystick.visible = not open
	if open:
		world.mobile.joystick.set_enabled(false)
		world.mobile._buttons.visible = false
		world.hud.interaction_pill.visible = false
	world.hud.position_tabs()
