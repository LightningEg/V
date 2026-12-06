extends RefCounted
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const KINDS = ["wood","scrap","food"]
var ledger: Ledger
var config: Dictionary
var buy_left := {}
var sell_left := {}
var recruited := 0
var max_recruits := 6
var contract_done := false
var assignments := {}
var first_assigned := false
var last_result := ""

func _init(stock: Ledger, settings: Dictionary) -> void:
	ledger = stock
	config = settings
	recruited = int(settings["workers"]["initial"])
	max_recruits = int(settings["workers"]["max"])
	for kind in KINDS:
		buy_left[kind] = int(settings["market"]["offer_units"])
		sell_left[kind] = int(settings["market"]["offer_units"])
	for i in range(recruited):
		assignments[i] = "idle"

func price(kind: String, side: String) -> int:
	if not KINDS.has(kind) or not ["buy","sell"].has(side):
		return 0
	return int(config["market"][kind][side])

func trade(kind: String, side: String, quantity: int) -> bool:
	if not KINDS.has(kind) or quantity <= 0 or not ["buy","sell"].has(side):
		last_result = "Invalid trade."
		return false
	var offers := buy_left if side == "buy" else sell_left
	if quantity > int(offers[kind]):
		last_result = "Market offer exhausted."
		return false
	var rate := price(kind, side)
	var cost := {"gold": rate * quantity} if side == "buy" else {kind: quantity}
	var reward := {kind: quantity} if side == "buy" else {"gold": rate * quantity}
	if not ledger.transact(cost, reward):
		last_result = "Trade blocked: check stock, protected reserve, gold or capacity."
		return false
	offers[kind] -= quantity
	last_result = "%s %d %s for %d gold." % [side.capitalize(),quantity,kind,rate*quantity]
	return true

func assign(id: int, role: String) -> bool:
	if not assignments.has(id) or not ["idle","wood","scrap","food","guard"].has(role):
		last_result = "Invalid assignment."
		return false
	assignments[id] = role
	if KINDS.has(role):
		first_assigned = true
	last_result = "Recruit %d assigned to %s." % [id+1,role]
	return true

func recruit() -> int:
	if recruited >= max_recruits:
		last_result = "Population capacity reached."
		return -1
	var price_data: Dictionary = config["workers"]["recruit_cost"]
	if not ledger.transact({"food":int(price_data["food"]),"gold":int(price_data["gold"])},{}):
		last_result = "Recruitment needs surplus food and gold."
		return -1
	var id := recruited
	recruited += 1
	assignments[id] = "idle"
	last_result = "Recruit %d joined." % (id+1)
	return id

func complete_contract() -> bool:
	if contract_done:
		last_result = "Contract already fulfilled."
		return false
	var c: Dictionary = config["market"]["contract"]
	if not ledger.transact({"wood":int(c["wood"]),"scrap":int(c["scrap"])},{"gold":int(c["gold"])}):
		last_result = "Contract blocked: reserve, material or treasury limit."
		return false
	contract_done = true
	last_result = "Supply contract completed: +%d gold." % int(c["gold"])
	return true
