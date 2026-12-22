extends RefCounted
## V2 (owner brainstorm 2026-12, data/army.json): fighters trained at a Barracks.
##
## * Fighters are not people: they do not eat from houses, take beds or jobs. Bunks are the only
##   limit (sum over Barracks); there is no army cap.
## * You pick the weapon at training and it is fixed: Brawler (blade), Shotgunner (short range, hits
##   up to 3), Rifleman (long range: free rounds before contact), Medic (heals). Armour: none,
##   padded or plated. Training pays goods (no weapon stockpile) and coins and takes a minute.
## * Gear wears only in fights (and on risky escorts). The Armoury repairs it at dawn with metal from
##   storage (never below the reserve) and adds room in the ammo locker. A worn weapon deals half.
## * Fights happen only where you send fighters. They are resolved in rounds with a small seeded
##   spread; the same resolver run over many seeds gives the prediction shown before you confirm.
##   Auto-retreat is always on. Fighters can die; their gear is lost with them.
const LOCKER := 36
const STATES := ["training", "ready", "away", "escort"]
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## [{id, name, type, armour, hp, max_hp, weapon, plate, state, task, left}]
var fighters: Array = []
var next_id := 1
var trained := 0
var fallen := 0
var fights := 0
var log_lines: Array = []

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["army"]

# --- buildings ----------------------------------------------------------------------------------
var _levels: Dictionary = {} # role -> what was found in the town as it stood at _levels_of
var _levels_of: Array = []
func _role_levels(role: String) -> Array:
	var town := [sim.settlement.get_instance_id(), sim.settlement.revision, sim.settlement.buildings.size()]
	if town != _levels_of:
		_levels_of = town
		_levels = {}
	if not _levels.has(role):
		_levels[role] = _find_levels(role)
	return _levels[role]

func _find_levels(role: String) -> Array:
	var out: Array = []
	for b in sim.settlement.buildings:
		var spec: Dictionary = sim.settlement.spec(str(b["kind"]))
		if str(spec.get("role", "")) == role:
			out.append(sim.settlement.level_spec(str(b["kind"]), int(b.get("level", 1))))
	return out

func bunks() -> int:
	var total := 0
	for level in _role_levels("barracks"):
		total += int(level.get("bunks", 0))
	return total

func barracks_count() -> int:
	return _role_levels("barracks").size()

func repair_per_day() -> int:
	var total := 0
	for level in _role_levels("armoury"):
		total += int(level.get("repair_per_day", 0))
	return total

## Room for ammo at HQ beside the hero's own, and what every guard tower and Armoury adds
## (call after buildings change and on restore).
func sync_buildings() -> void:
	sim.strategy.extra_locker = locker_room(sim.settlement)
	sim.strategy.ammo_locker = mini(sim.strategy.ammo_locker, sim.strategy.locker_capacity())

static func locker_room(town) -> int:
	var room := LOCKER
	for b in town.buildings:
		if str(town.spec(str(b["kind"])).get("role", "")) in ["defence", "armoury"]:
			room += int(town.level_spec(str(b["kind"]), int(b.get("level", 1))).get("ammo_room", 0))
	return room

# --- training -----------------------------------------------------------------------------------
func train_cost(type: String, armour: String) -> Dictionary:
	var goods := {}
	var f: Dictionary = cfg["fighters"].get(type, {})
	var a: Dictionary = cfg["armour"].get(armour, {})
	for good in f.get("cost", {}):
		goods[good] = int(goods.get(good, 0)) + int(f["cost"][good])
	for good in a.get("cost", {}):
		goods[good] = int(goods.get(good, 0)) + int(a["cost"][good])
	return {"goods": goods, "coins": int(f.get("coins", 0))}

func train_problem(type: String, armour: String) -> String:
	if not cfg["fighters"].has(type):
		return "Pick a fighter type."
	if not cfg["armour"].has(armour):
		return "Pick an armour."
	if barracks_count() == 0:
		return "Build a Barracks first."
	if fighters.size() >= bunks():
		return "All %d bunks are taken: build or upgrade a Barracks." % bunks()
	var cost := train_cost(type, armour)
	if int(sim.neighbors.coins) < int(cost["coins"]):
		return "Needs %d coins (you have %d)." % [int(cost["coins"]), int(sim.neighbors.coins)]
	for good in cost["goods"]:
		if sim.inventory.available(good) < int(cost["goods"][good]):
			return "Needs %d %s in storage." % [int(cost["goods"][good]), str(good).replace("_", " ")]
	return ""

func train(type: String, armour: String) -> Dictionary:
	var problem := train_problem(type, armour)
	if problem != "":
		return {"ok": false, "reason": problem}
	var cost := train_cost(type, armour)
	if not sim.inventory.transact(cost["goods"], {}):
		return {"ok": false, "reason": "The goods are not free to use."}
	sim.neighbors.coins -= int(cost["coins"])
	var spec: Dictionary = cfg["fighters"][type]
	var names: Array = cfg["names"]
	var f := {"id": next_id, "name": str(names[(next_id - 1) % names.size()]), "type": type, "armour": armour, "hp": int(spec["hp"]), "max_hp": int(spec["hp"]), "weapon": 100, "plate": 100 if armour != "none" else 0, "state": "training", "task": "", "left": float(cfg["train_seconds"])}
	if next_id > names.size():
		f["name"] = "%s %d" % [f["name"], (next_id - 1) / names.size() + 1]
	next_id += 1
	fighters.append(f)
	sim.emit_event({"type": "fighter_training", "id": f["id"], "fighter": type})
	return {"ok": true, "reason": "%s starts training as a %s (%d s)." % [f["name"], str(spec["name"]), int(cfg["train_seconds"])]}

func fighter(id: int) -> Dictionary:
	for f in fighters:
		if int(f["id"]) == id:
			return f
	return {}

## Each Barracks trains one fighter at a time (oldest first).
func step(delta: float) -> void:
	var lanes := barracks_count()
	for f in fighters:
		if lanes <= 0:
			break
		if f["state"] != "training":
			continue
		lanes -= 1
		f["left"] = float(f["left"]) - delta
		if float(f["left"]) <= 0.0:
			f["left"] = 0.0
			f["state"] = "ready"
			trained += 1
			_note("%s is trained (%s)." % [f["name"], str(cfg["fighters"][f["type"]]["name"])])
			sim.emit_event({"type": "fighter_ready", "id": f["id"]})

## Dawn: fighters at home heal; the Armoury repairs the most worn gear first with metal.
func on_day() -> void:
	for f in fighters:
		if f["state"] == "ready":
			f["hp"] = mini(int(f["max_hp"]), int(f["hp"]) + int(ceil(float(f["max_hp"]) * float(cfg["heal_per_dawn"]))))
	var points := repair_per_day()
	if points <= 0:
		return
	var home: Array = fighters.filter(func(f): return f["state"] == "ready")
	home.sort_custom(func(a, b): return mini(int(a["weapon"]), _plate_or_full(a)) < mini(int(b["weapon"]), _plate_or_full(b)) or (mini(int(a["weapon"]), _plate_or_full(a)) == mini(int(b["weapon"]), _plate_or_full(b)) and int(a["id"]) < int(b["id"])))
	var per_metal := int(cfg["repair_per_metal"])
	var used_metal := 0
	for f in home:
		for key in ["weapon", "plate"]:
			if key == "plate" and f["armour"] == "none":
				continue
			var missing := 100 - int(f[key])
			while missing > 0 and points > 0:
				if sim.inventory.available("metal") < 1 or not sim.inventory.transact({"metal": 1}, {}):
					points = 0
					break
				used_metal += 1
				var fix := mini(mini(per_metal, missing), points)
				f[key] = int(f[key]) + fix
				missing -= fix
				points -= fix
	if used_metal > 0:
		_note("The Armoury used %d metal on repairs." % used_metal)

static func _plate_or_full(f: Dictionary) -> int:
	return 100 if f["armour"] == "none" else int(f["plate"])

# --- escorts ------------------------------------------------------------------------------------
func escort_problem(ids: Array, route_id: int) -> String:
	if ids.size() > 8:
		return "At most 8 escorts per route."
	var seen := {}
	for id in ids:
		var f := fighter(int(id))
		if f.is_empty() or seen.has(int(id)):
			return "Pick trained fighters."
		seen[int(id)] = true
		if f["state"] == "escort" and f["task"] == "route:%d" % route_id:
			continue
		if f["state"] != "ready":
			return "%s is busy (%s)." % [f["name"], f["state"]]
	return ""

func assign_escort(ids: Array, route_id: int) -> void:
	release_escorts(route_id)
	for id in ids:
		var f := fighter(int(id))
		f["state"] = "escort"
		f["task"] = "route:%d" % route_id

func release_escorts(route_id: int) -> void:
	for f in fighters:
		if f["task"] == "route:%d" % route_id:
			f["state"] = "ready"
			f["task"] = ""

func escort_wear(ids: Array) -> void:
	var wear := int(sim.config["content"]["trade"]["risk"].get("escort_wear", 1))
	for id in ids:
		var f := fighter(int(id))
		if f.is_empty():
			continue
		f["weapon"] = maxi(0, int(f["weapon"]) - wear)
		if f["armour"] != "none":
			f["plate"] = maxi(0, int(f["plate"]) - wear)

func ready_ids() -> Array:
	var out: Array = []
	for f in fighters:
		if f["state"] == "ready":
			out.append(int(f["id"]))
	return out

# --- fights -------------------------------------------------------------------------------------
## Combat numbers for a fighter now (wear and armour applied).
func stats(f: Dictionary) -> Dictionary:
	var spec: Dictionary = cfg["fighters"][f["type"]]
	var wear_factor := 1.0 if int(f["weapon"]) > 0 else float(cfg["worn_damage"])
	var reduce := float(cfg["armour"][f["armour"]]["reduce"])
	if f["armour"] != "none" and int(f["plate"]) <= 0:
		reduce *= 0.5
	return {"id": int(f["id"]), "hp": int(f["hp"]), "max_hp": int(f["max_hp"]), "damage": float(spec["damage"]) * wear_factor, "targets": int(spec["targets"]), "first": int(spec["first_rounds"]), "ammo": int(spec["ammo"]), "heal": int(spec["heal"]), "front": bool(spec["front"]), "reduce": reduce}

## Pure fight: squad stats vs enemy hp list. Returns {won, retreated, rounds, hp: {id: hp}, dead,
## enemies, ammo_used}. Same inputs and seed give the same result.
static func simulate(squad: Array, enemies: Array, enemy_damage: float, ammo: int, army_cfg: Dictionary, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var spread := float(army_cfg["spread"])
	var hp := {}
	var max_total := 0
	var medic := false
	for s in squad:
		hp[s["id"]] = int(s["hp"])
		max_total += int(s["max_hp"])
		medic = medic or int(s["heal"]) > 0
	var foes: Array = enemies.duplicate()
	var ammo_left := ammo
	var ammo_used := 0
	var rounds := 0
	var retreated := false
	var no_ammo := float(army_cfg["no_ammo_damage"])
	var first_max := 0
	for s in squad:
		first_max = maxi(first_max, int(s["first"]))
	var total_rounds := 0
	var round_index := -first_max
	while round_index < int(army_cfg["max_rounds"]):
		var contact := round_index >= 0
		total_rounds += 1
		# Squad acts.
		for s in squad:
			if int(hp[s["id"]]) <= 0:
				continue
			if not contact and int(s["first"]) < -round_index:
				continue
			if contact and int(s["heal"]) > 0:
				var worst = null
				for o in squad:
					if int(hp[o["id"]]) > 0 and int(hp[o["id"]]) < int(o["max_hp"]) and (worst == null or int(o["max_hp"]) - int(hp[o["id"]]) > int(worst["max_hp"]) - int(hp[worst["id"]])):
						worst = o
				if worst != null:
					hp[worst["id"]] = mini(int(worst["max_hp"]), int(hp[worst["id"]]) + int(round(float(s["heal"]) * (1.0 + rng.randf_range(-spread, spread)))))
			var damage := float(s["damage"]) * (1.0 + rng.randf_range(-spread, spread))
			if int(s["ammo"]) > 0:
				if ammo_left >= int(s["ammo"]):
					ammo_left -= int(s["ammo"])
					ammo_used += int(s["ammo"])
				else:
					damage *= no_ammo
			var hits := 0
			# Single-target fighters focus the weakest; shotguns hit the first few in line.
			if int(s["targets"]) == 1:
				var pick := -1
				for i in range(foes.size()):
					if int(foes[i]) > 0 and (pick < 0 or int(foes[i]) < int(foes[pick])):
						pick = i
				if pick >= 0:
					foes[pick] = maxi(0, int(foes[pick]) - int(round(damage)))
			else:
				for i in range(foes.size()):
					if hits >= int(s["targets"]):
						break
					if int(foes[i]) > 0:
						foes[i] = maxi(0, int(foes[i]) - int(round(damage)))
						hits += 1
		var alive_foes := 0
		for v in foes:
			if int(v) > 0:
				alive_foes += 1
		if alive_foes == 0:
			break
		if contact:
			rounds += 1
			# Enemies act: the front line (Brawlers) first, then the best-armoured.
			var line: Array = []
			for s in squad:
				if int(hp[s["id"]]) > 0 and bool(s["front"]):
					line.append(s)
			if line.is_empty():
				for s in squad:
					if int(hp[s["id"]]) > 0:
						line.append(s)
				line.sort_custom(func(a, b): return float(a["reduce"]) > float(b["reduce"]) or (float(a["reduce"]) == float(b["reduce"]) and int(a["id"]) < int(b["id"])))
			if line.is_empty():
				break
			var k := 0
			for i in range(foes.size()):
				if int(foes[i]) <= 0:
					continue
				var t: Dictionary = line[k % line.size()]
				k += 1
				var dmg := enemy_damage * (1.0 + rng.randf_range(-spread, spread)) * (1.0 - float(t["reduce"]))
				hp[t["id"]] = int(hp[t["id"]]) - maxi(1, int(round(dmg)))
			var standing := 0
			var any_medic := false
			for s in squad:
				if int(hp[s["id"]]) > 0:
					standing += int(hp[s["id"]])
					any_medic = any_medic or int(s["heal"]) > 0
			if standing <= 0:
				break
			var threshold := float(army_cfg["retreat_with_medic"]) if any_medic else float(army_cfg["retreat_at"])
			if float(standing) < threshold * float(max_total):
				retreated = true
				break
		round_index += 1
	var dead: Array = []
	for s in squad:
		if int(hp[s["id"]]) <= 0:
			dead.append(int(s["id"]))
	var won := true
	for v in foes:
		if int(v) > 0:
			won = false
	return {"won": won, "retreated": retreated and not won, "rounds": rounds, "turns": total_rounds, "hp": hp, "dead": dead, "enemies": foes, "ammo_used": ammo_used}

func _squad(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		var f := fighter(int(id))
		if not f.is_empty():
			out.append(stats(f))
	return out

func enemy_damage() -> float:
	return float(cfg["enemy"]["damage"])

## The prediction shown before any fight: the resolver over many seeds.
## {win_chance 0..1, expected_dead, worst_dead, ammo_short, text}
func predict(ids: Array, enemies: Array) -> Dictionary:
	var squad := _squad(ids)
	if squad.is_empty():
		return {"win_chance": 0.0, "expected_dead": 0.0, "worst_dead": 0, "ammo_short": false, "text": "Pick fighters first."}
	var runs := int(cfg["prediction_runs"])
	var wins := 0
	var dead_total := 0
	var worst := 0
	var ammo_short := false
	var ammo: int = sim.strategy.ammo_locker
	for i in range(runs):
		var r := simulate(squad, enemies, enemy_damage(), ammo, cfg, hash([int(sim.seed_value), "predict", i]))
		if r["won"]:
			wins += 1
		dead_total += r["dead"].size()
		worst = maxi(worst, r["dead"].size())
		var need := 0
		for s in squad:
			need += int(s["ammo"]) * (int(r["rounds"]) + int(s["first"]))
		ammo_short = ammo_short or need > ammo
	var chance := float(wins) / float(runs)
	var expected := float(dead_total) / float(runs)
	return {"win_chance": chance, "expected_dead": expected, "worst_dead": worst, "ammo_short": ammo_short, "text": prediction_text(chance, expected, worst, ammo_short)}

static func prediction_text(chance: float, expected: float, worst: int, ammo_short: bool) -> String:
	var word := "Sure win" if chance >= 0.97 else ("Likely win" if chance >= 0.75 else ("Even fight" if chance >= 0.4 else ("Likely retreat" if chance > 0.0 else "No chance")))
	var text := "%s (%d%%)" % [word, roundi(chance * 100.0)]
	if worst == 0:
		text += " · nobody falls"
	elif expected < 0.5:
		text += " · small risk of losing 1"
	else:
		text += " · may lose %d" % maxi(1, roundi(expected))
	if ammo_short:
		text += " · not enough ammo"
	return text

## The real fight: applies hp, deaths (gear lost with them), wear and ammo. Returns the result.
func resolve(ids: Array, enemies: Array, salt: String) -> Dictionary:
	var squad := _squad(ids)
	fights += 1
	var r := simulate(squad, enemies, enemy_damage(), sim.strategy.ammo_locker, cfg, hash([int(sim.seed_value), "fight", salt, fights]))
	sim.strategy.ammo_locker = maxi(0, sim.strategy.ammo_locker - int(r["ammo_used"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(sim.seed_value), "wear", salt, fights])
	var wear_range: Array = cfg["wear_per_round"]
	for s in squad:
		var f := fighter(int(s["id"]))
		if r["dead"].has(int(s["id"])):
			fighters.erase(f)
			fallen += 1
			_note("%s fell in battle (their %s is lost)." % [f["name"], str(cfg["fighters"][f["type"]]["weapon"]).to_lower()])
			sim.emit_event({"type": "fighter_fell", "id": int(f["id"])})
			continue
		f["hp"] = maxi(1, int(r["hp"][s["id"]]))
		var rounds := int(r["turns"])
		var wear := 0
		for i in range(rounds):
			wear += rng.randi_range(int(wear_range[0]), int(wear_range[1]))
		f["weapon"] = maxi(0, int(f["weapon"]) - wear)
		if f["armour"] != "none":
			f["plate"] = maxi(0, int(f["plate"]) - wear)
	return r

# --- sheet facts --------------------------------------------------------------------------------
func rows() -> Array:
	var out: Array = []
	for f in fighters:
		var spec: Dictionary = cfg["fighters"][f["type"]]
		out.append({"id": int(f["id"]), "name": str(f["name"]), "type": str(f["type"]), "type_name": str(spec["name"]), "weapon_name": str(spec["weapon"]), "armour": str(f["armour"]), "hp": int(f["hp"]), "max_hp": int(f["max_hp"]), "weapon": int(f["weapon"]), "plate": int(f["plate"]), "state": str(f["state"]), "task": str(f["task"]), "left": float(f["left"])})
	return out

func _note(line: String) -> void:
	log_lines.append(line)
	while log_lines.size() > 8:
		log_lines.pop_front()

# --- save ---------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"fighters": fighters.duplicate(true), "next": next_id, "trained": trained, "fallen": fallen, "fights": fights, "log": log_lines.duplicate()}

static func default_data() -> Dictionary:
	return {"fighters": [], "next": 1, "trained": 0, "fallen": 0, "fights": 0, "log": []}

static func valid_data(record: Variant, army_cfg: Dictionary) -> bool:
	if not record is Dictionary or not record.get("fighters") is Array or not record.get("log") is Array or record["fighters"].size() > 1000:
		return false
	for key in ["next", "trained", "fallen", "fights"]:
		if not record.get(key) is int or int(record[key]) < 0:
			return false
	var ids := {}
	for f in record["fighters"]:
		if not f is Dictionary or not f.get("id") is int or ids.has(f["id"]) or int(f["id"]) >= int(record["next"]) or int(f["id"]) < 1:
			return false
		ids[f["id"]] = true
		if not army_cfg["fighters"].has(f.get("type")) or not army_cfg["armour"].has(f.get("armour")) or not STATES.has(f.get("state")) or not f.get("name") is String or not f.get("task") is String:
			return false
		for key in ["hp", "max_hp", "weapon", "plate"]:
			if not f.get(key) is int:
				return false
		if int(f["max_hp"]) != int(army_cfg["fighters"][f["type"]]["hp"]) or int(f["hp"]) < 1 or int(f["hp"]) > int(f["max_hp"]):
			return false
		if int(f["weapon"]) < 0 or int(f["weapon"]) > 100 or int(f["plate"]) < 0 or int(f["plate"]) > 100:
			return false
		if not (f.get("left") is float or f.get("left") is int) or float(f["left"]) < 0.0 or float(f["left"]) > float(army_cfg["train_seconds"]):
			return false
	for line in record["log"]:
		if not line is String:
			return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record, cfg):
		return false
	fighters = []
	for f in record["fighters"]:
		var row: Dictionary = f.duplicate(true)
		row["left"] = float(row["left"])
		fighters.append(row)
	next_id = int(record["next"])
	trained = int(record["trained"])
	fallen = int(record["fallen"])
	fights = int(record["fights"])
	log_lines = record["log"].duplicate()
	sync_buildings()
	return true
