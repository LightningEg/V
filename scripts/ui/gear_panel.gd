extends PanelContainer
## The Gear sheet (owner, 2026-12-22: "build the UI for inventory, my armor, my shoes … and also do the same for the
## guards"). Two pages. You: the hero as they look now, three slots, and under them everything for the picked slot
## (what you own with its wear, what can be made). Guards: the order, every guard with their gun, and who can be hired.
## Owner, 2026-12-26 ("too much to scroll, too many buttons"): everything is a small tile, only the picked one opens, and
## one button repairs all that is worn.
## It reads sim.gear and sim.guards and knows no rules; every change is one sim command.
signal command(cmd: Dictionary)
signal open_trips()
const PAGES := [["you", "You", "shirt"], ["guards", "Guards", "swords"], ["trips", "Trips", "compass"]]

const Kit = preload("res://scripts/ui/kit.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const GearLook = preload("res://scripts/view/look/gear_look.gd")
const PeopleLook = preload("res://scripts/view/look/people_look.gd")
const SLOTS := {"weapon": "sword", "armour": "shield", "shoes": "footprints"}
const NAMES := {"weapon": "Weapon", "armour": "Armour", "shoes": "Shoes"}
const EMPTY := {"weapon": "Fists", "armour": "No armour", "shoes": "Barefoot"}
## What a blow or shot does besides its damage: picture and two words, by the "look" of the weapon.
const HITS := {"slash": ["hit-arc", "In front"], "thrust": ["hit-line", "In a line"], "smash": ["hit-around", "All around"],
	"spread": ["hit-fan", "Fan"], "shot": ["crosshair", "One"], "pierce": ["hit-through", "Goes through"], "blast": ["hit-around", "Blast"]}
const DOLL := Vector2i(300, 460)
var tabs: Dictionary = {}
var page: VBoxContainer
var scroll: ScrollContainer
var guards_page := false
var slot := "weapon"
## The guard whose gun is being changed (0 = nobody).
var arming := 0
## The picked thing of the slot and the picked guard to hire ("" = the first that makes sense).
var kind := ""
var hiring := ""
var doll: SubViewport
var _figure: Node3D
var _shown_doll := []
var _key := ""
var _sure := 0

func _init() -> void:
	Kit.bare(self)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var all := Kit.column(self, 8)
	tabs = page_tabs(all, func(id: String):
		if id == "trips":
			open_trips.emit()
		else:
			_open(id == "guards"))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(scroll)
	page = Kit.column(scroll, 8)
	doll = SubViewport.new()
	doll.size = DOLL
	doll.own_world_3d = true
	doll.transparent_bg = true
	doll.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(doll)
	hide()

## The three tabs on top, also on the Trips sheet.
static func page_tabs(parent: Control, picked: Callable) -> Dictionary:
	var out := {}
	var strip := Kit.track(parent)
	strip.name = "Pages"
	for row in PAGES:
		var id: String = row[0]
		var b := Kit.button(strip, row[1], func(): picked.call(id), false, Kit.texture(row[2]))
		b.name = "Page_" + id
		b.toggle_mode = true
		Kit.tab(b)
		out[id] = b
	return out

static func trips_known(sim) -> bool:
	if sim.settlement.land.city != "": # the places of the trips lie around the valley
		return false
	return sim.trips.active() or not sim.trips.parts.is_empty() or not sim.guards.units.is_empty()

static func light(all: Dictionary, now: String, sim) -> void:
	var guards: int = sim.guards.own().size()
	all["trips"].visible = now == "trips" or trips_known(sim)
	for id in all:
		all[id].set_pressed_no_signal(id == now)
	all["guards"].text = "Guards" if guards == 0 else "Guards %d" % guards

func _open(guards: bool) -> void:
	guards_page = guards
	arming = 0
	kind = ""
	hiring = ""
	scroll.scroll_vertical = 0
	_key = ""

func show_page(id: String) -> void:
	_open(id == "guards")

func show_guards() -> void:
	_open(true)

func show_slot(id: String) -> void:
	_open(false)
	slot = id

func show_kind(id: String) -> void:
	kind = id
	_key = ""

func refresh(sim, shown: bool) -> void:
	visible = shown
	if not shown: # the page is kept: opened again it is only made anew when something changed
		return
	light(tabs, "guards" if guards_page else "you", sim)
	# Only what is drawn counts: wear and health in steps, so a fight does not rebuild the page every blow.
	var items := {}
	for id in sim.gear.items:
		items[id] = [sim.gear.items[id]["kind"], _step(sim.gear.left(id)), sim.gear.broken(id), sim.gear.mark_of(id)]
	var goods := {} # more than the dearest thing asks for makes no difference to the page
	for table in ["weapons", "armour", "shoes", "guards"]:
		for kind in sim.gear.cfg[table]:
			var cost: Dictionary = sim.gear.cfg[table][kind]["cost"]
			for good in cost:
				goods[good] = maxi(int(goods.get(good, 0)), mini(sim.inventory.available(good), int(cost[good])))
	for id in sim.gear.items:
		var better: Dictionary = sim.gear.improve_cost(id)
		for good in better:
			goods[good] = maxi(int(goods.get(good, 0)), mini(sim.inventory.available(good), int(better[good])))
	var people: Array = sim.guards.units.map(func(g): return [g.id, g.kind, g.gun, _step(float(g.hp) / g.max_hp), g.state == "down", g.away, g.stay, g.squad, g.fights])
	var spoils = sim.spoils
	var key := var_to_str([[spoils.have, spoils.spent, spoils.powers, spoils.open, spoils.waiting, sim.fine.have.keys().map(func(good): return sim.fine.there(good))], guards_page, slot, kind, hiring, arming, sim.gear.repair_plan(), sim.gear.arm_plan().size(), _sure, items, sim.gear.worn, goods, sim.neighbors.coins, people, sim.guards.order, sim.strategy.ammo_total(), sim.trips.active(), sim.masters.masters, sim.masters.open(), sim.skills.levels_owned(), sim.gear.cfg["guards"].keys().map(func(k): return sim.guards.hire_problem(k))])
	if key == _key:
		return
	_key = key
	Kit.clear(page)
	if guards_page:
		_guards(sim)
	else:
		_you(sim)
	var world := get_parent()
	while world != null and not world.has_method("text_scale"):
		world = world.get_parent()
	if world != null:
		preload("res://scripts/ui/touch_sizes.gd").apply(page, world.text_scale())

static func _step(share: float) -> int:
	return ceili(share * 20.0)

# --- you ------------------------------------------------------------------------------------------
func _you(sim) -> void:
	var gear = sim.gear
	var top := Kit.row(page, 10)
	top.name = "Hero"
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Kit.skin(Color("#bfe0e6"), Color("#8fbfca"), 18, 3, 0))
	frame.custom_minimum_size = Vector2(DOLL) * 0.5
	top.add_child(frame)
	var view := TextureRect.new()
	view.texture = doll.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(view)
	_dress_doll(sim)
	var slots := Kit.column(top, 8)
	for id in SLOTS:
		_slot(slots, sim, id)
	if not sim.spoils.open.is_empty():
		_choice(sim)
	var facts := Kit.flow(page, 18)
	facts.name = "Facts"
	var weapon: Dictionary = gear.weapon()
	Kit.amount(facts, Kit.texture("swords"), str(int(weapon["damage"]))).tooltip_text = "Damage"
	Kit.amount(facts, Kit.texture("target"), "%.1f m" % float(weapon["reach"])).tooltip_text = "Reach"
	Kit.amount(facts, Kit.texture("shield"), "%d%%" % roundi(gear.block() * 100.0)).tooltip_text = "Damage you do not take"
	Kit.amount(facts, Kit.texture("footprints"), "+%d%%" % roundi((gear.speed_factor() - 1.0) * 100.0)).tooltip_text = "Walking speed"
	Kit.good_amount(facts, "ammo", str(sim.strategy.ammo_total()), Kit.TEXT if sim.strategy.ammo_total() > 0 else Kit.WARN)
	if sim.skills.recipe_open("slugs") or sim.inventory.available("slugs") > 0:
		Kit.good_amount(facts, "slugs", str(sim.inventory.available("slugs"))).tooltip_text = "Steel rounds go through shells and thick hides"
	_repair_all(sim)
	# Nobody knows of some before the town beyond the pass.
	var kinds: Array = gear.cfg[gear.TABLE[slot]].keys().filter(func(id): return not gear.rule(id).has("after") or sim.cities.founded())
	if not kind in kinds:
		var on := int(gear.worn[slot])
		kind = str(gear.items[on]["kind"]) if gear.items.has(on) else str(kinds[0])
	var tiles := _grid("Kinds")
	for id in kinds:
		_kind_tile(tiles, sim, id)
	_kind(sim, kind)
	_won(sim)

## A beaten nest lets you pick one power of three. It waits as long as you like.
func _choice(sim) -> void:
	var card := Kit.card(page, 8)
	card.get_parent().name = "Choice"
	var more: int = sim.spoils.open.size() - 1
	Kit.title(card, "Pick a power" + (" · %d more after it" % more if more > 0 else ""), 20)
	for id in sim.spoils.choice():
		var rule: Dictionary = sim.spoils.data["powers"][id]
		var b := Kit.button(card, "", func(): command.emit({"cmd": "power", "id": id}), true)
		b.name = "Power_" + id
		_power_line(b, rule)

func _power_line(b: Button, rule: Dictionary) -> void:
	var line := Kit.row(b, 10)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	Kit.picture(line, Kit.texture(str(rule["icon"])), 34, Kit.TITLE)
	var words := Kit.column(line, 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.title(words, str(rule["name"]), 18)
	Kit.label(words, str(rule["text"]), 15, Kit.TEXT, true)
	var fit := func(): b.custom_minimum_size.y = maxf(64, line.get_combined_minimum_size().y + 20)
	line.minimum_size_changed.connect(fit)
	fit.call()

## What nests have left you for good: powers, and materials that make you better by themselves.
func _won(sim) -> void:
	var spoils = sim.spoils
	if spoils.powers.is_empty() and spoils.have.is_empty() and spoils.waiting == 0:
		return
	var card := Kit.card(page, 8)
	card.get_parent().name = "Won"
	Kit.title(card, "From nests", 20)
	for id in spoils.powers:
		_won_line(card, spoils.data["powers"][id], str(spoils.data["powers"][id]["name"]), str(spoils.data["powers"][id]["text"])).name = "Has_" + id
	for id in spoils.data["materials"]:
		if not spoils.have.has(id):
			continue
		var rule: Dictionary = spoils.data["materials"][id]
		var at: int = spoils.level(id)
		var gives: PackedStringArray = []
		for i in rule["gives"].size():
			gives.append("%s +%d%%" % [str(rule["words"][i]), roundi(spoils.better(id, i) * 100.0)])
		_won_line(card, rule, "%s %s" % [rule["name"], sim.gear.roman(at)] if at > 0 else str(rule["name"]), "%s · %d/%d" % [", ".join(gives) if at > 0 else str(rule["text"]), int(spoils.have[id]) - spoils.needed(id, at), spoils.needed(id, at + 1) - spoils.needed(id, at)] + (" · %d left for weapons" % spoils.unspent(id))).name = "Material_" + id
	if spoils.waiting > 0:
		_won_line(card, {"icon": "people"}, "%d set free" % spoils.waiting, "They come as soon as there is a free bed").name = "Waiting"

func _won_line(card: Control, rule: Dictionary, title: String, text: String) -> Control:
	var line := Kit.row(card, 10)
	Kit.picture(line, Kit.texture(str(rule["icon"])), 30, Kit.TITLE)
	var words := Kit.column(line, 0)
	Kit.title(words, title, 17)
	Kit.label(words, text, 15, Kit.QUIET, true)
	return line

func _grid(id: String) -> GridContainer:
	var tiles := GridContainer.new()
	tiles.name = id
	tiles.columns = 4
	for side in ["h_separation", "v_separation"]:
		tiles.add_theme_constant_override(side, 6)
	page.add_child(tiles)
	return tiles

## One kind of thing: its picture, how many you have, and how worn the best of them is.
func _kind_tile(tiles: Control, sim, id: String) -> void:
	var rule: Dictionary = sim.gear.rule(id)
	var own := _own(sim, id)
	var b := Kit.tile(tiles, Kit.texture(str(rule["icon"])), str(rule["name"]), id == kind, func():
		kind = id
		_key = "")
	b.name = "Tile_" + id
	b.custom_minimum_size = Vector2(100, 92)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words: VBoxContainer = b.get_child(0)
	if own.is_empty():
		words.get_child(0).modulate.a = 0.45
		return
	if sim.gear.wearer(own[0]) == "hero" or own.size() > 1:
		var line := Kit.row(words, 4)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if sim.gear.wearer(own[0]) == "hero":
			Kit.picture(line, Kit.texture("check"), 18, Kit.GOOD)
		if own.size() > 1:
			Kit.label(line, "×%d" % own.size(), 15, Kit.QUIET)

## What you own of a kind: what you wear first, then what lies spare (the best first), then what guards carry.
func _own(sim, id: String) -> Array:
	var gear = sim.gear
	var rank := {"hero": 0, "": 1, "guard": 2}
	var own: Array = gear.items.keys().filter(func(item): return gear.items[item]["kind"] == id and not _lent(sim, item))
	own.sort_custom(func(a, b):
		var ka := [rank[gear.wearer(a)], -gear.mark_of(a), -gear.left(a), a]
		var kb := [rank[gear.wearer(b)], -gear.mark_of(b), -gear.left(b), b]
		return ka < kb)
	return own

## One button for everything that is worn, with what it takes.
func _repair_all(sim) -> void:
	var plan: Dictionary = sim.gear.repair_plan()
	if plan["all"] == 0:
		return
	var many: int = plan["ids"].size()
	var bought: Dictionary = sim.gear.repair_plan(true) if many < plan["all"] else plan
	var by_coins: bool = bought["ids"].size() > many
	if many == 0 and not by_coins:
		var short := Kit.amount(page, Kit.texture("wrench"), "%d worn, no goods to repair" % plan["all"], Kit.WARN, 16, 24)
		short.name = "RepairShort"
		return
	var row := Kit.row(page, 8)
	row.name = "Repairs"
	var line := Kit.flow(row, 12)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for good in plan["cost"]:
		Kit.good_amount(line, good, str(int(plan["cost"][good])))
	if many == 0:
		row.hide()
	else:
		Kit.button(row, "Repair all" if many == plan["all"] else "Repair %d of %d" % [many, plan["all"]], func(): command.emit({"cmd": "gear", "action": "repair_all"}), true, Kit.texture("wrench"), 160).name = "RepairAll"
	if by_coins: # the rest, or as much of it as the coins pay for
		var second := Kit.row(page, 8)
		var all: bool = bought["ids"].size() == plan["all"]
		Kit.label(second, "Repair all, missing goods for coins" if all else "Repair %d of %d, missing goods for coins" % [bought["ids"].size(), plan["all"]], 15, Kit.QUIET, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Kit.coin_button(second, int(bought["coins"]), true, func(): command.emit({"cmd": "gear", "action": "repair_all", "coins": true}), 160)

## One of the three slots: picture, what is on, how worn it is.
func _slot(parent: Control, sim, id: String) -> void:
	var item := int(sim.gear.worn[id])
	var b := Button.new()
	b.name = "Slot_" + id
	b.toggle_mode = true
	b.set_pressed_no_signal(id == slot)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 70
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = NAMES[id]
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, Kit.key())
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.PICKED, Kit.PICKED_EDGE, 14, 3, 8))
	b.pressed.connect(func():
		slot = id
		kind = ""
		_key = "")
	parent.add_child(b)
	var line := Kit.row(b, 10)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	var rule: Dictionary = sim.gear.item_rule(item)
	Kit.picture(line, Kit.texture(str(rule.get("icon", SLOTS[id]))), 42).modulate.a = 0.4 if rule.is_empty() else 1.0
	var words := Kit.column(line, 4)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.label(words, sim.gear.name_of(item) if not rule.is_empty() else str(EMPTY[id]), 17, Kit.QUIET if rule.is_empty() else Kit.TEXT)
	if not rule.is_empty():
		_bar(words, sim.gear.left(item))

static func _bar(parent: Control, share: float, height: int = 10) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = share
	bar.custom_minimum_size = Vector2(60, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.bar_look(bar, Kit.FINE_FILL if share > 0.5 else (Kit.WARN_FILL if share > 0.2 else Kit.BAD_FILL))
	parent.add_child(bar)
	return bar

## Everything of one kind: what it does, the ones you own, and making another.
@warning_ignore("shadowed_variable")
func _kind(sim, kind: String) -> void:
	var gear = sim.gear
	var rule: Dictionary = gear.rule(kind)
	var own := _own(sim, kind)
	var c := Kit.card(page)
	c.get_parent().name = "Kind_" + kind
	var head := Kit.row(c, 10)
	Kit.picture(head, Kit.texture(str(rule["icon"])), 54 if rule.has("damage") else 42)
	if rule.has("damage"):
		# Two short lines: the name and whom it hits, then the numbers, always in the same order.
		var words := Kit.column(head, 2)
		var line := Kit.row(words, 8)
		Kit.title(line, str(rule["name"]), 20)
		Kit.space(line)
		var hits: Array = HITS[str(rule["look"])]
		Kit.amount(line, Kit.texture(hits[0]), hits[1], Kit.GOOD, 15, 22, Kit.GOOD).name = "Hits"
		var numbers := Kit.flow(words, 14)
		Kit.amount(numbers, Kit.texture("swords"), str(int(rule["damage"])), Kit.TEXT, 17, 24).tooltip_text = "Damage"
		Kit.amount(numbers, Kit.texture("target"), "%.1f m" % float(rule["reach"]), Kit.TEXT, 17, 24).tooltip_text = "Reach"
		Kit.amount(numbers, Kit.texture("clock"), "%.1f s" % (float(rule["windup"]) + float(rule["recover"])), Kit.TEXT, 17, 24).tooltip_text = "Seconds a blow"
		if int(rule["ammo"]) > 0:
			var short: bool = sim.strategy.ammo_total() < int(rule["ammo"])
			Kit.good_amount(numbers, "ammo", str(int(rule["ammo"])), Kit.WARN if short else Kit.TEXT, 17, 24).tooltip_text = "Ammo a shot"
		if rule.has("powder"):
			var none: bool = sim.inventory.available("powder") < int(rule["powder"])
			Kit.good_amount(numbers, "powder", str(int(rule["powder"])), Kit.WARN if none else Kit.TEXT, 17, 24).tooltip_text = "Powder a shot"
	else:
		Kit.title(head, str(rule["name"]), 20)
		Kit.space(head)
	if rule.has("block"):
		Kit.amount(head, Kit.texture("shield"), "%d%%" % roundi(float(rule["block"]) * 100.0)).tooltip_text = "Damage you do not take"
	elif rule.has("speed"):
		Kit.amount(head, Kit.texture("footprints"), "+%d%%" % roundi((float(rule["speed"]) - 1.0) * 100.0)).tooltip_text = "Walking speed"
	if rule.has("habit"):
		Kit.label(c, str(rule["habit"]["text"]), 16, Kit.TEXT, true).name = "Habit"
	if rule.has("damage") and sim.settlement.land.number != 0 and not sim.fits.prey(kind).is_empty():
		var prey := Kit.flow(c, 6)
		prey.name = "Prey"
		Kit.label(prey, "In nests +%d%% on" % roundi((float(sim.fits.cfg["right"]) - 1.0) * 100.0), 15, Kit.GOOD)
		for foe in sim.fits.prey(kind):
			Kit.picture(prey, Kit.enemy_texture(foe), 28).tooltip_text = str(gear.cfg["enemies"][foe]["name"])
	if rule.has("move"):
		var best := 1
		for id in own:
			best = maxi(best, gear.mark_of(id))
		var move := Kit.row(c, 8)
		move.name = "Move"
		Kit.amount(move, Kit.texture("star"), str(rule["move"]["name"]), Kit.GOOD, 17, 22, Kit.GOOD)
		Kit.label(move, "Every %s blow. %s" % ["2nd" if sim.moves.every() == 2 else "3rd" if sim.moves.every() == 3 else "%dth" % sim.moves.every(), sim.moves.text(kind, best)], 15, Kit.TEXT, true)
	if sim.settlement.land.number != 0:
		for good in rule.get("gathers", {}):
			var mark := 1
			for id in own:
				mark = maxi(mark, gear.mark_of(id))
			Kit.amount(c, Kit.good_texture(good), "You gather %s %d%% faster, also with it in the bag" % [good, roundi(float(rule["gathers"][good]) * mark * 100.0)], Kit.GOOD, 15, 24).name = "Gathers"
	if kind in sim.gear.cfg["marks_on"]["weapons"]:
		Kit.label(c, "Gun parts make it better without an end. Better guns also count on trips", 15, Kit.QUIET, true).name = "GunParts"
	# The one you wear and the best spare one; the rest is a number.
	var with_guards: int = own.filter(func(id): return gear.wearer(id) == "guard").size()
	var here: Array = own.filter(func(id): return gear.wearer(id) != "guard")
	var shown: Array = here.slice(0, 2)
	for id in shown:
		_item(c, sim, id)
	if not shown.is_empty():
		_improve(c, sim, shown[0])
	if rule.has("forms"):
		_forms(c, sim, rule, shown[0] if not shown.is_empty() else 0)
	var more: PackedStringArray = []
	if here.size() > shown.size():
		more.append("%d more spare" % (here.size() - shown.size()))
	if with_guards > 0:
		more.append("%d with guards" % with_guards)
	if not more.is_empty():
		Kit.label(c, " · ".join(more), 15, Kit.QUIET).name = "More"
	if rule.has("master") and not sim.masters.gives(str(rule["master"])):
		Kit.amount(c, Kit.texture("lock"), "First: a Master of the %s" % str(rule["master"]).capitalize(), Kit.QUIET, 15, 22)
		return
	var asks: Dictionary = sim.fine.wanted_by(kind) if sim.fine.on() else {}
	if not asks.is_empty():
		var enough: bool = sim.fine.enough_for(kind)
		var words := "%d fine %s: starts as %s II" % [int(asks["n"]), Kit.words(asks["good"]).to_lower(), rule["name"]]
		Kit.amount(c, Kit.good_texture(asks["good"]), words if enough else "%s. You have %d" % [words, sim.fine.there(asks["good"])], Kit.GOOD if enough else Kit.QUIET, 15, 24).name = "Fine"
	_price(c, sim, rule["cost"], 0, "Make" if own.is_empty() else "Make one more", "Make_" + kind, "", own.is_empty(), {"cmd": "gear", "action": "buy", "kind": kind})

## The gun of a fighter who is here for one attack is not yours.
static func _lent(sim, id: int) -> bool:
	var g = sim.guards.with_gun(id)
	return g != null and g.stay != ""

## One thing you own: how worn, who has it, Use, Repair.
func _item(parent: Control, sim, id: int) -> void:
	var gear = sim.gear
	var who: String = gear.wearer(id)
	var row := Kit.row(parent, 8)
	row.name = "Item_%d" % id
	if who == "hero":
		Kit.picture(row, Kit.texture("check"), 22, Kit.GOOD)
	elif who == "guard":
		Kit.label(row, sim.guards.with_gun(id).title, 15, Kit.QUIET)
	if gear.form_of(id) != "":
		Kit.picture(row, Kit.texture(gear.FORMS[gear.form_of(id)][0]), 22).tooltip_text = gear.name_of(id)
	if gear.mark_of(id) > 3: # a gun can go on without an end
		Kit.amount(row, Kit.texture("star"), gear.roman(gear.mark_of(id)), Kit.GOOD, 17, 20)
	else:
		for i in gear.mark_of(id) - 1:
			Kit.picture(row, Kit.texture("star"), 20)
	if gear.mark_of(id) > 1:
		Kit.amount(row, Kit.texture("swords"), str(int(gear.weapon_of(id)["damage"])), Kit.GOOD, 17, 22).tooltip_text = "Damage"
	_bar(row, gear.left(id), 14)
	if gear.broken(id):
		Kit.label(row, "Broken", 15, Kit.WARN)
	if who != "hero":
		Kit.button(row, "Use", func(): command.emit({"cmd": "gear", "action": "wear", "id": id, "guard": 0}), false, null, 74).name = "Use"
	elif slot != "weapon":
		Kit.button(row, "", func(): command.emit({"cmd": "gear", "action": "off", "slot": slot}), false, Kit.texture("close"), 48).tooltip_text = "Take off"

## The two forms a weapon of mark III can take: what each is for, what it does, and its price. Before that, only what
## will be there. `id`: the one in hand, else the best spare one (0 = none).
func _forms(parent: Control, sim, rule: Dictionary, id: int) -> void:
	var gear = sim.gear
	var from := int(gear.cfg["forms"]["mark"])
	var box := Kit.column(parent, 6)
	box.name = "Forms"
	var able: bool = id > 0 and gear.mark_of(id) >= from
	Kit.label(box, "Take one of two forms. You can change it later" if able else "At %s it takes one of two forms:" % gear.roman(from), 15, Kit.QUIET, true)
	for form in gear.FORMS:
		var f: Dictionary = rule["forms"][form]
		var has: bool = able and gear.form_of(id) == form
		var row := Kit.row(box, 8)
		row.name = "Form_" + form
		Kit.picture(row, Kit.texture(gear.FORMS[form][0]), 28)
		var words := Kit.column(row, 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := Kit.row(words, 6)
		Kit.title(head, str(f["name"]), 17)
		Kit.label(head, gear.FORMS[form][1], 15, Kit.GOOD)
		Kit.label(words, str(f["text"]), 15, Kit.TEXT, true)
		if not able:
			continue
		var now: Dictionary = gear.formed(rule, f)
		var figures := Kit.flow(words, 12)
		Kit.amount(figures, Kit.texture("swords"), str(roundi(float(now["damage"]) * gear.sharp(id))), Kit.TEXT, 15, 20).tooltip_text = "Damage"
		Kit.amount(figures, Kit.texture("target"), "%.1f m" % float(now["reach"]), Kit.TEXT, 15, 20).tooltip_text = "Reach"
		Kit.amount(figures, Kit.texture("clock"), "%.1f s" % (float(now["windup"]) + float(now["recover"])), Kit.TEXT, 15, 20).tooltip_text = "Seconds a blow"
		if has:
			Kit.picture(row, Kit.texture("check"), 26, Kit.GOOD).name = "Has"
			continue
		var asked: Dictionary = gear.form_price(id, form)
		for what in f["cost"]:
			var material: Dictionary = sim.spoils.data["materials"][what]
			Kit.amount(figures, Kit.texture(str(material["icon"])), "%s %d/%d" % [material["name"], int(asked["pays"][what]), int(f["cost"][what])], Kit.TEXT if asked["own"] else Kit.WARN, 15, 20)
		var cmd := {"cmd": "gear", "action": "form", "id": id, "form": form}
		if asked["own"]:
			Kit.button(row, "Take", func(): command.emit(cmd), true, null, 80).name = "Take"
		else:
			Kit.coin_button(row, int(asked["coins"]), bool(asked["ok"]), func(): command.emit(cmd.merged({"coins": true}))).name = "Take"

## The next mark: shown once the town has Engineers; without the right Master it says who is missing.
func _improve(parent: Control, sim, id: int) -> void:
	var cost: Dictionary = sim.gear.improve_cost(id)
	if cost.is_empty() or not sim.masters.open():
		return
	var why: String = sim.gear.improve_problem(id)
	if why != "":
		Kit.amount(parent, Kit.texture("lock"), why, Kit.QUIET, 15, 22)
		return
	var next: int = sim.gear.mark_of(id) + 1
	Kit.label(parent, "%s: %s" % [sim.gear.roman(next), sim.moves.text(str(sim.gear.items[id]["kind"]), next) if next <= 3 else "%d%% more damage, lasts longer" % roundi(float(sim.gear.cfg["marks_on"]["damage"]) * 100.0)], 15, Kit.QUIET, true).name = "NextMove"
	_price(parent, sim, cost, 0, "Mark %s" % sim.gear.roman(next), "Improve", "star", true, {"cmd": "gear", "action": "improve", "id": id})

func _repair(parent: Control, sim, id: int, cost: Dictionary) -> void:
	_price(parent, sim, cost, 0, "Repair", "Repair", "wrench", sim.gear.left(id) < 0.35, {"cmd": "gear", "action": "repair", "id": id})

## What it costs, the button that takes goods, and with goods short a second one that pays those in coins. A short good
## is written have/need. A fee in coins that is always asked stands with the goods.
func _price(parent: Control, sim, cost: Dictionary, coins: int, caption: String, id: String, icon: String, main: bool, cmd: Dictionary) -> Button:
	var asked: Dictionary = sim.gear.price(cost, coins)
	var row := Kit.row(parent, 8)
	var line := Kit.flow(row, 12)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for good in cost:
		var have: int = sim.inventory.available(good)
		var need := int(cost[good])
		Kit.good_amount(line, good, str(need) if have >= need else "%d/%d" % [have, need], Kit.TEXT if have >= need else Kit.WARN)
	if coins > 0:
		Kit.coins(line, str(coins), Kit.COIN if coins <= int(sim.neighbors.coins) else Kit.WARN)
	var b := Kit.button(row, caption, func(): command.emit(cmd), main and bool(asked["own"]), Kit.texture(icon) if icon != "" else null, 112)
	b.name = id
	b.disabled = not asked["own"]
	if int(asked["missing"]) > 0:
		var paid := cmd.duplicate()
		paid["coins"] = true
		Kit.coin_button(row, int(asked["coins"]), bool(asked["ok"]), func(): command.emit(paid))
	return b

# --- guards ---------------------------------------------------------------------------------------
func _guards(sim) -> void:
	var guards = sim.guards
	var own: Array = guards.own()
	if not guards.units.is_empty():
		var orders := Kit.row(page)
		orders.name = "Orders"
		for row in [["home", "Defend", "shield"], ["follow", "Follow me", "footprints"]]:
			var id: String = row[0]
			var b := Kit.button(orders, row[1], func(): command.emit({"cmd": "guards", "action": "order", "value": id}), false, Kit.texture(row[2]))
			b.name = "Order_" + id
			b.toggle_mode = true
			b.set_pressed_no_signal(guards.order == id)
	if own.size() < guards.units.size():
		_lent_row(guards)
	_repair_all(sim)
	var better: int = sim.gear.arm_plan().size()
	if better > 0:
		Kit.button(page, "Give out %d better gun%s" % [better, "" if better == 1 else "s"], func(): command.emit({"cmd": "gear", "action": "arm_best"}), false, Kit.texture("crosshair")).name = "ArmBest"
	# Two in a row; the picked one opens under its row.
	for i in range(0, own.size(), 2):
		var pair := Kit.row(page, 6)
		for g in own.slice(i, i + 2):
			_guard_tile(pair, sim, g)
		if own.size() - i == 1:
			Kit.space(pair)
		for g in own.slice(i, i + 2):
			if g.id == arming:
				_guard(sim, g)
	Kit.label(page, "Hire", 15, Kit.QUIET)
	var kinds: Array = guards.cfg["guards"].keys()
	if not hiring in kinds:
		hiring = kinds[0]
		for id in kinds:
			if guards.hire_problem(id) == "":
				hiring = id
				break
	var tiles := _grid("Hires")
	for id in kinds:
		var rule: Dictionary = guards.rule(id)
		var far: bool = rule.has("from") and not sim.neighbors.found(str(rule["from"]))
		var b := Kit.tile(tiles, Kit.texture("lock" if far else str(rule["icon"])), str(rule["name"]), id == hiring, func():
			hiring = id
			_key = "")
		b.name = "HireTile_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 100
	_hire(sim, hiring)

## Hired help and friends: who they are, and that they leave again. Nothing to change on them.
func _lent_row(guards) -> void:
	var c := Kit.card(page, 6)
	c.get_parent().name = "Lent"
	Kit.label(c, "For this attack", 15, Kit.QUIET)
	var line := Kit.flow(c, 16)
	var many := {}
	for g in guards.units:
		if g.stay != "":
			many[[g.stay, g.kind]] = many.get([g.stay, g.kind], 0) + 1
	for who in many:
		var rule: Dictionary = guards.rule(who[1])
		var one := Kit.amount(line, Kit.texture(str(rule["icon"])), "%s ×%d" % [rule["name"], many[who]] if many[who] > 1 else str(rule["name"]), Kit.TEXT, 16, 24, GearLook.GUARD[who[1]].lightened(0.35))
		# A friend from a village, or paid with coins.
		Kit.picture(one, Kit.texture("handshake" if who[0] == "friend" else "coins"), 22)

## A guard in one glance: who, how healthy, which gun and how worn it is.
func _guard_tile(parent: Control, sim, g) -> void:
	var gear = sim.gear
	var b := Button.new()
	b.name = "Guard_%d" % g.id
	b.toggle_mode = true
	b.set_pressed_no_signal(arming == g.id)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 66)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.picks(b, 6)
	b.pressed.connect(func():
		arming = 0 if arming == g.id else g.id
		_sure = 0
		_key = "")
	parent.add_child(b)
	var line := Kit.row(b, 8)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	Kit.picture(line, Kit.texture(str(sim.guards.rule(g.kind)["icon"])), 36)
	var words := Kit.column(line, 4)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(words, 4)
	var name_label := Kit.label(top, g.title, 16)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var state := _state(sim, g)
	if state != "":
		Kit.label(top, state, 14, Kit.WARN)
	_bar(words, float(g.hp) / g.max_hp, 8)
	var gun: Dictionary = gear.item_rule(g.gun)
	var arm := Kit.column(line, 2)
	arm.size_flags_horizontal = Control.SIZE_SHRINK_END
	arm.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.picture(arm, Kit.texture(str(gun.get("icon", "crosshair"))), 32).modulate.a = 0.4 if gun.is_empty() else 1.0
	if not gun.is_empty():
		_bar(arm, gear.left(g.gun), 6).custom_minimum_size.x = 36

static func _state(sim, g) -> String:
	return "Out" if g.squad > 0 else "Away" if g.away or sim.trips.has(g.id) else ("Down" if g.state == "down" else ("→ %s" % sim.neighbors.stop_name(g.road) if g.road != "" else ""))

func _guard(sim, g) -> void:
	var gear = sim.gear
	var c := Kit.card(page)
	c.get_parent().name = "GuardCard_%d" % g.id
	var name_row := Kit.row(c, 8)
	Kit.title(name_row, g.title, 20)
	Kit.label(name_row, "%s · %s" % [str(sim.guards.rule(g.kind)["name"]), gear.name_of(g.gun) if gear.items.has(g.gun) else "No gun"], 15, Kit.QUIET)
	for i in sim.guards.stripes(g):
		Kit.picture(name_row, Kit.texture("star"), 18)
	# The gun of this guard: repair it, take a spare one, or let the guard go.
	var cost: Dictionary = gear.repair_cost(g.gun)
	if not cost.is_empty():
		_repair(c, sim, g.gun, cost)
	_improve(c, sim, g.gun)
	# One of each kind of gun he could have: the best that lies spare, or yours.
	var offered := {}
	for id in gear.items:
		if id == g.gun or not bool(gear.item_rule(id).get("guard", false)) or gear.wearer(id) == "guard":
			continue
		var like := [gear.items[id]["kind"], gear.mark_of(id), gear.wearer(id)]
		if not offered.has(like) or gear.left(id) > gear.left(offered[like]):
			offered[like] = id
	for id in offered.values():
		var spare := Kit.row(c, 8)
		Kit.picture(spare, Kit.texture(str(gear.item_rule(id)["icon"])), 24)
		Kit.label(spare, gear.name_of(id) + (" (yours)" if gear.wearer(id) == "hero" else ""), 16)
		_bar(spare, gear.left(id))
		Kit.button(spare, "Give", func(): command.emit({"cmd": "gear", "action": "wear", "id": id, "guard": g.id}), false, null, 90).name = "Give_%d" % id
	var foot := Kit.row(c)
	Kit.space(foot)
	var sure: bool = _sure == g.id
	var go := Kit.button(foot, "Really let go?" if sure else "Let go", func():
		if _sure == g.id:
			_sure = 0
			arming = 0
			command.emit({"cmd": "guards", "action": "dismiss", "id": g.id})
		else:
			_sure = g.id
		_key = "", false, null, 140)
	go.name = "LetGo"

func _hire(sim, kind: String) -> void:
	var rule: Dictionary = sim.guards.rule(kind)
	var far: bool = rule.has("from") and not sim.neighbors.found(str(rule["from"]))
	var gun: Dictionary = sim.gear.rule(str(rule["gun"]))
	var c := Kit.card(page)
	c.get_parent().name = "Hire_" + kind
	var head := Kit.row(c, 10)
	Kit.picture(head, Kit.texture("lock" if far else str(rule["icon"])), 44)
	var words := Kit.column(head, 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.title(words, str(rule["name"]), 20, Kit.QUIET if far else Kit.TITLE)
	Kit.label(words, str(rule["text"]), 15, Kit.QUIET, true)
	var danger: Dictionary = sim.trips.danger_for(kind) if sim.out.on() else {}
	if not danger.is_empty():
		Kit.amount(words, Kit.texture(str(danger["icon"])), "Trips: %s" % str(danger["name"]).to_lower(), Kit.GOOD, 15, 20).name = "Handles"
	Kit.amount(head, Kit.texture("heart"), str(int(rule["hp"])), Kit.TEXT, 17, 24).tooltip_text = "Health"
	Kit.amount(head, Kit.texture("target"), "%.0f m" % (float(gun["reach"]) * float(rule["reach"]))).tooltip_text = "Reach"
	if far:
		Kit.label(c, "Lives in %s. Find that village." % sim.neighbors.def(str(rule["from"]))["name"], 15, Kit.QUIET, true)
		return
	var b := _price(c, sim, sim.guards.hire_goods(kind), sim.guards.hire_coins(kind), "Hire", "Hire", "plus", true, {"cmd": "guards", "action": "hire", "kind": kind})
	var problem: String = sim.guards.hire_problem(kind)
	b.disabled = problem != ""
	b.tooltip_text = problem
	var by_coins := b.get_parent().get_node_or_null("BuyCoins") as Button
	if by_coins != null:
		by_coins.disabled = sim.guards.hire_problem(kind, true) != ""

# --- the hero as they look now ----------------------------------------------------------------------
func _dress_doll(sim) -> void:
	var on: Dictionary = sim.gear.worn
	var kinds: Array = SLOTS.keys().map(func(id): return str(sim.gear.items[on[id]]["kind"]) if int(on[id]) > 0 else "")
	if kinds == _shown_doll:
		return
	_shown_doll = kinds
	if _figure == null:
		_make_doll()
	if _figure == null:
		return
	_figure.set_meta("weapon", kinds[0])
	_figure.arms().for_picture = true
	PeopleLook.refresh(_figure)
	GearLook.hero(_figure, kinds[1], kinds[2])
	doll.render_target_update_mode = SubViewport.UPDATE_ONCE

func _make_doll() -> void:
	var stage := Node3D.new()
	doll.add_child(stage)
	_figure = ActorModel.create(stage, "hero_scavenger", 1.75, 0.0)
	if _figure == null:
		return
	_figure.rotation.y = 0.45
	_figure.play("idle")
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.5
	stage.add_child(camera)
	camera.position = Vector3(-0.06, 1.3, 4.0)
	camera.rotation.x = -0.08
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	sun.light_energy = 1.1
	stage.add_child(sun)
	var place := WorldEnvironment.new()
	place.environment = Environment.new()
	place.environment.background_mode = Environment.BG_COLOR
	place.environment.background_color = Color(0, 0, 0, 0)
	place.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	place.environment.ambient_light_color = Color("#cfe0d6")
	place.environment.ambient_light_energy = 0.7
	stage.add_child(place)
