extends RefCounted
## The card behind "Take" at a store (owner, 2026-12-25: "I need to be able to take out what I want"): everything that
## lies there as pictures, a tap puts some of it into the bag. "Needed" lists what each build, upgrade and machine
## misses, each with its own Take (owner, 2026-12-26). "Take needed" is the old quick way: the next trip of all that. The rules live in scripts/sim/sim_hero_work.gd; the game stands still while the card is open.
const AskCard = preload("res://scripts/ui/ask_card.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const Art = preload("res://scripts/ui/art.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## How much one tap takes; the last one is as much as fits.
const AMOUNTS := [1, 5, 1000]
var world
var amount := 1000
var card
var holder := ""
var tiles: Dictionary = {} # good -> its button
var _counts: Dictionary = {}
var _steps: Array = []
var _bag: Label
var _track: Control
var rows: Dictionary = {} # key of HeroWork.wants -> its Take button
var _tabs: Array = []
var _pages: Array = []

func _init(owner_world) -> void:
	world = owner_world

func open() -> void:
	holder = HeroWork.storage_in_reach(world.sim)
	var goods: Dictionary = HeroWork.takeable(world.sim, holder)
	if goods.is_empty() or world.sim.combat_active or world.world_hq.card != null or AskCard.front(world.get_tree()) != null:
		return
	card = AskCard.new("Take from %s" % world._store_name(holder), Kit.texture("hand"), Kit.TITLE, "Take needed", "Close")
	card.name = "TakeCard"
	var top := Kit.row(card.body, 10)
	Kit.picture(top, Kit.texture("backpack"), 28)
	_bag = Kit.label(top, "", 18)
	_bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track := Kit.track(top)
	_track = track.get_parent() if track.get_parent() != top else track
	_steps = []
	for step in AMOUNTS:
		var b := Kit.button(track, "Max" if step == AMOUNTS[-1] else str(step), func():
			amount = step
			_show(), false, null, 58)
		b.toggle_mode = true
		Kit.tab(b)
		_steps.append(b)
	var tabs := Kit.track(card.body)
	_tabs = []
	_pages = [Kit.column(card.body, 6), Kit.flow(card.body, 8)]
	for i in 2:
		var b := Kit.button(tabs, ["Needed", "All goods"][i], show_page.bind(i), false, null, 48)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Kit.tab(b)
		_tabs.append(b)
	var list: Container = _pages[1]
	tiles = {}
	_counts = {}
	for good in Ledger.KINDS:
		if goods.has(good):
			var tile := Kit.tile(list, Kit.good_texture(good), Kit.words(good), false, pick.bind(good))
			tile.toggle_mode = false
			tile.custom_minimum_size = Vector2(106, 94)
			var count := Kit.label(tile.get_child(0), "", 16, Kit.QUIET)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tiles[good] = tile
			_counts[good] = count
	card.confirmed.connect(_take_needed)
	card.canceled.connect(close)
	_show()
	show_page(0 if rows.values().any(func(b): return b.visible) else 1)
	world.world_hq._open(card)

func close() -> void:
	if card == null:
		return
	card = null
	world.world_hq.close()

func show_page(index: int) -> void:
	for i in 2:
		_tabs[i].set_pressed_no_signal(i == index)
		_pages[i].visible = i == index
	_track.visible = index == 1 # how much a tap on a good takes

func pick(good: String) -> void:
	_do({"cmd": "hero", "action": "take", "good": good, "amount": amount})

func pick_for(key: String) -> void:
	_do({"cmd": "hero", "action": "take_for", "id": key})

func _do(command: Dictionary) -> void:
	if card == null or TouchScroll.dragged:
		return
	var done: Dictionary = world._run_command(command)
	if done["ok"]:
		world.sound.feedback("deposit")
	_show()
	if not done["ok"]:
		_bag.text += "  ·  " + str(done["reason"])
		_bag.add_theme_color_override("font_color", Kit.BAD)

func _take_needed() -> void:
	var done: Dictionary = world._run_command({"cmd": "hero", "action": "fetch"})
	close()
	world.notice = done["reason"]
	world._update_hud()

func _show() -> void:
	var sim = world.sim
	var goods: Dictionary = HeroWork.takeable(sim, holder)
	var full: bool = sim.inventory.cargo_total() >= sim.inventory.cargo_capacity
	_bag.text = "%d/%d" % [sim.inventory.cargo_total(), sim.inventory.cargo_capacity]
	_bag.add_theme_color_override("font_color", Kit.BAD if full else Kit.TEXT)
	for i in AMOUNTS.size():
		_steps[i].set_pressed_no_signal(AMOUNTS[i] == amount)
	for good in tiles:
		var left := int(goods.get(good, 0))
		var kept: bool = left == 0 and goods.has(good)
		_counts[good].text = "kept" if kept else str(left)
		tiles[good].modulate.a = 0.45 if left == 0 or full else 1.0
	var need: Dictionary = HeroWork.fetchable_goods(sim, holder)
	card.yes.visible = not need.is_empty()
	_show_rows(full)

func _show_rows(full: bool) -> void:
	var sim = world.sim
	rows = {}
	Kit.clear(_pages[0])
	for want in HeroWork.wants(sim, holder):
		var row := Kit.row(_pages[0], 8)
		var thumb := "res://assets/ui/thumbs/%s.png" % want["kind"]
		if ResourceLoader.exists(thumb):
			Kit.picture(row, Art.of(thumb), 44)
		var words := Kit.column(row, 2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var what := "input" if want["level"] < 0 else ("build" if want["level"] == 0 else "level %d" % want["level"])
		Kit.label(words, "%s · %s" % [BuildingInfo.name_of(world.config["content"], str(want["kind"])), what], 16, Kit.TEXT, true)
		var goods := Kit.flow(words, 10)
		for good in want["need"]:
			var can := int(want["can"].get(good, 0))
			var need := int(want["need"][good])
			Kit.good_amount(goods, good, str(need) if can >= need else "%d/%d" % [can, need], Kit.TEXT if can >= need else Kit.WARN, 16, 24)
		var b := Kit.button(row, "Take", pick_for.bind(want["key"]), true, null, 84)
		b.custom_minimum_size.y = 48
		b.visible = want["can"].values().any(func(n): return int(n) > 0)
		b.disabled = full
		rows[want["key"]] = b
	if rows.is_empty():
		Kit.label(_pages[0], "Nothing is missing", 16, Kit.QUIET)
