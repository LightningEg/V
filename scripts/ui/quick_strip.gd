extends HBoxContainer
## The quick strip above the bottom bar (owner, 2026-12-22, after playing: "the inventory is very hard to reach, and
## the gear is also hard to reach because I have to click twice. Same thing with the backpack. I want a strip that
## has at least the icons of what we have"). Always there, everything one tap away: the weapons you own (a tap takes
## one in hand), armour and shoes, the backpack and the storage.
## What lies in both stands on goods_strip.gd at the top.
## The tiles are made once; a refresh that finds nothing changed costs one comparison.
signal weapon_picked(item: int)
signal gear_requested(slot: String)
signal store_requested(source: String)

const Kit = preload("res://scripts/ui/kit.gd")
const TouchSizes = preload("res://scripts/ui/touch_sizes.gd")
const MOST_WEAPONS := 4
const WEAR := {"armour": "shield", "shoes": "footprints"}
const NONE := {"armour": "No armour", "shoes": "Barefoot"}
const GAP := 4
const SIDE := Vector2(54, 62)
## The narrowest tile: with four weapons at the largest text there is no room for more.
const LEAST := 48.0
const FINE := Kit.FINE_FILL
const WORN := Kit.WARN_FILL
const BAD := Kit.BAD_FILL
## Width of the row (the HUD sets it).
var room := 516.0
var storage_shown := true
## Every tile that can be tapped, for a second finger while the first one holds the stick (mobile_controls).
var tiles: Array[Button] = []
var weapons: Array[Button] = []
var bag: Button
var store: Button
## Weapon kinds in the order of their tiles, so nothing jumps when another one is taken in hand.
var _kinds: Array = []
var _used: Dictionary = {}
var _uses := 0
var _skins: Dictionary = {}
var _key: Array = []
var _scale := 1.0
var _side := SIDE

func _init() -> void:
	add_theme_constant_override("separation", GAP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skins = {"plain": Kit.key(Kit.CARD, Kit.LIP, 14, 4), "held": Kit.key(Color("#ffe7a6"), Kit.PRIMARY_LIP, 14, 4), "none": Kit.key(Color(Kit.PAPER, 0.7), Color(Kit.LIP, 0.6), 14, 4), "down": Kit.skin(Kit.PICKED, Kit.PICKED_EDGE, 14, 3, 4)}
	for i in MOST_WEAPONS:
		var b := _tile("Weapon%d" % i, "sword")
		b.pressed.connect(func(): _tap_weapon(b))
		weapons.append(b)
	for slot in WEAR:
		var b := _tile("Wear_" + slot, WEAR[slot])
		b.pressed.connect(func(): gear_requested.emit(slot))
		set_meta(slot, b)
	bag = _tile("Backpack", "backpack")
	bag.pressed.connect(func(): store_requested.emit("cargo"))
	Kit.space(self)
	store = _tile("Storage", "package")
	store.pressed.connect(func(): store_requested.emit("stock"))

## A tile: a picture, a number under it, and a thin line at the bottom.
func _tile(id: String, art: String) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = SIDE
	for state in ["hover", "pressed", "normal"]:
		b.add_theme_stylebox_override(state, _skins["down" if state == "pressed" else "plain"])
	var row := Kit.row(b, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -10
	row.minimum_size_changed.connect(func(): _fit(b))
	var c := _cell(row, Kit.texture(art), 34)
	b.set_meta("icon", c.get_child(0))
	b.set_meta("text", c.get_child(1))
	var back := ColorRect.new()
	back.color = Kit.WELL
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	back.offset_left = 8
	back.offset_right = -8
	back.offset_top = -13
	back.offset_bottom = -8
	var bar := ColorRect.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.set_meta("bar", bar)
	add_child(b)
	tiles.append(b)
	return b

func _fit(b: Button) -> void:
	b.custom_minimum_size = _side.max(_row(b).get_combined_minimum_size() + Vector2(12, 10))

static func _row(b: Button) -> HBoxContainer:
	return b.get_child(0)

static func _cell(parent: Control, art: Texture2D, size: int) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", -2)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	Kit.picture(c, art, size).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Kit.label(c, "", 15).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return c

func _tap_weapon(b: Button) -> void:
	# The one in hand opens its page (repair, make another).
	if b.has_meta("held") and b.get_meta("held"):
		gear_requested.emit("weapon")
	else:
		weapon_picked.emit(int(b.get_meta("item", 0)))

func tile(id: String) -> Button:
	return get_node(id)

func text_of(b: Button) -> String:
	return b.get_meta("text").text

## `scale`: the text size, because the tiles grow with it.
func refresh(sim, scale: float) -> void:
	var gear = sim.gear
	var held := int(gear.worn["weapon"])
	var best := {}
	for id in gear.items:
		var kind: String = gear.items[id]["kind"]
		if not gear.cfg["weapons"].has(kind):
			continue
		if gear.form_of(id) != "": # another form is another weapon: both stand here to swap
			kind += ":" + gear.form_of(id)
		if (best.has(kind) and best[kind] == held) or sim.guards.with_gun(id) != null:
			continue
		if not best.has(kind) or id == held or [gear.mark_of(id), gear.left(id)] > [gear.mark_of(best[kind]), gear.left(best[kind])]:
			best[kind] = id
	var hand := ""
	for kind in best:
		if best[kind] == held:
			hand = kind
	var rows: Array = []
	var kinds: Array = best.keys()
	var all: Array = gear.cfg["weapons"].keys()
	kinds.sort_custom(func(a, b): return [all.find(a.get_slice(":", 0)), a] < [all.find(b.get_slice(":", 0)), b])
	for kind in _order(best, hand, kinds):
		rows.append([best[kind], kind, ceili(gear.left(best[kind]) * 16.0), best[kind] == held])
	var wears: Array = []
	for slot in WEAR:
		var id := int(gear.worn[slot])
		wears.append([id, str(gear.items[id]["kind"]) if id > 0 else "", ceili(gear.left(id) * 16.0)])
	var key := [rows, wears, sim.strategy.ammo_total(), sim.inventory.cargo_total(), sim.inventory.cargo_capacity, sim.inventory.stock_total(), sim.inventory.storage_capacity, storage_shown, room, scale]
	if key == _key:
		return
	_key = key
	if scale != _scale:
		# New letters are measured right only once they were laid out, so the next tick looks again.
		_key = []
		_scale = scale
		TouchSizes.apply(self, scale)
	var wide := LEAST if rows.size() == MOST_WEAPONS else SIDE.x
	if wide != _side.x:
		_side.x = wide
		tiles.map(_fit)
	for i in MOST_WEAPONS:
		weapons[i].visible = i < rows.size()
		if i < rows.size():
			_show_weapon(weapons[i], gear.rule(rows[i][1].get_slice(":", 0)), rows[i], int(key[2]))
			_form(weapons[i], gear, rows[i][1].get_slice(":", 1) if rows[i][1].contains(":") else "")
	for i in wears.size():
		var slot: String = WEAR.keys()[i]
		var b: Button = get_meta(slot)
		var rule: Dictionary = gear.rule(wears[i][1]) if wears[i][0] > 0 else {}
		_look(b, "plain" if not rule.is_empty() else "none", str(rule.get("icon", WEAR[slot])), str(rule.get("name", NONE[slot])))
		b.get_meta("icon").modulate.a = 1.0 if not rule.is_empty() else 0.4
		_text(b, "")
		_line(b, wears[i][2] / 16.0 if not rule.is_empty() else -1.0, _wear_color(wears[i][2]))
	var used: int = key[5]
	var cap := maxi(1, key[6])
	store.visible = storage_shown
	store.tooltip_text = "Storage %d/%d" % [used, cap]
	_text(store, str(used), Kit.BAD if used >= cap else Kit.TEXT)
	_line(store, float(used) / cap, BAD if used >= cap else (WORN if used * 10 >= cap * 9 else FINE))
	_fill_bag(key[3], key[4])

## Which weapon stands on which tile: a kind keeps its place. With more than fit, the one unused for longest makes room.
func _order(best: Dictionary, hand: String, all: Array) -> Array:
	_kinds = _kinds.filter(func(k): return best.has(k))
	if hand != "" and (_used.is_empty() or _used.get(hand, 0) != _uses):
		_uses += 1
		_used[hand] = _uses
	for kind in all:
		if best.has(kind) and not _kinds.has(kind) and _kinds.size() < MOST_WEAPONS:
			_kinds.append(kind)
	if hand != "" and not _kinds.has(hand):
		var oldest := 0
		for i in _kinds.size():
			if _used.get(_kinds[i], 0) < _used.get(_kinds[oldest], 0):
				oldest = i
		_kinds[oldest] = hand
	return _kinds

func _show_weapon(b: Button, rule: Dictionary, row: Array, ammo: int) -> void:
	b.set_meta("item", row[0])
	b.set_meta("held", row[3])
	_look(b, "held" if row[3] else "plain", str(rule["icon"]), str(rule["name"]))
	_text(b, str(ammo) if int(rule["ammo"]) > 0 else "", Kit.TEXT if ammo > 0 else Kit.BAD)
	_line(b, row[2] / 16.0, _wear_color(row[2]))

## A small sign in the corner: this form is for big ones, or for crowds.
func _form(b: Button, gear, form: String) -> void:
	var sign: TextureRect = b.get_meta("form") if b.has_meta("form") else null
	if sign == null:
		if form == "":
			return
		sign = Kit.picture(b, null, 20)
		sign.position = Vector2(3, 2)
		sign.size = Vector2(20, 20)
		b.set_meta("form", sign)
	sign.visible = form != ""
	if form != "":
		Kit.repaint(sign, Kit.texture(gear.FORMS[form][0]))

func _look(b: Button, skin: String, art: String, tip: String) -> void:
	b.tooltip_text = tip
	Kit.repaint(b.get_meta("icon"), Kit.item_texture(art))
	if b.get_meta("skin", "plain") != skin:
		b.set_meta("skin", skin)
		b.add_theme_stylebox_override("normal", _skins[skin])
		b.add_theme_stylebox_override("hover", _skins[skin])

static func _wear_color(step: int) -> Color:
	return FINE if step > 6 else (WORN if step > 2 else BAD)

static func _text(b: Button, value: String, color: Color = Kit.TEXT) -> void:
	var label: Label = b.get_meta("text")
	label.visible = value != ""
	if label.text != value:
		label.text = value
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)

## A share below nought hides the line; a worn-out thing shows an empty one.
static func _line(b: Button, share: float, color: Color) -> void:
	var bar: ColorRect = b.get_meta("bar")
	bar.get_parent().visible = share >= 0.0
	bar.anchor_right = clampf(share, 0.0, 1.0)
	bar.offset_right = 0.0
	bar.color = color if share > 0.0 else BAD
	bar.get_parent().color = Kit.WELL if share > 0.0 else Color(BAD, 0.45)

## What is in it stands on the goods strip (goods_strip.gd).
func _fill_bag(total: int, cap: int) -> void:
	bag.tooltip_text = "Backpack %d/%d" % [total, cap]
	_text(bag, "%d/%d" % [total, cap], Kit.WARN if total >= cap else (Kit.TEXT if total > 0 else Kit.QUIET))
	_line(bag, float(total) / maxi(1, cap) if total > 0 else -1.0, WORN if total >= cap else FINE)
