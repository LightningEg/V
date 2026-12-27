extends "res://scripts/ui/ask_card.gd"
## The end of a run in pictures: how far you came, before a new one starts; and what was lost when HQ fell. Both only
## read the sim. No numbers are kept from run to run.
const WALLS := ["wall", "gate"]

## "Start over?": this run in nine pictures. The card itself is the question, so one wrong tap erases nothing.
static func of_run(sim):
	var card = new("Start over?", Kit.texture("flag"), Kit.COIN, "New run", "Keep playing")
	card.name = "RunCard"
	Kit.label(card.body, "This run ends here", 16, Kit.QUIET)
	var grid := GridContainer.new()
	grid.name = "Facts"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.body.add_child(grid)
	for fact in facts(sim):
		card._tile(grid, fact)
	card._seed_line(sim.settlement.land.number)
	return card

## What this run was drawn from, and room for the number of the next one: a lucky one can be played again or passed on
## (owner, 2026-12-27: "like the concept of a god seed"). Left empty, the next run is drawn by lot.
const MOST_SEED := 999999
const NEXT_SEED := "next_seed"
var wanted: LineEdit

func _seed_line(number: int) -> void:
	var line := Kit.row(body, 8)
	line.name = "Seed"
	Kit.label(line, "Seed %d" % number if number > 0 else "Seed", 17).name = "This"
	Kit.space(line)
	wanted = LineEdit.new()
	wanted.name = "Next"
	wanted.placeholder_text = "Next: random"
	wanted.add_theme_color_override("font_placeholder_color", Kit.QUIET)
	wanted.max_length = 6
	wanted.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	wanted.custom_minimum_size = Vector2(190, 48)
	line.add_child(wanted)
	confirmed.connect(func():
		var number_wanted := wanted.text.strip_edges()
		if number_wanted.is_valid_int() and int(number_wanted) > 0:
			get_tree().set_meta(NEXT_SEED, int(number_wanted)))

static func seed_wanted(tree: SceneTree) -> int:
	var number := int(tree.get_meta(NEXT_SEED, 0))
	if tree.has_meta(NEXT_SEED):
		tree.remove_meta(NEXT_SEED)
	return clampi(number, 1, MOST_SEED) if number > 0 else randi_range(1, MOST_SEED)

## [{id, art, tint, value, name}]: only what the sim knows by itself.
static func facts(sim) -> Array:
	var weapon := best_weapon(sim)
	return [
		_fact("time", "clock", Kit.TEXT, clock_text(sim.clock.seconds()), "Played"),
		_fact("people", "users", Kit.TEXT, str(people(sim)), "People"),
		_fact("waves", "skull", Kit.WARN, str(sim.raids.beaten), "Waves beaten"),
		_fact("land", "flag", Kit.GOOD, str(sim.settlement.owned.size()), "Land"),
		_fact("buildings", "house", Kit.TEXT, str(buildings(sim)), "Buildings"),
		_fact("villages", "handshake", Kit.GOOD, str(villages(sim)), "Villages"),
		_fact("nests", "biohazard", Kit.WARN, str(sim.nests.nests.filter(func(n): return n["cleared"]).size()), "Nests cleared"),
		_fact("coins", "coins", Kit.COIN, str(sim.neighbors.coins), "Coins"),
		_fact("weapon", str(weapon.get("icon", "hand")), Kit.TITLE, str(weapon.get("name", "None")), "Best weapon"),
	]

static func _fact(id: String, art: String, tint: Color, value: String, caption: String) -> Dictionary:
	return {"id": id, "art": art, "tint": tint, "value": value, "name": caption}

func _tile(parent: Control, fact: Dictionary) -> void:
	var box := PanelContainer.new()
	box.name = "Fact_" + str(fact["id"])
	box.add_theme_stylebox_override("panel", Kit.skin(Kit.CARD, Kit.CARD_EDGE, 14, 2, 8))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var column := Kit.column(box, 2)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	# Nothing yet: it steps back.
	var none: bool = str(fact["value"]) == "0"
	Kit.picture(column, Kit.texture(str(fact["art"])), 42, Color(fact["tint"], 0.45 if none else 1.0)).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var value := Kit.title(column, str(fact["value"]), 18 if fact["id"] == "weapon" else 22, Kit.QUIET if none else Kit.TEXT)
	value.name = "Value"
	value.size_flags_vertical = Control.SIZE_EXPAND_FILL
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for l in [value, Kit.label(column, str(fact["name"]), 15, Kit.QUIET)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## HQ fell: what went with it, what is still yours. The game goes on whichever way this closes.
static func of_fall(sim, lost: Dictionary, buildings_lost: int):
	var card = new("HQ was overrun", Kit.texture("house"), LOST, "Go on", "Start over")
	card.name = "FallCard"
	card.low = true
	card.back_is_yes = true # the quiet button asks for a new run
	card.shade.color.a = 0.0
	var gone: Control = card._part("Lost", LOST)
	for good in lost:
		Kit.good_amount(gone, good, "−%d" % int(lost[good]), Kit.TEXT, 18, 24)
	if buildings_lost > 0:
		_named(gone, "house", Kit.TEXT, "−%d" % buildings_lost, "Building" if buildings_lost == 1 else "Buildings")
	if gone.get_child_count() == 0:
		Kit.label(gone, "Nothing", 17, Kit.QUIET)
	var kept: Control = card._part("You keep", Kit.GOOD)
	_named(kept, "users", Kit.TEXT, str(people(sim)), "People")
	if buildings(sim) > 0:
		_named(kept, "house", Kit.TEXT, str(buildings(sim)), "Building" if buildings(sim) == 1 else "Buildings")
	_named(kept, "package", Kit.TEXT, str(sim.inventory.stock_total()), "Goods")
	if int(sim.neighbors.coins) > 0:
		_named(kept, "coins", Kit.COIN, str(sim.neighbors.coins), "Coins")
	return card

const LOST := Kit.BAD

func _part(caption: String, color: Color) -> HFlowContainer:
	var column := Kit.card(body, 4)
	Kit.title(column, caption, 19, color)
	var row := Kit.flow(column, 16)
	row.name = caption.replace(" ", "")
	row.add_theme_constant_override("v_separation", 4)
	return row

static func _named(parent: Control, art: String, tint: Color, value: String, caption: String) -> void:
	Kit.label(Kit.amount(parent, Kit.texture(art), value, Kit.TEXT, 18, 24, tint), caption, 15, Kit.QUIET)

# --- counted from the sim -------------------------------------------------------------------------
static func people(sim) -> int:
	return sim.workers.filter(func(w): return w.health_status != "dead").size()

static func buildings(sim) -> int:
	return sim.settlement.buildings.filter(func(b): return not WALLS.has(b["kind"])).size()

static func villages(sim) -> int:
	return sim.neighbors.order.filter(func(id): return sim.neighbors.opened(id)).size()

## The best weapon the town has, the guards' ones too: combat.json lists them from the first to the last.
static func best_weapon(sim) -> Dictionary:
	var kinds: Array = sim.gear.cfg["weapons"].keys()
	var best := -1
	for id in sim.gear.items:
		best = maxi(best, kinds.find(sim.gear.items[id]["kind"]))
	return sim.gear.cfg["weapons"][kinds[best]] if best >= 0 else {}

static func clock_text(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	return "%d min" % minutes if minutes < 60 else "%d h %02d" % [minutes / 60, minutes % 60]
