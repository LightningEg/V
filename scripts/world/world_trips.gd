extends RefCounted
## The world side of trips (like world_skills.gd): makes the sheet, runs its commands, tells what came of a trip
## and draws the camp at the edge of the valley and the parts on the machines. No rule lives here.
const TripsPanel = preload("res://scripts/ui/trips_panel.gd")
const TripLook = preload("res://scripts/view/look/trip_look.gd")
const Kit = preload("res://scripts/ui/kit.gd")
var world
var panel

func _init(owner_world) -> void:
	world = owner_world

func setup() -> void:
	panel = TripsPanel.new()
	panel.name = "TripsPanel"
	world.trips_panel = panel
	world.add_child(panel)
	panel.command.connect(run)
	panel.open_page.connect(func(id: String):
		if id != "trips":
			world.set_management(true, "gear")
			world.gear_panel.show_page(id))
	panel.most_now = func(): return world.sim.trips.most()
	panel.open_people.connect(func(): world.set_management(true, "gear"); world.gear_panel.show_guards())

func update_view() -> void:
	panel.refresh(world.sim, world.management_open and world.hud.management_tab == "trips")
	# In the menu once there is somebody to send.
	world.hud.menu_buttons["trips"].visible = TripsPanel.GearPanel.trips_known(world.sim)
	TripLook.camp(world, world.sim.trips.trip)
	TripLook.parts(world.sim, world.building_root)

func run(command: Dictionary) -> Dictionary:
	if world.guide_open:
		return {"ok": false, "reason": "Close the guide first."}
	var result: Dictionary = world._run_command(command)
	if result.get("ok", false):
		world.sound.feedback("complete" if str(command.get("action", "")) == "fit" else "deposit")
		world._save_if_enabled()
	elif str(result.get("reason", "")) != "":
		world.hud.toast.push(str(result["reason"]))
	world._update_hud()
	return result

## A tap on a part on a machine's card: in, or out again.
func fit(station_id: String, part: String) -> Dictionary:
	return run({"cmd": "trips", "action": "fit", "station": station_id, "part": "" if str(world.sim.trips.fitted.get(station_id, "")) == part else part})

func apply_event(event: Dictionary) -> bool:
	var trips = world.sim.trips
	match str(event["type"]):
		"trip_started":
			world.notice = "%s · Guards on the way" % trips.place(event["place"])["name"]
		"trip_home":
			var name := str(trips.place(event["place"])["name"])
			if event["won"]:
				var words: PackedStringArray = []
				for part in event["parts"]:
					var rule: Dictionary = trips.thing(part)
					words.append("%s +%d" % [rule["name"], int(event["parts"][part])])
					world.field_feedback.show_picture("+%d %s" % [int(event["parts"][part]), rule["name"]], Kit.good_texture(rule["good"]) if rule.has("good") else Kit.texture(str(rule["icon"])), world.sim.hero.position, Kit.GOLD)
				if int(event.get("opened", 0)) > 0 and world.sim.out.on():
					words.append("stage %d is open" % int(event["opened"]))
					panel.stages.erase(str(event["place"])) # the deepest they win is picked again
				world.hud.toast.push("%s: %s" % [name, " · ".join(words)], "✦")
				world.combat._better(event["better"])
				world.sound.feedback("complete")
			else:
				world.hud.toast.push("%s was too strong. Danger now %d" % [name, int(event["points"])], "⚔")
			world._save_soon()
		"nest_cleared":
			# The world's combat glue tells about the nest itself.
			for place in world.config["content"]["trips"]["places"]:
				if int(place["nests"]) == world.sim.nests.cleared_count() and trips.here(place["id"]):
					world.hud.toast.push("New trip: %s" % place["name"], "➤")
			return false
		_:
			return false
	return true
