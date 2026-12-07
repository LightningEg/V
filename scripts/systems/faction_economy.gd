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
var targets := {"wood":28,"scrap":22,"food":10}
var guard_posts := {}
var market_stage := 0
var health := {}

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
		health[i]="healthy"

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
	if not is_healthy(id) or not ["idle","wood","scrap","food","guard","transporter","operator","builder","generalist"].has(role):
		last_result = "Invalid assignment."
		return false
	assignments[id] = role
	if role!="guard":
		guard_posts.erase(id)
	if KINDS.has(role):
		first_assigned = true
	last_result = "Recruit %d assigned to %s." % [id+1,role]
	return true

func recruit(recovery: bool = false, rescue: bool = false) -> int:
	if living_count() >= max_recruits:
		last_result = "Population capacity reached."
		return -1
	var price_data: Dictionary = config["workers"]["recruit_cost"]
	var costs: Dictionary={"food":int(price_data["food"]),"gold":int(price_data["gold"])}
	if rescue:
		costs={"food":int(config["threats"]["rescue_food"])}
	elif recovery:
		costs=recovery_cost(costs)
		if costs.is_empty():
			last_result="Recovery only when gold is insufficient."
			return -1
	if not ledger.transact(costs,{}):
		last_result = "Recruitment needs surplus food and gold."
		return -1
	var id := recruited
	for slot in range(recruited):
		if health.get(slot)=="dead":
			id=slot
			break
	if id==recruited:
		recruited += 1
	assignments[id] = "idle"
	health[id]="healthy"
	guard_posts.erase(id)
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

# Direct non-transferable substitution. Only the missing gold for this goal is
# replaced by surplus materials, never credited to treasury. No repeat grant.
func recovery_cost(normal: Dictionary) -> Dictionary:
	var missing:=int(normal.get("gold",0))-ledger.gold()
	if missing<=0:
		return {}
	var result:=normal.duplicate()
	result["gold"]=ledger.gold()
	result["wood"]=int(result.get("wood",0))+missing*int(config["market"]["recovery_wood_per_gold"])
	return result

func on_claim(count: int) -> void:
	var stage:=count-1
	if stage<=market_stage:
		return
	# Only a new territory can unlock a new batch; no opening/closing or waiting.
	var units:=int(config["market"]["milestone_units"])*(stage-market_stage)
	var cap:=int(config["market"]["offer_units"])
	for kind in KINDS:
		buy_left[kind]=mini(cap,int(buy_left[kind])+units)
		sell_left[kind]=mini(cap,int(sell_left[kind])+units)
	market_stage=stage
	last_result="New finite market offers unlocked."

func set_target(kind: String, amount: int) -> bool:
	if not KINDS.has(kind) or amount<0 or amount>ledger.storage_capacity:
		last_result="Target must be within shared storage capacity."
		return false
	targets[kind]=amount
	last_result="%s target %d." % [kind.capitalize(),amount]
	return true

func assign_guard(id: int, post: String, valid_posts: Array) -> bool:
	if not is_healthy(id) or not valid_posts.has(post):
		last_result="Choose an existing guard post."
		return false
	for other in guard_posts:
		if other!=id and guard_posts[other]==post:
			last_result="This post already has an assigned recruit."
			return false
	assignments[id]="guard"
	guard_posts[id]=post
	last_result="Recruit %d assigned to %s." % [id+1,post]
	return true

func is_healthy(id: int) -> bool:
	return health.get(id,"")=="healthy"

func healthy_count() -> int:
	return health.values().count("healthy")

func living_count() -> int:
	return recruited-health.values().count("dead")

func injured_count() -> int:
	return health.values().count("injured")

func set_casualty(id: int, status: String) -> bool:
	if not is_healthy(id) or not status in ["injured","dead"] or healthy_count()<=int(config["recovery"]["healthy_floor"]):
		return false
	health[id]=status
	assignments[id]="idle"
	guard_posts.erase(id)
	return true

func heal(id: int, alternative: bool=false) -> bool:
	if health.get(id)!="injured":
		last_result="No injury to treat."
		return false
	var cost: Dictionary={"wood":int(config["threats"]["heal_wood"])} if alternative else {"food":int(config["threats"]["heal_food"])}
	if not ledger.transact(cost,{}):
		last_result="Treatment needs surplus materials."
		return false
	health[id]="healthy"
	last_result="Recruit treated. Assign a new role."
	return true
