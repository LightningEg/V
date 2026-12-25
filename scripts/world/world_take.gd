extends RefCounted
## The card behind "Take" at a store (owner, 2026-12-25: "I need to be able to take out what I want"): everything that
## lies there as pictures, a tap puts some of it into the bag. "Take needed" is the old quick way: what the building
## sites or machines miss. The rules live in scripts/sim/sim_hero_work.gd; the game stands still while the card is open.
const AskCard = preload("res://scripts/ui/ask_card.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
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
var _needed: HFlowContainer
var _need_row: VBoxContainer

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
	_steps = []
	for step in AMOUNTS:
		var b := Kit.button(track, "Max" if step == AMOUNTS[-1] else str(step), func():
			amount = step
			_show(), false, null, 58)
		b.toggle_mode = true
		Kit.tab(b)
		_steps.append(b)
	var list := Kit.flow(card.body, 8)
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
	_need_row = Kit.column(card.body, 4)
	Kit.label(_need_row, "Needed now", 15, Kit.QUIET)
	_needed = Kit.flow(_need_row, 14)
	card.confirmed.connect(_take_needed)
	card.canceled.connect(close)
	_show()
	world.world_hq._open(card)

func close() -> void:
	if card == null:
		return
	card = null
	world.world_hq.close()

func pick(good: String) -> void:
	if card == null or TouchScroll.dragged:
		return
	var done: Dictionary = world._run_command({"cmd": "hero", "action": "take", "good": good, "amount": amount})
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
	Kit.clear(_needed)
	for good in need:
		Kit.good_amount(_needed, good, str(int(need[good])), Kit.TEXT, 17, 26)
	_need_row.visible = not need.is_empty()
	card.yes.visible = not need.is_empty()
