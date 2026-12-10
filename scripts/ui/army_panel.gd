extends "res://scripts/ui/v2_sheet.gd"
## V2 "Army" tab: train fighters at the Barracks and see the roster.
## A fighter is made, not recruited: training never takes a person from the town. Pick a type
## (Brawler, Shotgunner, Rifleman, Medic) and an armour; the weapon comes with the type. Gear wears
## in fights and on escort; an Armoury repairs it with metal each dawn. Fighters who fall lose
## their gear. Every change goes through the sim command {cmd:"army", ...}.
const TYPES := ["brawler", "shotgunner", "rifleman", "medic"]
const ARMOURS := ["none", "padded", "plated"]
var summary: Label
var type_button: Button
var armour_button: Button
var about_label: Label
var cost_label: Label
var train_button: Button
var roster_box: VBoxContainer
var log_label: Label
var type_pick := 0
var armour_pick := 0
var _roster_key := ""

func _ready() -> void:
	_build("ARMY")
	summary = _label(column, "", 15)
	_heading(column, "TRAIN A FIGHTER")
	type_button = _button(column, "", func(): type_pick += 1)
	about_label = _label(column, "", 14)
	armour_button = _button(column, "", func(): armour_pick += 1)
	cost_label = _label(column, "", 14)
	train_button = _button(column, "Train", func(): command.emit({"cmd": "army", "action": "train", "fighter": TYPES[type_pick % TYPES.size()], "armour": ARMOURS[armour_pick % ARMOURS.size()]}))
	_make_message()
	_heading(column, "FIGHTERS")
	roster_box = VBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 4)
	column.add_child(roster_box)
	_heading(column, "LATELY")
	log_label = _label(column, "", 14)

static func about(spec: Dictionary) -> String:
	var parts: Array = ["%s · %d hp · %d damage" % [str(spec["weapon"]), int(spec["hp"]), int(spec["damage"])]]
	if int(spec.get("targets", 1)) > 1:
		parts.append("hits up to %d" % int(spec["targets"]))
	if int(spec.get("first_rounds", 0)) > 0:
		parts.append("%d free shot%s before contact" % [int(spec["first_rounds"]), "" if int(spec["first_rounds"]) == 1 else "s"])
	if int(spec.get("ammo", 0)) > 0:
		parts.append("uses %d ammo a round" % int(spec["ammo"]))
	if int(spec.get("heal", 0)) > 0:
		parts.append("heals %d a round" % int(spec["heal"]))
	if bool(spec.get("front", false)):
		parts.append("holds the front")
	return " · ".join(parts)

func refresh(world, show_panel: bool) -> void:
	panel.visible = show_panel
	if not show_panel:
		return
	var sim = world.sim
	var army = sim.army
	var acfg: Dictionary = army.cfg
	var ready: int = army.ready_ids().size()
	if army.barracks_count() == 0:
		summary.text = "Build a Barracks (Build tab, Settlers) to train fighters. They clear nests, escort Traders and explore."
	else:
		summary.text = "Bunks %d/%d · %d ready · ammo %d/%d" % [army.fighters.size(), army.bunks(), ready, int(sim.strategy.ammo_locker), sim.strategy.locker_capacity()]
		if army.repair_per_day() > 0:
			summary.text += " · Armoury repairs %d a day with metal" % army.repair_per_day()
		else:
			summary.text += " · build an Armoury to repair gear and hold more ammo"
	var type: String = TYPES[type_pick % TYPES.size()]
	var armour: String = ARMOURS[armour_pick % ARMOURS.size()]
	var spec: Dictionary = acfg["fighters"][type]
	type_button.text = "Type: %s" % str(spec["name"])
	about_label.text = about(spec)
	var a: Dictionary = acfg["armour"][armour]
	armour_button.text = "Armour: %s%s" % [str(a.get("name", armour)), "" if float(a.get("reduce", 0.0)) <= 0.0 else " (−%s damage taken)" % _pct(float(a["reduce"]))]
	var cost: Dictionary = army.train_cost(type, armour)
	cost_label.text = "Costs %s and %d coins · %d s to train." % [_goods_text(cost["goods"]), int(cost["coins"]), int(acfg["train_seconds"])]
	var problem: String = army.train_problem(type, armour)
	train_button.disabled = problem != ""
	train_button.text = "Train" if problem == "" else "Train — " + problem
	_refresh_roster(army)
	log_label.text = _tail(army.log_lines, 5) if not army.log_lines.is_empty() else "No fights yet."

static func state_text(r: Dictionary) -> String:
	match str(r["state"]):
		"training":
			return "training (%d s)" % ceili(float(r["left"]))
		"away":
			return "on an expedition"
		"escort":
			return "escorting " + str(r["task"]).replace("route:", "route ")
	return "ready"

func _refresh_roster(army) -> void:
	var rows: Array = army.rows()
	var key := str(rows)
	if key == _roster_key:
		return
	_roster_key = key
	_clear(roster_box)
	if rows.is_empty():
		_label(roster_box, "No fighters yet.", 14)
	for r in rows:
		var gear := "%s %d%%" % [str(r["weapon_name"]), int(r["weapon"])]
		if str(r["armour"]) != "none":
			gear += " · %s armour %d%%" % [str(r["armour"]), int(r["plate"])]
		_label(roster_box, "%s · %s · %d/%d hp\n%s · %s" % [str(r["name"]), str(r["type_name"]), int(r["hp"]), int(r["max_hp"]), gear, state_text(r)], 14)
