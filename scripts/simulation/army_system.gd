extends Node
## Authoritative commands and once-per-round marches; no simulation runs on load.
const Registry = preload("res://scripts/simulation/civilization_registry.gd")
@onready var registry = get_parent().get_node("CivilizationRegistry")
@onready var grid = get_parent().get_node("WorldGrid")
@onready var geography = get_parent().get_node("Geopolitics")
@onready var technology = get_parent().get_node("TechTree")
var busy = false
var last_error = ""
var last_report: Dictionary = {}

func record(records: Array, id: String) -> Dictionary:
	for item in records:
		if item["id"] == id: return item
	return {}

func army_at(index: int) -> Dictionary:
	for army in registry.armies:
		if army["cell_index"] == index: return army
	return {}

func city_at(index: int) -> Dictionary:
	for city in registry.cities:
		if city["cell_index"] == index: return city
	return {}

func _allied(first_id: String, second_id: String) -> bool:
	return record(registry.civilizations, first_id)["creator_deity_id"] == record(registry.civilizations, second_id)["creator_deity_id"]

func _turn_error(actor: String) -> String:
	if busy: return "Army action already in progress."
	if GameManager.current_age < 2: return "Armies unlock in Age 2."
	if not GameManager.is_deity_turn(actor): return "Wait for the acting deity's turn."
	return ""

func muster_error(city_id: String, actor: String = "player_deity") -> String:
	var reason = _turn_error(actor)
	if not reason.is_empty(): return reason
	var city = record(registry.cities, city_id)
	if city.is_empty(): return "Choose an inhabited city you own."
	var civ = record(registry.civilizations, city["civ_id"])
	if civ["creator_deity_id"] != actor: return "You may only muster your own cities."
	if civ.get("is_extinct", false) or city["is_ruined"] or city["population"] <= 0: return "Ruined or empty cities cannot muster."
	for army in registry.armies:
		if army["origin_city_id"] == city_id: return "This city already supports an army."
	if not army_at(city["cell_index"]).is_empty(): return "Another army occupies this city."
	var cost = RulesEngine.get_power_cost("command_city", GameManager.current_age)
	if GameManager.get_deity_by_id(actor)["power"] < cost: return "Mobilization requires %d power." % cost
	return ""

func muster(city_id: String, actor: String = "player_deity") -> Dictionary:
	last_error = muster_error(city_id, actor)
	if not last_error.is_empty(): return {}
	busy = true
	if not GameManager.spend_power(actor, "command_city"):
		busy = false
		last_error = "The turn or available power changed."
		return {}
	var city = record(registry.cities, city_id)
	var army = {"id": "army_%d_%d" % [Time.get_ticks_usec(), randi()], "name": city["name"].left(64) + " Host", "civ_id": city["civ_id"], "origin_city_id": city_id, "cell_index": int(city["cell_index"]), "target_index": -1, "fatigue": 0, "last_moved_round": 0, "last_battle_round": 0}
	registry.armies.append(army)
	_log("%s mobilized %s at cell #%d." % [GameManager.get_deity_by_id(actor)["name"], army["name"], army["cell_index"]], "command_city", actor, RulesEngine.get_power_cost("command_city", GameManager.current_age))
	EventBus.army_mobilized.emit(city_id, city["civ_id"], city["cell_index"])
	_changed()
	busy = false
	last_error = ""
	return army

func _command_error(army_id: String, actor: String) -> String:
	var reason = _turn_error(actor)
	if not reason.is_empty(): return reason
	var army = record(registry.armies, army_id)
	if army.is_empty(): return "Choose one of your armies."
	var civ = record(registry.civilizations, army["civ_id"])
	if civ["creator_deity_id"] != actor or civ.get("is_extinct", false): return "You may only command your living realms' armies."
	return ""

func find_route(army: Dictionary, target: int, avoid_friendly: bool = true) -> Array[int]:
	var path: Array[int] = []
	if target < 0 or target >= grid.cells.size(): return path
	var civ = record(registry.civilizations, army["civ_id"])
	var tier = int(civ["tech_tiers"]["naval"])
	if not Registry.army_can_enter(grid.cells[target], tier): return path
	var source = int(army["cell_index"])
	var blocked: Dictionary = {}
	if avoid_friendly:
		for force in registry.armies:
			if force["id"] != army["id"] and _allied(force["civ_id"], army["civ_id"]): blocked[int(force["cell_index"])] = true
	var frontier: Array[int] = [source]
	var previous = {source: -1}
	var cursor = 0
	while cursor < frontier.size() and not previous.has(target):
		for neighbor in geography.adjacent_indices(frontier[cursor]):
			if previous.has(neighbor) or blocked.has(neighbor) or not Registry.army_can_enter(grid.cells[neighbor], tier): continue
			previous[neighbor] = frontier[cursor]
			frontier.append(neighbor)
		cursor += 1
	if not previous.has(target): return path
	var index = target
	while index >= 0:
		path.push_front(index)
		index = int(previous[index])
	return path

func order_error(army_id: String, target: int, actor: String = "player_deity") -> String:
	var reason = _command_error(army_id, actor)
	if not reason.is_empty(): return reason
	var army = record(registry.armies, army_id)
	if target == army["cell_index"]: return "This army is already there; use Hold."
	var occupant = army_at(target)
	if not occupant.is_empty() and _allied(occupant["civ_id"], army["civ_id"]): return "A friendly army occupies the destination."
	if find_route(army, target).is_empty(): return "No legal route. Check friendly blockers or research Naval to cross deeper water."
	return ""

func order_march(army_id: String, target: int, actor: String = "player_deity") -> bool:
	last_error = order_error(army_id, target, actor)
	if not last_error.is_empty(): return false
	busy = true
	var army = record(registry.armies, army_id)
	army["target_index"] = target
	_log("%s ordered toward cell #%d; marches after the round completes." % [army["name"], target], "march_order", actor)
	_changed()
	busy = false
	return true

func hold(army_id: String, actor: String = "player_deity") -> bool:
	last_error = _command_error(army_id, actor)
	if not last_error.is_empty(): return false
	busy = true
	var army = record(registry.armies, army_id)
	army["target_index"] = -1
	_log(army["name"] + " holds position.", "hold", actor)
	_changed()
	busy = false
	return true

func simulate_round(round_number: int, age: int, year: int) -> bool:
	if busy or not GameManager.is_game_active or round_number <= registry.last_military_round: return false
	if round_number != GameManager.current_round or age != GameManager.current_age or year != GameManager.current_year or GameManager.active_deity_index < GameManager.turn_order.size(): return false
	busy = true
	registry.last_military_round = round_number
	if age >= 2:
		for army in registry.armies.duplicate():
			if record(registry.armies, army["id"]).is_empty(): continue
			if army["last_moved_round"] >= round_number or army["last_battle_round"] == round_number: continue
			army["last_moved_round"] = round_number
			if army["target_index"] >= 0: _march(army, round_number)
		for army in registry.armies:
			if army["last_battle_round"] != round_number: army["fatigue"] = 0
	_changed()
	busy = false
	return true

func _march(army: Dictionary, round_number: int) -> void:
	var route = find_route(army, army["target_index"])
	if route.is_empty():
		if not find_route(army, army["target_index"], false).is_empty():
			_log(army["name"] + " waits for friendly forces to clear its route.", "march_blocked")
			return
		army["target_index"] = -1
		_log(army["name"] + " halted: its destination is no longer reachable.", "march_blocked")
		return
	var civ = record(registry.civilizations, army["civ_id"])
	var steps = movement_steps(civ,route)
	for offset in range(1, mini(route.size(), steps + 1)):
		var target = route[offset]
		var defender = army_at(target)
		if not defender.is_empty() and _allied(defender["civ_id"], army["civ_id"]): break
		var city = city_at(target)
		if not city.is_empty() and (_allied(city["civ_id"], army["civ_id"]) or city["is_ruined"] or city["population"] <= 0): city = {}
		if not defender.is_empty() or not city.is_empty():
			_fight(army, defender, city, target, round_number)
			return
		var origin = int(army["cell_index"])
		army["cell_index"] = target
		get_parent().get_node("Avatars").sync_hosts()
		EventBus.army_moved.emit(army["id"], origin, target)
		if target == army["target_index"]: army["target_index"] = -1
	_log("%s marched to cell #%d." % [army["name"], army["cell_index"]], "march")

func _participant(civ_id: String, army: Dictionary, city: Dictionary, attacking: bool, target: int = -1, target_walls: int = 0) -> Dictionary:
	var civ = record(registry.civilizations, civ_id)
	var race = record(registry.races, civ["race_id"])
	var effects = technology.get_effects(civ["tech_tiers"])
	var orders = get_parent().get_node("Orders")
	var realm_orders = orders.effects(civ_id)
	var city_orders = orders.effects(city.get("civ_id", ""), city.get("id", ""))
	var order_bonus = int(realm_orders["attack"] if attacking else realm_orders["defense"] + city_orders["city_defense"])
	var miracle = get_parent().get_node("Miracles").effects(int(city.get("cell_index", army.get("cell_index", -1))))
	var tactics = technology.Warfare.tactical(civ, race, grid.cells[target].terrain if target >= 0 else "plains", attacking, target_walls)
	var arcane = technology.Arcane.defense(civ, race, grid.cells[target].terrain if target >= 0 else "plains", not city.is_empty() and not city.get("is_ruined", true) and city.get("population", 0) > 0)
	var naval = technology.Naval.combat(civ,race,grid.cells[target] if target >= 0 else {"terrain":"plains"},attacking)
	return {"naval_bonus":naval.bonus,"naval_fit":naval.fit,"naval_reason":naval.reason,"arcane_bonus": 0 if attacking else arcane.bonus, "arcane_fit": 0 if attacking else arcane.fit, "arcane_reason": "Tradition defense applies while defending." if attacking else arcane.reason, "tactics_bonus": tactics.tactics, "fit_bonus": tactics.fit, "tactics_reason": tactics.reason, "avatar_bonus": get_parent().get_node("Avatars").army_bonus(army.get("id", "")), "tech_bonus": effects["atk" if attacking else "def"], "order_bonus": order_bonus, "miracle_bonus": 0 if attacking else miracle["defense"], "racial_bonus": race["military_bonus"], "fatigue": army.get("fatigue", 0), "wall_defense": city.get("wall_defense", 0)}

func _fight(attacker: Dictionary, defender: Dictionary, city: Dictionary, target: int, round_number: int) -> void:
	var enemy_id: String = defender["civ_id"] if not defender.is_empty() else city["civ_id"]
	var report: Dictionary = get_parent().get_node("CombatEngine").resolve_battle(_participant(attacker["civ_id"], attacker, {}, true, target, int(city.get("wall_defense", 0))), _participant(enemy_id, defender, city, false, target), grid.cells[target])
	report.merge({"attacker_name": attacker["name"], "defender_name": defender.get("name", city.get("name", "Garrison")), "attacker_civ_id": attacker["civ_id"], "defender_civ_id": enemy_id, "city_civ_id": city.get("civ_id", ""), "attacker_destroyed": report["margin"] < 0, "defender_destroyed": not defender.is_empty() and report["margin"] > 0, "population_before": city.get("population", 0), "population_after": city.get("population", 0), "relocated_to": "", "extinguished": false, "walls_before": city.get("wall_defense", 0), "walls_after": city.get("wall_defense", 0)})
	attacker["target_index"] = -1
	report["removed_miracles"] = []
	attacker["last_battle_round"] = round_number
	attacker["fatigue"] = mini(int(attacker["fatigue"]) + 1, 2147483647)
	if not defender.is_empty():
		defender["target_index"] = -1
		defender["last_battle_round"] = round_number
		defender["fatigue"] = mini(int(defender["fatigue"]) + 1, 2147483647)
	if report["attacker_destroyed"]: registry.armies.erase(attacker)
	if report["defender_destroyed"]: registry.armies.erase(defender)
	if not city.is_empty():
		city["wall_defense"] = maxi(0, int(city["wall_defense"]) - int(report["wall_damage"]))
		if report["city_ruined"]:
			city["wall_defense"] = 0
			city["population"] = int(floor(float(city["population"]) * 0.3))
			city["is_ruined"] = true
			grid.cells[target]["population"] = city["population"]
			var consequences = registry.reconcile_civilization(city["civ_id"])
			report["relocated_to"] = consequences["relocated_to"]
			report["extinguished"] = consequences["extinguished"]
			report["removed_miracles"] = consequences["removed_miracles"]
		report["population_after"] = city["population"]
		report["walls_after"] = city["wall_defense"]
		report["wall_damage"] = int(report["walls_before"]) - int(report["walls_after"])
	else:
		report["city_ruined"] = false
		report["wall_damage"] = 0
	if report["margin"] > 0 and (city.is_empty() or city["is_ruined"]) and army_at(target).is_empty(): attacker["cell_index"] = target
	report["fallen_avatars"] = get_parent().get_node("Avatars").sync_hosts()
	last_report = report.duplicate(true)
	var text = "%s vs %s at #%d: %s (%d vs %d)." % [report["attacker_name"], report["defender_name"], target, report["outcome"].replace("_", " "), report["attacker_total"], report["defender_total"]]
	if report["city_ruined"]: text += " City ruined; population %d → %d." % [report["population_before"], report["population_after"]]
	if not report["relocated_to"].is_empty(): text += " Capital relocated to " + report["relocated_to"] + "."
	if report["extinguished"]: text += " The defending realm became extinct."
	for av in report["fallen_avatars"]: text += " " + av["name"] + " fell with the lost host."
	for miracle in report["removed_miracles"]: text += " " + miracle["name"] + " ended with its ruined target."
	EventBus.chronicle_entry_logged.emit({"text": text, "category": "conflict", "action": "battle", "cost": 0, "age": GameManager.current_age, "round": round_number, "year": GameManager.current_year, "battle_report": report.duplicate(true)})
	if report["extinguished"]: EventBus.civilization_extinguished.emit(city["civ_id"], "Last active city lost in battle")
	EventBus.battle_resolved.emit(report.duplicate(true))

func _log(text: String, action: String, actor: String = "", cost: int = 0) -> void:
	EventBus.chronicle_entry_logged.emit({"text": text, "category": "conflict", "action": action, "deity_id": actor, "cost": cost, "age": GameManager.current_age, "round": GameManager.current_round, "year": GameManager.current_year})

func _changed() -> void:
	registry.entities_changed.emit()
	grid.queue_redraw()

func movement_steps(civ: Dictionary, route: Array) -> int:
	if int(civ.tech_tiers.naval) == 5: return grid.cells.size()
	var steps = int(technology.get_effects(civ.tech_tiers).range)
	if not route.is_empty() and route.all(func(index): return index is int and index >= 0 and index < grid.cells.size() and grid.cells[index].elevation > 0 and not grid.cells[index].terrain in ["shallow_water","ocean","deep_ocean"]): steps += technology.Knowledge.land_steps(civ)
	if route.all(func(index): return index is int and index >= 0 and index < grid.cells.size()) and route.any(func(index): return technology.Naval.Core.water(grid.cells[index])): steps += technology.Naval.water_steps(civ)
	return steps
