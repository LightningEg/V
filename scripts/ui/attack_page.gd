extends VBoxContainer
## The page behind the skull chip: who is here, and three ways to use coins instead of fighting. When the next ones
## come, from where and how strong they are nobody knows (owner, 2026-12-23: "an element of surprise").
## It shows what sim.raids.view() says and knows no rules. Every button asks the world for one raid command.
## Everything here is made once and only its numbers change: the page may stay open during a fight.
signal asked(action: String)
signal closed
## The page that says what sets attacks off (Town -> Plan).
signal plan

const Kit = preload("res://scripts/ui/kit.gd")
const PlanPage = preload("res://scripts/ui/plan_page.gd")
const BOSS := Kit.BAD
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
var _leaves: VBoxContainer
var _things: HFlowContainer
var _left := ""
var _danger: VBoxContainer
var _bar: ProgressBar
## The kind whose line is open; "" = none.
var _picked := ""
## The price that was asked about once: a second tap pays it, any other price asks again.
var _sure := 0
var _view: Dictionary = {}

func _init() -> void:
	add_theme_constant_override("separation", 8)
	var head := Kit.row(self, 8)
	face = Kit.picture(head, Kit.texture("skull"), 44)
	title = Kit.title(head, "", 24)
	Kit.space(head)
	purse = Kit.coins(head, "0").get_child(1)
	Kit.close_button(head, func(): closed.emit())
	_party = Kit.flow(self, 5)
	_party.name = "Party"
	# What they leave when they are beaten.
	_leaves = Kit.card(self, 4)
	_leaves.get_parent().name = "Leaves"
	_parts["leaves"] = Kit.label(_leaves, "", 15, Kit.QUIET, true)
	_things = Kit.flow(_leaves, 12)
	_about = Kit.card(self, 2)
	var line := Kit.row(_about, 12)
	_parts["who"] = Kit.label(line, "", 17, Kit.TITLE)
	_parts["hp"] = Kit.amount(line, Kit.texture("heart"), "", Kit.TEXT, 16, 24).get_child(1)
	_parts["damage"] = Kit.amount(line, Kit.texture("swords"), "", Kit.TEXT, 16, 24).get_child(1)
	_parts["text"] = Kit.label(_about, "", 15, Kit.QUIET, true)
	# How dangerous it is by now, and what the next level brings: known ahead, so that a weapon can be ready.
	_danger = Kit.card(self, 4)
	_danger.get_parent().name = "Danger"
	var top := Kit.row(_danger, 8)
	_parts["level"] = Kit.title(top, "", 20)
	Kit.space(top)
	_parts["in"] = Kit.amount(top, Kit.texture("clock"), "", Kit.QUIET, 16, 22).get_child(1)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.01
	_bar.custom_minimum_size.y = 12
	Kit.bar_look(_bar, Kit.BAD_FILL)
	_danger.add_child(_bar)
	_parts["next"] = Kit.label(_danger, "", 16, Kit.TEXT, true)
	_parts["now"] = Kit.label(_danger, "", 15, Kit.QUIET, true)
	Kit.button(_danger, "What sets attacks off", func(): closed.emit(); plan.emit()).name = "Plan"
	_offer("pay", "coins", Kit.COIN, "Pay them off")
	_offer("help", "users", Kit.TEXT, "Hire fighters")
	_offer("ammo", "", Color.WHITE, "Ammo")
	bring = Kit.button(self, "", func(): closed.emit(); asked.emit("bring"), false, Kit.texture("fast-forward"))
	bring.name = "Bring"
	bring.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bring.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed"]:
		bring.add_theme_stylebox_override(state, Kit.skin(Color(0, 0, 0, 0), Kit.LIP, 14, 2, 6))
	for state in ["font_color", "icon_normal_color"]:
		bring.add_theme_color_override(state, Kit.QUIET)

func _offer(action: String, art: String, tint: Color, caption: String) -> void:
	var row := Kit.row(Kit.card(self, 0), 10)
	row.name = "Offer_" + action
	Kit.picture(row, Kit.texture(art) if art != "" else Kit.good_texture(action), 40, tint)
	var words := Kit.column(row, -2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := Kit.label(words, caption, 17)
	var text := Kit.label(words, "", 15, Kit.QUIET)
	var b := Kit.button(row, "", func(): _tap(action), true, Kit.texture("coins"), 140)
	b.name = "Buy_" + action
	b.add_theme_font_size_override("font_size", 17)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	_picked = ""
	_fill()

func refresh(view: Dictionary) -> void:
	_view = view
	_fill()

func _fill() -> void:
	var here: bool = _view["here"]
	var party: Dictionary = _view["party"] if here else {} # nobody knows who comes, or when
	_party.visible = here
	offers["pay"]["row"].get_parent().get_parent().visible = here
	_show_leaves(_view.get("leaves", {}) if here else {})
	var boss := str(_view["boss"])
	if not party.has(boss):
		boss = ""
	var faces: Dictionary = _view["faces"]
	face.texture = Kit.enemy_texture(boss) if boss != "" else Kit.texture("skull")
	_put(title, ("%d left" % int(_view["left"])) if here else ("No attack now"))
	title.add_theme_color_override("font_color", BOSS if boss != "" or here else Kit.TITLE)
	_put(purse, str(_view["purse"]))
	var level: Dictionary = _view.get("danger", {})
	_danger.get_parent().visible = not here and not level.is_empty()
	if not here and not level.is_empty():
		var left: float = level["seconds"]
		_put(_parts["level"], "Danger %d" % int(level["level"]))
		_parts["in"].get_parent().visible = is_finite(left)
		_put(_parts["in"], PlanPage._span(left) if is_finite(left) else "")
		_bar.value = float(level["part"]) if is_finite(left) else 1.0
		var news: Array = PlanPage.news_of(level["next"])
		_put(_parts["next"], "The highest level" if not is_finite(left) else "Next: " + (". ".join(PackedStringArray(news)) if not news.is_empty() else "everybody gets tougher"))
		_put(_parts["now"], "Strength of a big attack now: %d" % int(level["strength"]))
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
	_show_offer("ammo", "%d ammo" % int(_view["ammo_lot"]), int(_view["ammo_price"]), "No room for more" if int(_view["ammo_room"]) < 1 else "", "You have %d" % int(_view["ammo"]))
	bring.visible = not here
	_put(bring, "Bring them now  +%d" % int(_view["coins"]) if int(_view["coins"]) > 0 else "Bring them now")

## Only when it changed: a building fell, or somebody else is here.
func _show_leaves(leaves: Dictionary) -> void:
	_leaves.get_parent().visible = not leaves.is_empty()
	var key := var_to_str([leaves, _view.get("clean", false)])
	if key == _left or leaves.is_empty():
		return
	_left = key
	_put(_parts["leaves"], "They leave when beaten. " + ("Nothing broken so far: half as much again" if _view.get("clean", false) else "Something broke: the plain prize"))
	Kit.clear(_things)
	for row in _view["things"]:
		Kit.amount(_things, row[0], row[1], Kit.GOOD, 16, 24)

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
		b.add_theme_stylebox_override(state, Kit.key(Kit.CARD, Kit.BAD_FILL if about["boss"] else Kit.LIP, 14, 4))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.PICKED, Kit.PICKED_EDGE, 14, 3, 4))
	var c := Kit.column(b, 0)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(c, 3)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.picture(top, Kit.enemy_texture(kind), 40)
	b.set_meta("count", Kit.label(top, "", 17))
	Kit.label(c, str(about["name"]), 15, Kit.QUIET).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fit := func(): b.custom_minimum_size = Vector2(64, 68).max(c.get_combined_minimum_size() + Vector2(10, 14))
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
