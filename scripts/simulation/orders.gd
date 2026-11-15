extends Node
## Authoritative founding and once-per-round commands; benefits are derived from hosts.
const Rules = preload("res://scripts/simulation/order_rules.gd")
const ORDER_TYPES = Rules.TYPES
@onready var registry = get_parent().get_node("CivilizationRegistry")
@onready var grid = get_parent().get_node("WorldGrid")
var busy = false
var last_error = ""

func _turn_error(actor: String) -> String:
	if busy: return "An order action is already in progress."
	if GameManager.current_age < 2: return "Orders unlock in Age 2."
	if not GameManager.is_deity_turn(actor): return "Wait for the acting deity's turn."
	return ""

func is_active(order: Dictionary) -> bool:
	return Rules.active(order, registry.civilizations, registry.cities)

func effects(civ_id: String, city_id: String = "") -> Dictionary:
	return Rules.effects(registry.orders, registry.civilizations, registry.cities, civ_id, city_id)

func founding_error(city_id: String, kind: String, title: String, description: String = "", actor: String = "player_deity") -> String:
	var reason = _turn_error(actor)
	if not reason.is_empty(): return reason
	var city = Rules.find(registry.cities, city_id)
	if city.is_empty(): return "Choose an inhabited city you own."
	var civ = Rules.find(registry.civilizations, city["civ_id"])
	if civ["creator_deity_id"] != actor: return "An order needs a city in a realm you founded."
	if civ.get("is_extinct", false) or city["is_ruined"] or city["population"] <= 0: return "Ruined or empty chapter cities cannot host new orders."
	if not ORDER_TYPES.has(kind): return "Choose a valid order role."
	if not Rules.valid_text(title.strip_edges(), 80): return "Give the order a single-line name of 1–80 characters."
	if not Rules.valid_text(description, 240, true): return "Keep the creed to a single line of at most 240 characters."
	for order in registry.orders:
		if order["name"].strip_edges().nocasecmp_to(title.strip_edges()) == 0: return "An order with this title already exists."
		if order["civ_id"] == civ["id"] and order["type"] == kind: return "This realm already has an order of that role."
	var cost = RulesEngine.get_power_cost("create_order", GameManager.current_age)
	if GameManager.get_deity_by_id(actor)["power"] < cost: return "Founding an order requires %d power." % cost
	return ""

func establish_order(city_id: String, kind: String, title: String, description: String = "", actor: String = "player_deity") -> Dictionary:
	last_error = founding_error(city_id, kind, title, description, actor)
	if not last_error.is_empty(): return {}
	busy = true
	if not GameManager.spend_power(actor, "create_order"):
		last_error = "The turn or available power changed."
		busy = false
		return {}
	var city = Rules.find(registry.cities, city_id)
	var order = {"id": "order_%d_%d" % [Time.get_ticks_usec(), randi()], "name": title.strip_edges(), "description": description.strip_edges(), "type": kind, "civ_id": city["civ_id"], "city_id": city_id, "creator_deity_id": actor, "founded_year": GameManager.current_year, "last_command_round": 0}
	registry.orders.append(order)
	var wealth_before = int(city.get("wealth", 0))
	city["wealth"] = mini(wealth_before + int(ORDER_TYPES[kind]["wealth"]), Rules.MAX_WEALTH)
	_log("%s founded %s in %s (%s); the chapter granted %d wealth." % [GameManager.get_deity_by_id(actor)["name"], order["name"], city["name"], ORDER_TYPES[kind]["name"], city["wealth"] - wealth_before], actor, "create_order", RulesEngine.get_power_cost("create_order", GameManager.current_age), order["id"])
	EventBus.order_established.emit(order.duplicate(true))
	registry.entities_changed.emit()
	busy = false
	last_error = ""
	return order

func command_error(order_id: String, army_id: String = "", actor: String = "player_deity") -> String:
	var reason = _turn_error(actor)
	if not reason.is_empty(): return reason
	var order = Rules.find(registry.orders, order_id)
	if order.is_empty() or order["creator_deity_id"] != actor: return "Choose an order you founded."
	if not is_active(order): return "This chapter is dormant: its host or realm no longer supports it."
	if int(order["last_command_round"]) >= GameManager.current_round: return "This order has already been commanded this round."
	var city = Rules.find(registry.cities, order["city_id"])
	var civ = Rules.find(registry.civilizations, order["civ_id"])
	if order["type"] != "knightly" and not army_id.is_empty(): return "This role commands its host or realm, not an army."
	match order["type"]:
		"knightly":
			var army = Rules.find(registry.armies, army_id)
			if army.is_empty() or army["civ_id"] != order["civ_id"]: return "Choose an army of this order's realm."
			if int(army["fatigue"]) <= 0: return "This army has no fatigue to rally."
		"religious":
			if int(civ["alignment"]) >= 1: return "This realm is already at +1 alignment."
		"arcane":
			if int(city["wall_defense"]) >= 3: return "The host already has at least 3 base wall defense."
		"druidic":
			if get_parent().get_node("Geopolitics").fertility(grid.cells[int(city["cell_index"])]) >= 1.0: return "The host's base fertility is already 1.0."
		"syndicate":
			if int(city.get("wealth", 0)) >= Rules.MAX_WEALTH: return "The host's wealth is already at its limit."
	var cost = RulesEngine.get_power_cost("command_order", GameManager.current_age)
	if GameManager.get_deity_by_id(actor)["power"] < cost: return "Commanding an order requires %d power." % cost
	return ""

func command_order(order_id: String, army_id: String = "", actor: String = "player_deity") -> bool:
	last_error = command_error(order_id, army_id, actor)
	if not last_error.is_empty(): return false
	busy = true
	if not GameManager.spend_power(actor, "command_order"):
		last_error = "The turn or available power changed."
		busy = false
		return false
	var order = Rules.find(registry.orders, order_id)
	var city = Rules.find(registry.cities, order["city_id"])
	var civ = Rules.find(registry.civilizations, order["civ_id"])
	var outcome = ""
	match order["type"]:
		"knightly":
			var army = Rules.find(registry.armies, army_id)
			outcome = "%s recovered %d fatigue." % [army["name"], army["fatigue"]]
			army["fatigue"] = 0
		"religious":
			civ["alignment"] = mini(1, int(civ["alignment"]) + 1)
			outcome = "%s alignment is now %+d." % [civ["name"], civ["alignment"]]
		"arcane":
			city["wall_defense"] = mini(3, int(city["wall_defense"]) + 1)
			outcome = "%s base wall defense is now %d." % [city["name"], city["wall_defense"]]
		"druidic":
			var cell: Dictionary = grid.cells[int(city["cell_index"])]
			cell["fertility"] = minf(1.0, get_parent().get_node("Geopolitics").fertility(cell) + 0.1)
			outcome = "%s base fertility is now %.2f." % [city["name"], cell["fertility"]]
		"syndicate":
			var old_wealth = int(city.get("wealth", 0))
			city["wealth"] = mini(old_wealth + 15, Rules.MAX_WEALTH)
			outcome = "%s gained %d wealth." % [city["name"], city["wealth"] - old_wealth]
	order["last_command_round"] = GameManager.current_round
	_log(order["name"] + ": " + outcome, actor, "command_order", RulesEngine.get_power_cost("command_order", GameManager.current_age), order_id)
	registry.entities_changed.emit()
	grid.queue_redraw()
	busy = false
	last_error = ""
	return true

func _log(text: String, actor: String, action: String, cost: int, order_id: String) -> void:
	EventBus.chronicle_entry_logged.emit({"text": text, "category": "order", "deity_id": actor, "action": action, "cost": cost, "order_id": order_id, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year})
