extends VBoxContainer
## TOWN -> PLAN (owner, 2026-12-27: "most things in the game I have no idea ... how things are triggered, so I can plan
## ahead"): what sets things off and what comes next, one card for each, with the figures of the game itself. When the
## next attack comes and from where stays a surprise; what makes it stronger does not. Figures and rules only, never what
## to do ("Do not tell me how to play the game"). Reads the sim, changes nothing but the choice of a gift.
signal command(cmd: Dictionary)
signal open_tab(tab: String)
const Kit = preload("res://scripts/ui/kit.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")

func _init() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _span(seconds: float) -> String:
	return "%d min" % maxi(1, ceili(seconds / 60.0)) if seconds >= 60.0 else "%d s" % (ceili(seconds / 10.0) * 10)

static func _and(names: Array) -> String:
	return names[0] if names.size() == 1 else ", ".join(PackedStringArray(names.slice(0, -1).map(func(n): return str(n)))) + " and " + str(names[-1])

## What a danger level brings, in words ([] = only tougher ones).
static func news_of(level: Dictionary) -> Array:
	var out: Array = []
	if not level["kinds"].is_empty():
		out.append(_and(level["kinds"].map(func(k): return k + "s")) + " come")
	for h in level["hides"]:
		out.append("%ss grow a thick hide: %s" % [h["name"], h["figures"]])
	if level["more"] != "":
		out.append(level["more"])
	return out

## The cards: [{id, icon, title, next, bar?, rules: [text], checks: [{text, done}], gifts: [], open?}]
static func facts(sim) -> Array:
	var out: Array = []
	for part in [_steps(sim), _danger(sim), _attacks(sim), _town(sim), _skills(sim), _villages(sim), _land(sim), _pays(sim), _winter(sim)]:
		if not part.is_empty():
			out.append(part)
	return out

static func _steps(sim) -> Dictionary:
	var gifts: Array = sim.steps.offer()
	var at: Dictionary = sim.steps.now()
	if not sim.steps.on() or (at.is_empty() and gifts.is_empty()):
		return {}
	var out := {"id": "steps", "icon": "flag", "title": "To the Warden", "next": "", "rules": [], "gifts": gifts.map(func(g): return {"id": g, "icon": sim.steps.cfg["gifts"][g]["icon"], "name": sim.steps.cfg["gifts"][g]["name"], "text": sim.steps.cfg["gifts"][g]["text"]})}
	if not gifts.is_empty():
		out["next"] = "One of these gifts, for the whole run"
		return out
	var steps: Array = sim.steps.cfg["steps"]
	var many: String = sim.steps.count(at)
	out["title"] += "  %d/%d" % [sim.steps.reached.size() + 1, steps.size()]
	out["next"] = str(at["name"]) + (" (%s)" % many if many != "" else "")
	out["rules"].append(str(at["how"]))
	if at != steps.back():
		out["rules"].append("Gives 1 of 3 gifts")
	out["rules"].append("His weak spot this time: %s" % sim.warden.weak_words() if sim.warden.weak_known() else "His weak spot is another one each run. It shows at the pass, or when a village trusts you")
	return out

static func _danger(sim) -> Dictionary:
	var raids = sim.raids
	if not raids.enabled or not raids.grows():
		return {}
	var rule: Dictionary = raids.rules()["danger"]
	var level: int = raids.level_in(0.0)
	var left: float = raids.next_level_in()
	var out := {"id": "danger", "icon": "skull", "title": "Danger %d of %d" % [level, int(rule["top"])], "next": "The highest level", "rules": []}
	if is_finite(left):
		out["bar"] = raids.danger - floorf(raids.danger)
		out["next"] = "Level %d in %s" % [level + 1, _span(left)]
		var news := news_of(raids.brings(level + 1))
		out["rules"].append_array(news if not news.is_empty() else ["Everybody gets tougher"])
	out["rules"].append("Goes up every %s" % _span(1.0 / raids._climb(1.0)))
	out["rules"].append("Each level: enemies %d%% tougher, attacks %d%% bigger" % [roundi(float(rule["tougher"]) * 100.0), roundi(float(rule["more"]) * 100.0)])
	if not sim.warden.is_open():
		out["rules"].append("Beat the Warden: %d levels down, then half as fast" % int(rule["relief"]))
	return out

static func _attacks(sim) -> Dictionary:
	var raids = sim.raids
	if not raids.enabled:
		return {}
	var r: Dictionary = raids.rules()
	var parts: Dictionary = raids.parts_of_strength()
	var out := {"id": "attacks", "icon": "swords", "title": "Big attacks", "next": "Strength now: %d" % roundi(raids.drawn_at(raids.clock)), "rules": []}
	out["rules"].append("From time %d, from your land %d%s%s" % [roundi(parts["time"]), roundi(parts["land"]), ", from land just taken %d" % roundi(parts["fresh"]) if parts["fresh"] >= 0.5 else "", ", danger +%d%%" % roundi((parts["danger"] - 1.0) * 100.0) if parts["danger"] > 1.01 else ""])
	out["rules"].append("One comes every %d to %d minutes" % [roundi((float(r["every"]) - float(r["every_luck"])) / 60.0), roundi((float(r["every"]) + float(r["every_luck"])) / 60.0)])
	out["rules"].append("A boss comes with the next one" if raids.boss_of(raids.count) != "" else "The next one has no boss, the one after it does")
	out["rules"].append("Every new land draws a small group %d seconds later" % int(r["bands"]["after_claim"]))
	return out

static func _town(sim) -> Dictionary:
	var tier: Dictionary = sim.housing.next_tier()
	if tier["next"] == "":
		return {}
	return {"id": "town", "icon": "house", "title": "Next town level", "next": str(tier["name"]), "checks": tier["needs"].map(func(n): return {"text": n["text"], "done": n["done"]}), "rules": tier["gives"].map(func(g): return str(g["text"])), "open": "build"}

static func _skills(sim) -> Dictionary:
	var out := {"id": "skills", "icon": "star", "title": "Skills", "next": "%d levels learned" % sim.skills.levels_owned(), "open": "skills", "rules": ["Every level makes all others %d%% dearer" % maxi(1, roundi((float(sim.skills._rules["dearer"]) - 1.0) * 100.0)), "A skill opens when one below it is learned"]}
	for branch in sim.skills._rules["branches"]:
		if not sim.skills.branch_open(branch):
			var by := str(sim.skills._rules["branches"][branch])
			out["rules"].append("%s skills open with %s" % [branch.capitalize(), "the second city" if by == "saltmarsh" else by.capitalize()])
			break
	return out

static func _villages(sim) -> Dictionary:
	var nb = sim.neighbors
	var known: Array = nb.order.filter(func(id): return nb.found(id))
	if nb.order.is_empty():
		return {}
	var out := {"id": "villages", "icon": "handshake", "title": "Villages", "next": "%d of %d found" % [known.size(), nb.order.size()], "rules": [], "open": "routes"}
	for id in known:
		var how: Dictionary = nb.friend_view(id)
		var line := "%s: %s" % [nb.def(id)["name"], how["name"]]
		if int(how["next"]) > 0:
			line += ", %d more coins of trade to %s" % [int(how["next"]), nb.level_name(int(how["level"]) + 1)]
		out["rules"].append(line)
	out["rules"].append("1 coin of trade is 1 friend point, 1.5 for what they love")
	out["rules"].append("Friendly: fighters help you in attacks. Trusted: better prices, and they tell the Warden's weak spot" if sim.steps.on() else "Friendly: fighters help you in attacks. Trusted: better prices")
	return out

static func _land(sim) -> Dictionary:
	var town = sim.settlement
	var land = town.land
	var many := {}
	for type in ["forest", "scrap", "farm", "open"]:
		many[type] = town.land.lands_of([type], town.owned)
	var out := {"id": "land", "icon": "town", "title": "Land", "next": "Yours: %d forest, %d scrap, %d farm, %d open" % [many["forest"], many["scrap"], many["farm"], many["open"]], "rules": []}
	out["rules"].append("Every forest, scrapyard or farm speeds up gathering its good by %d%%" % roundi(town.land.LAND_STEP * 100.0))
	out["rules"].append("The price goes up with every %d lands, %d times at most" % [int(sim.config["expansion"]["step_sections"]), int(sim.config["expansion"]["most_steps"])])
	if town.land.has_jobs():
		out["rules"].append("Some lands have a bonus: work, homes, stores or guard. It is on the Map, and it brings one building")
		out["rules"].append("What your lands give counts for the whole town and adds up")
		out["rules"].append("At %s lands everybody works %d%% faster each time. Now +%d%%" % [", ".join(PackedStringArray(land.data["steps"]["at"].map(func(n): return str(int(n))))), roundi(float(land.data["steps"]["work"]) * 100.0), roundi(land.steps_work() * 100.0)])
		var now: PackedStringArray = []
		for row in [["Machines", land.total("faster", "-")], ["Stores", land.store_share() - 1.0], ["Towers reach", land.total("reach")], ["Towers hit", land.total("hit")]]:
			if row[1] > 0.0:
				now.append("%s +%d%%" % [row[0], roundi(row[1] * 100.0)])
		if land.more_beds() > 0:
			now.append("%d bed%s more in every house" % [land.more_beds(), "" if land.more_beds() == 1 else "s"])
		if land.total("cheaper", "-") > 0.0:
			now.append("Building -%d%%" % roundi(land.total("cheaper", "-") * 100.0))
		if not now.is_empty():
			out["rules"].append("Yours now: " + " · ".join(now))
	if sim.raids.enabled:
		out["rules"].append("More land makes attacks stronger. The card of a land says how much")
	return out

## How it all hangs together: one line for each chain, what is paid with its goods. A chain without its land is left out.
static func _pays(sim) -> Dictionary:
	var content: Dictionary = sim.config["content"]
	var out := {"id": "pays", "icon": "package", "title": "What pays for what", "next": "Every machine is raised with goods of its own chain", "rules": []}
	for chain in ProductionMap.pays(content):
		if chain["raw"] in ["sulphur", "salt"] and not sim.cities.founded():
			continue
		var parts: Array = []
		if not chain["buildings"].is_empty():
			parts.append(", ".join(PackedStringArray(chain["buildings"])))
		if not chain["gear"].is_empty():
			parts.append(", ".join(PackedStringArray(chain["gear"])))
		if not chain["homes"].is_empty():
			parts.append("homes use " + _and(chain["homes"].map(func(g): return ProductionMap.good_name(content, g).to_lower())))
		if not chain["skills"].is_empty():
			parts.append("skills: " + _and(chain["skills"].map(func(b): return str(b).capitalize())))
		var goods: String = ", ".join(PackedStringArray(([chain["raw"]] + chain["goods"]).filter(func(g): return g != "gun_parts").map(func(g): return ProductionMap.good_name(content, g).to_lower())))
		out["rules"].append("%s: %s" % [goods.left(1).to_upper() + goods.substr(1), " · ".join(PackedStringArray(parts))])
	return out

static func _winter(sim) -> Dictionary:
	var f: Dictionary = sim.facts.forecast() if sim.facts.has_method("forecast") else {}
	if f.is_empty():
		return {}
	return {"id": "winter", "icon": "flame", "title": "Winter", "next": "It is winter: %d days left" % int(f["days_left_in_season"]) if bool(f["winter_now"]) else "In %d days" % int(f["days_until_winter"]), "rules": ["Homes burn fuel then, a Kiln makes it", "People find less food and build slower outdoors"]}

# --- drawing ------------------------------------------------------------------------------------------------
func show_facts(rows: Array) -> void:
	Kit.clear(self)
	for row in rows:
		var card := Kit.card(self, 5)
		card.name = "Plan_" + str(row["id"])
		var head := Kit.row(card, 10)
		Kit.picture(head, Kit.texture(str(row["icon"])), 34)
		var words := Kit.column(head, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Kit.title(words, str(row["title"]), 19)
		Kit.label(words, str(row["next"]), 17, Kit.TEXT, true).name = "Next"
		if row.has("open"):
			Kit.button(head, "Open", func(): open_tab.emit(str(row["open"])), false, null, 84).name = "Open"
		if row.has("bar"):
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.max_value = 1.0
			bar.step = 0.01
			bar.value = float(row["bar"])
			bar.custom_minimum_size.y = 12
			Kit.bar_look(bar, Kit.BAD_FILL)
			card.add_child(bar)
		for g in row.get("gifts", []):
			Kit.choice(card, Kit.texture(str(g["icon"])), str(g["name"]), str(g["text"]), false, func(): command.emit({"cmd": "gift", "id": g["id"]})).name = "Gift_" + str(g["id"])
		for c in row.get("checks", []):
			Kit.label(card, ("✓ " if c["done"] else "✗ ") + str(c["text"]), 16, Kit.GOOD if c["done"] else Kit.WARN, true)
		for text in row["rules"]:
			Kit.label(card, "• " + str(text), 16, Kit.QUIET, true)
