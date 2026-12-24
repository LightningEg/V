extends VBoxContainer
## "What is this and how do I make it?" (owner, 2026-12-24: "I have no idea what does a camp really do or how to create
## bricks"). A page for every building and every good, inside Help: what it does, how to use it, the recipe in pictures,
## and what is still missing for it. Every good and building on a page opens its own page. A view only: it reads the
## content files and the town, and asks for the Build page with `build`.
const Kit = preload("res://scripts/ui/kit.gd")
const Art = preload("res://scripts/ui/art.gd")
const Info = preload("res://scripts/ui/building_info.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
## Another page was opened: {what, id}. what = "building", "good", "buildings" or "goods".
signal turned(what: String, id: String)
signal build(kind: String)
const LISTS := {"buildings": "All buildings", "goods": "All goods"}
var world
var content: Dictionary

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)

static func art_of(kind: String) -> Texture2D:
	var path := "res://assets/ui/thumbs/%s.png" % kind
	return Art.of(path) if ResourceLoader.exists(path) else Kit.texture("house")

func caption(what: String, id: String) -> String:
	if LISTS.has(what):
		return LISTS[what]
	return Info.name_of(content, id) if what == "building" else ProductionMap.good_name(content, id)

func show_page(what: String, id: String) -> void:
	Kit.clear(self)
	match what:
		"buildings":
			_list(kinds(), func(kind): return art_of(kind), "building")
		"goods":
			_list(goods(), func(good): return Kit.good_texture(good), "good")
		"building":
			_building(id)
		"good":
			_good(id)

## Everything that can be built by now or later in this game, in the order of the Build page.
func kinds() -> Array:
	var out: Array = []
	for category in world.strategy_panel.BUILD_CATEGORIES:
		out += category["kinds"].filter(func(kind): return not world.settlement.spec(kind).is_empty() and world.strategy_panel.building_shown.call(kind) and not out.has(kind))
	return out

func goods() -> Array:
	return ProductionMap.by_chain().filter(func(good): return ProductionMap.GATHERED.has(good) or not recipes(good).is_empty()) + ["ammo"]

## Ways to make a good in this town, those of a higher level or a skill included.
func recipes(good: String) -> Array:
	return content["recipes"]["recipes"].filter(func(r):
		if not r["outputs"].has(good) or world.sim.skills.recipe_replaced(str(r["id"])):
			return false
		var kind := ProductionMap.building_for_station(content, str(r["station"]))
		return (r.has("line") or not r.has("skill") or world.sim.skills.recipe_open(str(r["id"]))) and world.strategy_panel.building_shown.call(kind))

func _list(ids: Array, art: Callable, what: String) -> void:
	var grid := GridContainer.new()
	grid.name = "List"
	grid.columns = 3
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for id in ids:
		_tile(grid, art.call(id), caption(what, id), what, id)

func _tile(parent: Control, art: Texture2D, text: String, what: String, id: String) -> Button:
	var b := Kit.tile(parent, art, text, false, func(): turned.emit(what, id))
	b.toggle_mode = false
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.set_meta("page", [what, id])
	var inside := b.get_child(0) as Control
	(inside.get_child(0) as Control).custom_minimum_size = Vector2(52, 52)
	var words := inside.get_child(1) as Label
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inside.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(100, inside.get_combined_minimum_size().y + 18))
	b.custom_minimum_size.y = 100
	return b

## A good on a page: picture and number, a tap opens its page.
func _good_key(parent: Control, good: String, text: String, color: Color = Kit.TEXT) -> Button:
	var b := Kit.button(parent, text, func(): turned.emit("good", good), false, Kit.good_texture(good))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.add_theme_color_override("font_color", color)
	b.set_meta("page", ["good", good])
	return b

func _head(art: Texture2D, about: String, state: String, fine: bool) -> void:
	var row := Kit.row(Kit.card(self, 6), 12)
	Kit.picture(row, art, 84)
	var words := Kit.column(row, 4)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.label(words, about, 17, Kit.TEXT, true).name = "About"
	Kit.label(words, state, 15, Kit.GOOD if fine else Kit.QUIET, true)

func _part(text: String) -> VBoxContainer:
	var box := Kit.card(self, 8)
	Kit.title(box, text, 19)
	return box

## One recipe in pictures: 2 stone + 1 fuel → 2 bricks.
func _recipe(parent: Control, r: Dictionary) -> void:
	var line := Kit.flow(parent, 6)
	line.name = "Recipe"
	var first := true
	for good in r["inputs"]:
		if not first:
			Kit.label(line, "+", 20, Kit.QUIET)
		first = false
		_good_key(line, str(good), "%d %s" % [int(r["inputs"][good]), ProductionMap.good_name(content, str(good)).to_lower()])
	Kit.label(line, "→" if not r["inputs"].is_empty() else "Makes", 20 if not r["inputs"].is_empty() else 16, Kit.QUIET)
	for good in r["outputs"]:
		_good_key(line, str(good), "%d %s" % [int(r["outputs"][good]), ProductionMap.good_name(content, str(good)).to_lower()])

## A step that is done or still to do.
func _step(parent: Control, done: bool, text: String) -> void:
	var row := Kit.row(parent, 8)
	Kit.label(row, "✓" if done else "○", 18, Kit.GOOD if done else Kit.WARN)
	Kit.label(row, text, 16, Kit.QUIET if done else Kit.TEXT, true)

func level_of(kind: String) -> int:
	var best := 0
	for b in world.settlement.buildings:
		if str(b["kind"]) == kind:
			best = maxi(best, int(b.get("level", 1)))
	return best

func stock(good: String) -> int:
	return int(world.sim.inventory.stock_snapshot().get(good, 0)) if good != "ammo" else int(world.sim.strategy.ammo_total())

## What stands between the town and this recipe: [{done, text}], first step first.
func steps(r: Dictionary) -> Array:
	var kind := ProductionMap.building_for_station(content, str(r["station"]))
	var called := Info.name_of(content, kind)
	var level := level_of(kind)
	var out: Array = []
	if level == 0 and not world.settlement.has_blueprint(kind):
		out.append({"done": false, "text": "Buy the blueprint of the %s (Build)" % called})
	out.append({"done": level > 0, "text": "Build a %s" % called if level == 0 else "You have a %s" % called})
	if r.has("line"):
		var need := int(r["line"])
		var open: bool = world.sim.skills.line_open(str(r["id"]), level)
		out.append({"done": level > 0 and open, "text": "Your %s can make it" % called if level > 0 and open else "Raise the %s to level %d%s" % [called, need, " (now %d)" % level if level > 0 else ""]})
	for good in r["inputs"]:
		var have := stock(str(good))
		var word := ProductionMap.good_name(content, str(good)).to_lower()
		out.append({"done": have >= int(r["inputs"][good]), "text": "%s in storage: %d" % [word.capitalize(), have] if have > 0 else "Get %s: tap it above" % word})
	return out

func _good(good: String) -> void:
	var have := stock(good)
	var uses := Info.use_words(content, good, 6, world.sim) if good != "ammo" else "guns, Guard towers and Cannon towers"
	_head(Kit.good_texture(good), "For " + uses if uses != "keeping" else "To keep and trade", "You have %d" % have if have > 0 else "You have none", have > 0)
	var ways := recipes(good)
	if ProductionMap.GATHERED.has(good):
		var box := _part("Pick it up")
		_said(box, "footprints", "Walk up to %s" % ProductionMap.GATHERED[good])
		_said(box, "gatherer", "Or set a Gatherer in People")
	var wanted := ""
	for r in ways:
		var kind := ProductionMap.building_for_station(content, str(r["station"]))
		var called := Info.name_of(content, kind)
		var box := _part(("Dig it at the %s" if r.has("alone") and good == "stone" else "Make it at the %s") % called)
		_recipe(box, r)
		for step in steps(r):
			_step(box, step["done"], step["text"])
		var row := Kit.row(box, 8)
		_about_key(row, kind)
		if wanted == "" and level_of(kind) == 0 and can_build():
			wanted = kind
			Kit.button(row, "Build it", func(): build.emit(kind), true).name = "Build"
	var sellers := sold_by(good)
	if not sellers.is_empty():
		var box := _part("Buy it")
		_said(box, "flag", ", ".join(sellers))
		_said(box, "trade", "Open Trade, set it to Buy" if level_of("trading_post") > 0 else "Build a Trading post first")
	var made: Array = []
	for r in content["recipes"]["recipes"]:
		var product := str(r["outputs"].keys()[0])
		if r["inputs"].has(good) and not made.has(product) and not recipes(product).is_empty():
			made.append(product)
	if not made.is_empty():
		var line := Kit.flow(_part("It becomes"), 6)
		for product in made:
			_good_key(line, product, ProductionMap.good_name(content, product))

func _about_key(parent: Control, kind: String) -> void:
	Kit.button(parent, "About the %s" % Info.name_of(content, kind), func(): turned.emit("building", kind)).set_meta("page", ["building", kind])

func can_build() -> bool:
	return world.manage_available()

## The villages you know that sell it.
func sold_by(good: String) -> Array:
	var out: Array = []
	for id in world.sim.neighbors.places:
		var def: Dictionary = world.sim.neighbors.def(id)
		if world.sim.neighbors.found(id) and def.get("sells", {}).has(good):
			out.append(str(def["name"]))
	return out.slice(0, 3)

func _building(kind: String) -> void:
	var town = world.settlement
	var standing: int = town.building_count(kind)
	_head(art_of(kind), Info.about(content, kind), "You have %d" % standing if standing > 0 else "You have none yet", standing > 0)
	var how := _part("How to use it")
	for step in Info.how(content, kind):
		_said(how, step[0], step[1])
	var ways: Array = content["recipes"]["recipes"].filter(func(r): return Info.spec(content, kind).get("recipes", []).has(r["id"]) and recipes(str(r["outputs"].keys()[0])).has(r))
	if not ways.is_empty():
		ways = ways.filter(func(r): return not r.has("line")) + ways.filter(func(r): return r.has("line"))
		var box := _part("What it makes")
		for r in ways:
			if r.has("line") and not world.sim.skills.line_open(str(r["id"]), level_of(kind)):
				Kit.label(box, "From level %d also:" % int(r["line"]), 15, Kit.WARN)
			_recipe(box, r)
	if can_build() and Info.level(content, kind, 1).has("cost"):
		var cost: Dictionary = town.cost(kind) if town.has_blueprint(kind) else town.blueprint_cost(kind)
		var box := _part("Price" if town.has_blueprint(kind) else "Price of the blueprint")
		var line := Kit.flow(box, 6)
		for good in cost:
			var there: int = town.ledger.available(good)
			var short := there < int(cost[good])
			_good_key(line, str(good), "%s %s" % ["%d/%d" % [there, int(cost[good])] if short else str(int(cost[good])), ProductionMap.good_name(content, str(good)).to_lower()], Kit.WARN if short else Kit.TEXT)
		if cost.keys().any(func(good): return town.ledger.available(good) < int(cost[good])):
			_said(box, "search", "Red is missing: tap it")
		Kit.button(box, "Show it in Build", func(): build.emit(kind), true).name = "Build"
	if town.max_level(kind) > 1 and not Info.level_facts(content, kind, 1).is_empty():
		var box := _part("Levels")
		for at in range(1, town.max_level(kind) + 1):
			var row := Kit.row(box, 10)
			row.name = "Level%d" % at
			var mine := at == level_of(kind)
			var sign := Kit.label(row, "L%d" % at, 16, Kit.GOOD if mine else Kit.QUIET)
			sign.custom_minimum_size.x = 34
			var line := Kit.flow(row, 12)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for fact in Info.level_facts(content, kind, at):
				Kit.amount(line, Kit.good_texture(fact["good"]) if fact.has("good") else Kit.texture(fact["icon"]), str(fact["text"]), Kit.GOOD if mine or fact["text"] == "new" else Kit.TEXT, 15, 24)

## A picture and a few words.
func _said(parent: Control, art: String, text: String) -> void:
	var row := Kit.row(parent, 10)
	Kit.picture(row, Kit.texture(art), 30)
	Kit.label(row, text, 16, Kit.TEXT, true)
