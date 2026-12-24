extends RefCounted
## The world side of squads (like world_trips.gd): the lines on a land's and a nest's card that send Guards, the card of
## a squad that is out, its commands, and what is told when they come home. No rule lives here (sim_squads.gd).
const Kit = preload("res://scripts/ui/kit.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const WORDS := {"safe": ["Safe", Kit.GOOD], "risky": ["Risky", Kit.WARN], "strong": ["Too strong", Kit.BAD]}
const LABELS := {"scout": "Guards to look there", "clear": "Guards to send", "fetch": "Guards to fetch it"}
const STATES := {"out": "On the way", "there": "Fighting", "home": "Coming home"}
## How near (m) a tap on the Map must be to a squad.
const PICK := 3.5
var world
## Land -> how many the player picked there (until they are sent).
var _picked: Dictionary = {}

func _init(owner_world) -> void:
	world = owner_world

func _many(s: Vector2i) -> int:
	var most: int = world.sim.squads.most()
	return clampi(int(_picked[s]) if _picked.has(s) else world.sim.squads.wanted(s), mini(1, most), most)

## What a card about that land says about Guards: how many, how it would go, Send.
func add_to(model: Dictionary, s: Vector2i) -> void:
	var sim = world.sim
	var squads = sim.squads
	var task: String = squads.task_for(s)
	if model.is_empty() or task == "" or not squads.beside_known(s):
		return
	var out: Dictionary = squads.to(s)
	if not out.is_empty():
		model["lines"].append("Your squad: %s" % str(STATES[out["state"]]).to_lower())
		model["buttons"].append({"id": "squad_back:%d" % int(out["id"]), "caption": "Come home"})
		if s != sim.settlement.land.pass_at() or squads.squads.size() >= squads.slots():
			return
	if sim.guards.own().is_empty():
		model["buttons"].append({"id": "squad_hire", "caption": "Hire Guards"})
		return
	var many := _many(s)
	var word: String = squads.guess(s, squads.ready().slice(0, many)) if many > 0 else ""
	if word != "":
		var facts: Array = model.get("facts", [])
		facts.append({"icon": "swords", "text": WORDS[word][0], "tint": WORDS[word][1]})
		model["facts"] = facts
	model["steppers"].append({"id": "squad", "label": LABELS[task], "text": str(many), "can_minus": many > 1, "can_plus": many < squads.most()})
	var why: String = squads.problem(s, many)
	var caption := "Send"
	var cost: Dictionary = squads.price(maxi(1, many))
	for good in cost:
		caption += " · %d %s" % [int(cost[good]), ProductionMap.good_name(sim.config["content"], str(good)).to_lower()]
	var alone: bool = not model["buttons"].any(func(b): return bool(b.get("primary", false)))
	model["buttons"].append({"id": "squad_send", "caption": caption, "primary": alone, "disabled": why != ""})
	if why != "":
		model["lines"].append(why)

## The card of a squad that is out ({} once it is home).
func card_model(id: int) -> Dictionary:
	var squads = world.sim.squads
	var q: Dictionary = squads.by_id(id)
	if q.is_empty():
		return {}
	var crew: Array = squads.members(q)
	var health := 0
	for g in crew:
		health += g.hp
	var out := {"title": "Scouts" if q["task"] == "scout" else "Squad", "badge": STATES[q["state"]], "lines": [], "bars": [], "steppers": [], "chips": [], "buttons": [], "facts": []}
	out["bars"].append({"label": "Health", "value": health, "max": int(q["full"]), "text": "%d/%d" % [health, int(q["full"])]})
	for g in crew:
		out["facts"].append({"icon": str(world.sim.guards.rule(g.kind)["icon"]), "text": g.title})
	if q["state"] != "home":
		out["buttons"].append({"id": "squad_back:%d" % id, "caption": "Come home", "primary": true})
	return out

## The squad under a tapped point of the Map ({} without one).
func pick(point: Vector3) -> Dictionary:
	for q in world.sim.squads.squads:
		if Rules.planar_delta(point, world.sim.squads.place(q)).length() <= PICK:
			return {"type": "squad", "id": int(q["id"])}
	return {}

func _land() -> Vector2i:
	var sel: Dictionary = world.selection
	match str(sel.get("type", "")):
		"section":
			return sel["id"]
		"nest":
			return world.sim.nests.nests[int(sel["id"])]["section"]
	return Vector2i(-99, -99)

## A button of these cards. True when it was one of them.
func card_action(id: String) -> bool:
	if not id.begins_with("squad_"):
		return false
	var s := _land()
	if id == "squad_hire":
		world.set_management(true, "gear")
		world.gear_panel.show_guards()
	elif id in ["squad_up", "squad_down"]:
		_picked[s] = _many(s) + (1 if id == "squad_up" else -1)
	elif id == "squad_send":
		if _run({"cmd": "squad", "action": "send", "section": s, "guards": _many(s)}):
			_picked.erase(s)
	elif id.begins_with("squad_back:"):
		_run({"cmd": "squad", "action": "back", "id": int(id.get_slice(":", 1))})
	world._refresh_selection()
	return true

func _run(command: Dictionary) -> bool:
	if world.guide_open:
		return false
	var done: Dictionary = world._run_command(command)
	if bool(done.get("ok", false)):
		world.sound.feedback("deposit")
		world._save_if_enabled()
	elif str(done.get("reason", "")) != "":
		world.hud.toast.push(str(done["reason"]))
	return bool(done.get("ok", false))

func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"squad_sent":
			world.notice = "%d Guard%s on the way" % [int(event["guards"]), "" if int(event["guards"]) == 1 else "s"]
		"squad_home":
			var fell := int(event["crew"]) - int(event["back"])
			var words := "Scouts are back" if event["task"] == "scout" else "Squad is back"
			if fell > 0:
				words += ". %d fell" % fell
			elif event["hurt"] and not event["won"]:
				words += ", hurt"
			world.hud.toast.push(words, "⚑" if event["won"] else "⚔")
			world._save_soon()
		"squad_lost":
			world.hud.toast.push_urgent("Nobody came back from %s" % world.settlement.region_info(event["section"])[0], "✚")
			world.sound.feedback("hurt")
			world._save_soon()
		"guard_carried":
			world.hud.toast.push("%s is carried home" % event["name"], "✚")
		"guard_stripe":
			world.hud.toast.push("%s: stripe %d" % [event["name"], int(event["stripes"])], "★")
			world.sound.feedback("complete")
		_:
			return false
	return true
