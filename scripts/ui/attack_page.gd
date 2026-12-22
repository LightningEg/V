extends VBoxContainer
## The page behind the skull chip: who comes, from where and when, and three ways to use coins instead of fighting.
## It shows what sim.raids.view() says and knows no rules. Every button asks the world for one raid command.
## Everything here is made once and only its numbers change: the page may stay open during a fight.
signal asked(action: String)
signal closed

const Kit = preload("res://scripts/ui/kit.gd")
const SIDE_TURN := {"north": 0.0, "east": 90.0, "south": 180.0, "west": 270.0}
const BOSS := Color("#ff9a80")
var title: Label
var purse: Label
var face: TextureRect
## Kind -> its tile.
var tiles: Dictionary = {}
## Action -> {row, icon, name, text, button}.
var offers: Dictionary = {}
var bring: Button
var _parts: Dictionary = {}
var _party: HFlowContainer
var _about: VBoxContainer
## The kind whose line is open; "" = none.
var _picked := ""
## The price that was asked about once: a second tap pays it, any other price asks again.
var _sure := 0
var _view: Dictionary = {}

func _init() -> void:
	add_theme_constant_override("separation", 8)
	var head := Kit.row(self, 8)
	face = Kit.picture(head, Kit.texture("skull"), 30, Kit.WARN)
	title = Kit.label(head, "", 20, Kit.TITLE)
	Kit.space(head)
	purse = Kit.coins(head, "0").get_child(1)
	Kit.button(head, "", func(): closed.emit(), false, Kit.texture("close"), 48).tooltip_text = "Close"
	var facts := Kit.row(self, 18)
	facts.name = "Facts"
	_parts["time"] = Kit.amount(facts, Kit.texture("clock"), "", Kit.TEXT, 17, 20, Kit.QUIET).get_child(1)
	var from := Kit.row(facts, 4)
	_parts["arrow"] = Kit.arrow(from, 20, Kit.QUIET)
	_parts["side"] = Kit.label(from, "", 17)
	_parts["power"] = Kit.amount(facts, Kit.texture("swords"), "", Kit.TEXT, 17, 20, Kit.QUIET).get_child(1)
	_parts["facts"] = facts
	_party = Kit.flow(self, 5)
	_party.name = "Party"
	_about = Kit.card(self, 2)
	var line := Kit.row(_about, 12)
	_parts["who"] = Kit.label(line, "", 17, Kit.TITLE)
	_parts["hp"] = Kit.amount(line, Kit.texture("heart"), "", Kit.TEXT, 16, 18, Kit.HEART).get_child(1)
	_parts["damage"] = Kit.amount(line, Kit.texture("swords"), "", Kit.TEXT, 16, 18, Kit.QUIET).get_child(1)
	_parts["text"] = Kit.label(_about, "", 15, Kit.QUIET, true)
	_offer("pay", "coins", Kit.COIN, "Pay them off")
	_offer("help", "users", Kit.TEXT, "Hire fighters")
	_offer("ammo", "", Color.WHITE, "Ammo")
	bring = Kit.button(self, "", func(): closed.emit(); asked.emit("bring"), false, Kit.texture("fast-forward"))
	bring.name = "Bring"
	bring.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bring.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed"]:
		bring.add_theme_stylebox_override(state, Kit.skin(Color(0, 0, 0, 0), Color(Kit.CARD_EDGE, 0.8), 10, 1, 6))
	for state in ["font_color", "icon_normal_color"]:
		bring.add_theme_color_override(state, Kit.QUIET)

func _offer(action: String, art: String, tint: Color, caption: String) -> void:
	var row := Kit.row(self, 10)
	row.name = "Offer_" + action
	Kit.picture(row, Kit.texture(art) if art != "" else Kit.good_texture(action), 26, tint)
	var words := Kit.column(row, -2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := Kit.label(words, caption, 17)
	var text := Kit.label(words, "", 15, Kit.QUIET)
	var b := Kit.button(row, "", func(): _tap(action), false, Kit.texture("coins"), 150)
	b.name = "Buy_" + action
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_constant_override("icon_max_width", 20)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(state, Kit.COIN)
	offers[action] = {"row": row, "name": head, "text": text, "button": b}

func _tap(action: String) -> void:
	if action == "pay":
		# Paying cannot be taken back, so the same button asks once more.
		if _sure != int(_view["pay"]):
			_sure = int(_view["pay"])
			_fill()
			return
		closed.emit()
	_sure = 0
	asked.emit(action)

## Opened: nothing is asked and nobody is picked yet, only a boss introduces itself.
func open(view: Dictionary) -> void:
	_sure = 0
	_view = view
	_picked = str(view["boss"]) if not view["here"] else ""
	_fill()

func refresh(view: Dictionary) -> void:
	_view = view
	_fill()

func _fill() -> void:
	var here: bool = _view["here"]
	var party: Dictionary = _view["party"]
	var boss := str(_view["boss"])
	if not party.has(boss):
		boss = ""
	var faces: Dictionary = _view["faces"]
	face.texture = Kit.enemy_texture(boss) if boss != "" else Kit.texture("skull")
	face.self_modulate = Color.WHITE if boss != "" else (BOSS if here else Kit.WARN)
	_put(title, ("%d left" % int(_view["left"])) if here else ("Boss: %s" % faces[boss]["name"] if boss != "" else "Next attack"))
	title.add_theme_color_override("font_color", BOSS if boss != "" or here else Kit.TITLE)
	_put(purse, str(_view["purse"]))
	_parts["facts"].visible = not here
	var seconds := ceili(float(_view["wait"]))
	_put(_parts["time"], "%d:%02d" % [seconds / 60, seconds % 60])
	_put(_parts["side"], str(_view["side"]).capitalize())
	_parts["arrow"].rotation = deg_to_rad(SIDE_TURN[_view["side"]] - 45.0)
	_put(_parts["power"], str(int(_view["points"])))
	if _picked != "" and not party.has(_picked):
		_picked = ""
	for kind in party:
		var b := _tile(kind, faces[kind])
		b.show()
		b.set_pressed_no_signal(kind == _picked)
		_put(b.get_meta("count"), str(party[kind]))
	for kind in tiles:
		if not party.has(kind):
			tiles[kind].hide()
	_about.get_parent().visible = _picked != ""
	if _picked != "":
		_put(_parts["who"], str(faces[_picked]["name"]))
		_put(_parts["hp"], str(faces[_picked]["hp"]))
		_put(_parts["damage"], str(faces[_picked]["damage"]))
		_put(_parts["text"], str(faces[_picked]["text"]))
	var pay := int(_view["pay"])
	if _sure != pay:
		_sure = 0
	_show_offer("pay", "Pay them off", pay, "", "They turn round" if here else "They stay away")
	if _sure > 0 and not offers["pay"]["button"].disabled:
		_put(offers["pay"]["button"], "Really pay %d?" % pay)
	var calls := int(_view["help_left"])
	_show_offer("help", "Hire %d fighters" % int(_view["help_size"]), int(_view["help"]), "No more for this attack" if calls <= 0 else "", "For this attack" if calls > 1 else "One last time")
	_show_offer("ammo", "%d ammo" % int(_view["ammo_lot"]), int(_view["ammo_price"]), "No room for %d" % int(_view["ammo_lot"]) if int(_view["ammo_room"]) < int(_view["ammo_lot"]) else "", "You have %d" % int(_view["ammo"]))
	bring.visible = not here
	_put(bring, "Bring them now  +%d" % int(_view["coins"]) if int(_view["coins"]) > 0 else "Bring them now")

## One way to spend coins: what it is, why not (when not), and the price on its button.
func _show_offer(action: String, caption: String, price: int, problem: String, text: String) -> void:
	var o: Dictionary = offers[action]
	var short := price - int(_view["purse"])
	if problem == "" and short > 0:
		problem = "%d coins short" % short
	_put(o["name"], caption)
	_put(o["text"], problem if problem != "" else text)
	o["text"].add_theme_color_override("font_color", Kit.WARN if problem != "" else Kit.QUIET)
	o["button"].disabled = problem != ""
	_put(o["button"], str(price))

func _tile(kind: String, about: Dictionary) -> Button:
	if tiles.has(kind):
		return tiles[kind]
	var b := Button.new()
	b.name = "Enemy_" + kind
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.CARD, BOSS if about["boss"] else Kit.CARD_EDGE, 10, 2 if about["boss"] else 1, 4))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.PICKED, Kit.PICKED_EDGE, 10, 3, 4))
	var c := Kit.column(b, 0)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(c, 3)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.picture(top, Kit.enemy_texture(kind), 30)
	b.set_meta("count", Kit.label(top, "", 17))
	Kit.label(c, str(about["name"]), 15, Kit.QUIET).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fit := func(): b.custom_minimum_size = Vector2(60, 58).max(c.get_combined_minimum_size() + Vector2(8, 8))
	c.minimum_size_changed.connect(fit)
	b.pressed.connect(func():
		_picked = "" if _picked == kind else kind
		_fill())
	_party.add_child(b)
	if about["boss"]:
		_party.move_child(b, 0)
	fit.call()
	tiles[kind] = b
	return b

static func _put(on: Control, text: String) -> void:
	if on.text != text:
		on.text = text
