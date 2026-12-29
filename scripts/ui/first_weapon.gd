extends "res://scripts/ui/ask_card.gd"
## The first weapon (owner, 2026-12-29: "Do the first weapon choice too"): three to pick from in the first moment of a run.
## Each says how it fights, for whom it is made and on which kinds of land those live. One tap takes it.
signal picked(kind: String)
const LANDS := {"forest": ["wood", "Woods"], "open": ["stone", "Rocks"], "scrap": ["scrap", "Scrapyards"], "farm": ["food", "Fields"]}

static func of(sim):
	var card = new("Your first weapon", Kit.texture("swords"), Kit.TITLE, "", "")
	card.name = "FirstWeapon"
	card._buttons.hide()
	for kind in sim.gear.cfg["fits"]["first"]:
		card._choice(sim, str(kind))
	return card

func _choice(sim, kind: String) -> void:
	var rule: Dictionary = sim.gear.rule(kind)
	var b := Kit.button(body, "", func():
		if Time.get_ticks_msec() - _since >= EARLY_MSEC:
			picked.emit(kind))
	b.name = "First_" + kind
	var line := Kit.row(b, 12)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	Kit.picture(line, Kit.texture(str(rule["icon"])), 54)
	var words := Kit.column(line, 4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.title(words, str(rule["name"]), 20)
	Kit.label(words, str(rule["habit"]["text"]), 15, Kit.TEXT, true)
	var where := Kit.flow(words, 10)
	for type in sim.fits.lands(kind):
		Kit.amount(where, Kit.good_texture(LANDS[type][0]), LANDS[type][1], Kit.TEXT, 15, 22)
	for prey in sim.fits.prey(kind):
		Kit.picture(where, Kit.enemy_texture(prey), 26).tooltip_text = str(sim.config["content"]["combat"]["enemies"][prey]["name"])
	var fits := func(): b.custom_minimum_size.y = maxf(96, line.get_combined_minimum_size().y + 20)
	line.minimum_size_changed.connect(fits)
	fits.call()

## There is always a weapon to pick: the back key does nothing.
func back() -> void:
	pass
